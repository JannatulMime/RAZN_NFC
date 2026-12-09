//
//  RAZN_NFCApp.swift
//  RAZN NFC
//
//  Created by Habibur Rahman on 7/8/25.
//

import SwiftUI
import FirebaseCore

@main
struct RAZN_NFCApp: App {
    @StateObject private var nfcWriteInfoVM = NFCWriteInfoVM()

    init() {
        FirebaseApp.configure()
        print("Firebase App configured")
        TesterModeManager.shared.restoreOnLaunch()
        FirebaseAnalyticsManager.shared.track(.appOpened)
//        for family in UIFont.familyNames {
//            print("Family: \(family)")
//            for name in UIFont.fontNames(forFamilyName: family) {
//                print("  Font: \(name)")
//            }
//        }
    }

    var body: some Scene {
        WindowGroup {
            // The keyboard layout lock is installed once, in RootView.
            RootView()
                .environmentObject(nfcWriteInfoVM)
            //ContentView()
        }
    }
}
