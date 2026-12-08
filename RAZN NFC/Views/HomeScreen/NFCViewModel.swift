//
//  NFCViewModel.swift
//  RAZN NFC
//

import SwiftUI
import UIKit
import Combine

final class NFCViewModel: ObservableObject {
    @Published var icons: [NFCIcon]
    @Published var mainInputText: String = ""
    /// Which grid icon’s saved link is reflected in the input field (set on tap when that slot has a link).
    @Published var selectedIconType: NFCIconType?
    @Published var selectedSheet: NFCIcon?
    @Published var sheetInputText: String = ""
    /// Smart phone/link field state, only while the Messages (`.chat`) sheet is open.
    @Published var messageInput: MessageInputModel?
    @Published var toastMessage: String?
    @Published var nfcAlertMessage: String = ""
    @Published var showNFCAlert: Bool = false
    @Published var writeAlert: AuthNFCProductionWriteAlert?

    private var toastTask: Task<Void, Never>?
    private let nfcReader = NFCReader()
    private let defaults: UserDefaults
    private var cancellables = Set<AnyCancellable>()

    static func storageKey(for type: NFCIconType) -> String {
        "nfc_link_\(type.rawValue)"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        Self.migrateTelLinksToWhatsApp(defaults: defaults)
        icons = NFCIconType.displayOrder.map { type in
            let saved = defaults.string(forKey: NFCViewModel.storageKey(for: type))
            return NFCIcon(type: type, savedLink: saved)
        }
        bindNFCAlerts()
        bindWriteAlerts()
        bindSelectionToInput()
    }

    static let telMigrationDefaultsKey = "razn.migration.telToWhatsApp.v1"

    /// One-time: a `tel:+…` link saved by an older version becomes the WhatsApp chat link
    /// `https://wa.me/<digits>`. Anything that is not a clean `tel:+<digits>` is left alone.
    static func migrateTelLinksToWhatsApp(defaults: UserDefaults, service: PhoneNumberService = .shared) {
        guard !defaults.bool(forKey: telMigrationDefaultsKey) else { return }
        for type in NFCIconType.allCases {
            let key = storageKey(for: type)
            guard let saved = defaults.string(forKey: key)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  saved.lowercased().hasPrefix(PhoneNumberService.telBase),
                  let parsed = service.parseGeneratedPhoneLink(saved)
            else { continue }
            defaults.set(service.whatsAppLink(for: parsed), forKey: key)
        }
        defaults.set(true, forKey: telMigrationDefaultsKey)
    }

    var byteCount: Int {
        mainInputText.utf8.count
    }

    var isWriteEnabled: Bool {
        let t = mainInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        return !t.isEmpty
    }

    var isSheetSaveEnabled: Bool {
        if let messageInput {
            return messageInput.canSave(hasExistingLink: selectedSheet?.hasLink == true)
        }
        let t = sheetInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return true }
        // Allow saving an empty field only when clearing an existing stored URL.
        return selectedSheet?.hasLink == true
    }

    func tap(icon: NFCIcon) {
        let latestIcon = icons.first(where: { $0.id == icon.id })
            ?? icons.first(where: { $0.type == icon.type })
            ?? icon
        guard latestIcon.hasLink else { return }

        InteractionFeedback.tap()
        FirebaseAnalyticsManager.shared.track(
            .selectedQuickButtonCategory(category: latestIcon.analyticsCategory)
        )
        let value = latestIcon.savedLink?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let normalized = normalizeURLInput(value)
        selectedIconType = latestIcon.type
        mainInputText = normalized
        if !normalized.isEmpty {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }

    func doubleTap(icon: NFCIcon) {
        let latestIcon = icons.first(where: { $0.id == icon.id })
            ?? icons.first(where: { $0.type == icon.type })
            ?? icon
        guard latestIcon.hasLink else { return }

        InteractionFeedback.tap()
        let value = latestIcon.savedLink?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let normalized = normalizeURLInput(value)
        guard !normalized.isEmpty, let url = URL(string: normalized) else {
            showToast("Unable to open link")
            return
        }
        let category = latestIcon.analyticsCategory
        UIApplication.shared.open(url) { success in
            guard success else { return }
            FirebaseAnalyticsManager.shared.track(
                .quickButtonOpenedInBrowser(category: category)
            )
        }
    }

    func longPress(icon: NFCIcon) {
        let latestIcon = icons.first(where: { $0.type == icon.type }) ?? icon
        sheetInputText = latestIcon.savedLink ?? ""
        messageInput = MessageInputModel(savedLink: latestIcon.savedLink, defaults: defaults)
        selectedSheet = latestIcon
    }

    /// Text that will be stored for the open sheet ("" clears the button).
    var pendingSheetLink: String? {
        if let messageInput {
            return messageInput.outputLink
        }
        return sheetInputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func saveLink() {
        guard let type = selectedSheet?.type else { return }
        guard let pending = pendingSheetLink else { return }
        let trimmed = pending.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Self.storageKey(for: type)

        if trimmed.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(trimmed, forKey: key)
        }

        let savedLink = trimmed.isEmpty ? nil : trimmed
        icons = icons.map { icon in
            guard icon.type == type else { return icon }
            var updated = icon
            updated.savedLink = savedLink
            return updated
        }

        if savedLink == nil, selectedIconType == type {
            selectedIconType = nil
        }

        if let savedLink, let service = ServiceDetector.detect(savedLink) {
            showToast("\(service.name) link saved!")
        } else {
            showToast(savedLink == nil ? "Link removed" : "Link saved!")
        }
        // Delay sheet dismissal slightly so the same tap cannot pass through
        // and accidentally trigger controls in the underlying view.
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            self?.selectedSheet = nil
        }
    }

    func pasteFromClipboard() {
        let pasted = UIPasteboard.general.string ?? ""
        mainInputText = pasted
        let trimmed = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }

    func writeNFC() {
        let payload = normalizeURLInput(mainInputText)
        guard !payload.isEmpty else {
            showToast("Paste or choose a link first")
            return
        }

        nfcReader.write(payload) { [weak self] isSuccess in
            Task { @MainActor in
                guard let self else { return }
                if isSuccess {
                    FirebaseAnalyticsManager.shared.track(.successfulNFCWrite)
                    self.showToast("Tag written successfully.")
                    AppStoreReviewManager.shared.recordNFCWrite()
                }
                // Failures are surfaced as a titled write alert. Reading does not use that alert.
            }
        }
    }

    func openDiscover() {
        guard let url = URL(string: "https://razn.it/") else {
            showToast("Unable to open discover link")
            return
        }
        UIApplication.shared.open(url)
    }

    func openInstagram() {
        guard let url = URL(string: "https://www.instagram.com/razn.it?igsh=MWZnbHd3ajR1bGh6NQ%3D%3D&utm_source=qr") else {
            showToast("Unable to open Instagram link")
            return
        }
        UIApplication.shared.open(url)
    }

    func dismissWriteAlert() {
        nfcReader.writeAlert = nil
        writeAlert = nil
    }

    func dismissToast() {
        toastTask?.cancel()
        withAnimation {
            toastMessage = nil
        }
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.easeInOut(duration: 0.2)) {
            toastMessage = message
        }

        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.2)) {
                    self?.toastMessage = nil
                }
            }
        }
    }

    private func bindSelectionToInput() {
        $mainInputText
            .receive(on: RunLoop.main)
            .sink { [weak self] text in
                guard let self, let sel = self.selectedIconType else { return }
                guard let icon = self.icons.first(where: { $0.type == sel }) else {
                    self.selectedIconType = nil
                    return
                }
                let a = self.normalizeURLInput(text)
                let b = self.normalizeURLInput(icon.savedLink)
                if a != b {
                    self.selectedIconType = nil
                }
            }
            .store(in: &cancellables)
    }

    private func bindNFCAlerts() {
        nfcReader.$alertMessage
            .receive(on: RunLoop.main)
            .sink { [weak self] message in
                self?.nfcAlertMessage = message
            }
            .store(in: &cancellables)

        nfcReader.$showAlert
            .receive(on: RunLoop.main)
            .sink { [weak self] shouldShow in
                self?.showNFCAlert = shouldShow
            }
            .store(in: &cancellables)
    }

    private func bindWriteAlerts() {
        nfcReader.$writeAlert
            .receive(on: RunLoop.main)
            .sink { [weak self] alert in
                self?.writeAlert = alert
            }
            .store(in: &cancellables)
    }

    private func normalizeURLInput(_ input: String?) -> String {
        LinkNormalizer.normalize(input)
    }
}

struct NFCViewModel_Previews: PreviewProvider {
    static var previews: some View {
        let vm = NFCViewModel()
        vm.mainInputText = "https://example.com"
        return VStack(alignment: .leading, spacing: 8) {
            Text("Icons: \(vm.icons.count)")
            Text("Bytes: \(vm.byteCount)")
        }
        .padding()
        .background(Color.black)
        .foregroundColor(.white)
    }
}
