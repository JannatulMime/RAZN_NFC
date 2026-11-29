# Next update — implementation plan & final recap

Scope agreed with the client (200 USD total):

1. Messages / WhatsApp smart input
2. Automatic name + icon from the saved link
3. The two "Custom" buttons become **Media** and **Other**
4. Tutorial — **Option A, quick tip tour**

Branch: `claude/messages-whatsapp-link-features-wzkps3`

> Every behavior below is implemented with a sensible default. Items marked **[confirm]** are the
> decisions the client asked to agree on before release. Each one can be changed in one place
> (named in the item).

---

## 1. Messages / WhatsApp smart input

**Where:** long-press **Message** → edit sheet. Other buttons keep the plain link field.

| Situation | Behavior |
|---|---|
| Sheet opens (empty) | Phone mode: `🇮🇹 +39 ▾ │ 312 345 6789` (placeholder = example number of the country), numeric keyboard |
| Default country | Last country the user picked → else the device region → else Italy |
| Tap `🇮🇹 +39 ▾` | Country picker (full screen sheet) with search |
| Search `Ita` / `Italia` / `39` / `+39` | Italy first. Works with localized **and** English names, ISO code, calling code |
| User types `3666760704` | Shown as `366 676 0704` while typing (country's own grouping) |
| User pastes `366-676-0704`, `(366) 676.0704`, `+39 366 676 0704`, `0039 …` | Cleaned automatically; `+39`/`0039` selects the country and moves into the selector |
| User types `+39` on the keypad | Country switches to Italy, field clears so they continue with the number |
| National prefix (UK `07911…`, DE `01512…`) | Removed for WhatsApp: `+447911…`. Italian landline `0` is kept (`+3906…`) as required by the Italian plan |
| Valid number | Status line: `✓ WhatsApp · +393666760704`, button preview turns into **WhatsApp**, Save enabled |
| Invalid number | Status line: `Invalid number`, Save disabled |
| Saved value | `https://wa.me/393666760704` (internally E.164 `+393666760704`) |
| User pastes a URL (`https://t.me/…`, `wa.me/…`, `sgnl://…`, `tg://…`, any link) | Link mode: no country selector, URL keyboard, saved **exactly as pasted** |
| Phone number pasted while in link mode | Back to phone mode automatically |
| Small `🔗 Link` / `📞 Number` toggle under the field | Manual switch (e.g. to type a link by hand) |
| ✕ clear | Empties the field and returns to phone mode |
| Reopening a number saved by the app | Shown again as `🇮🇹 +39 │ 366 676 0704`. Any other saved link is shown untouched |

Validation/formatting data: Google **libphonenumber** metadata (245 regions, via libphonenumber-js,
Apache-2.0), bundled as `PhoneMetadata.json`. No new SDK/package dependency.
Regenerate with `scripts/generate-phone-metadata.js`.

Known limitation: numbers sharing `+1` (US/Canada/Caribbean) all show 🇺🇸 unless the user picks the
country — the WhatsApp link is identical either way.

## 2. Automatic name and icon

**[confirm] Decision implemented: icon _and_ name change** (as in the original brief).
Saving an Instagram link turns **Social** into **Instagram** + black Instagram glyph.
If the client prefers icon-only: set `ServiceBranding.mode = .iconOnly`
(`Utility/Links/ServiceDetector.swift`) → button keeps "Social", only the icon changes.

| Rule | Behavior |
|---|---|
| Recognized link | Service name + monochrome icon, tinted **black** (blue when selected) like the other icons |
| Unknown link (`razn.it`) | Generic category name + icon stay |
| Link removed | Button returns to its category name + icon |
| Any service in any button | Allowed (names are only a guide) |
| Existing users | Links saved before the update are branded immediately on launch |
| While editing | The sheet header shows a live preview of the button as it will look after Save |
| Toast after save | "Instagram link saved!" / "Link saved!" / "Link removed" |

Recognized (domains + app schemes): Instagram, WhatsApp, Telegram, Signal, Messenger, Facebook,
LinkedIn, Spotify, YouTube, TikTok, X/Twitter, Threads, Snapchat, Pinterest, PayPal, Revolut,
Google Maps, Google Meet, Google (reviews/g.page), Tripadvisor, Trustpilot, Yelp, GitHub, Discord,
Twitch, SoundCloud, Apple Music, Viber, WeChat, LINE, Calendly, Linktree, Vimeo, Behance, Dribbble,
Reddit, Tumblr, Bluesky, Airbnb, Etsy, Amazon, Patreon, Ko-fi, Substack, Medium, Zoom, plus
`mailto:` (Email), `tel:` (Phone), `sms:` (SMS).
Add a service = one line in `ServiceDetector.rules` + one `brand_*` SVG.

Icons: Simple Icons (CC0) single-path SVGs, stored as **template** images under
`Assets.xcassets/Brands/brand_*.imageset` so they always render in the button color.
(LinkedIn and Amazon come from Simple Icons 10.4, the rest from 16.x.)

## 3. Media / Other

| Before | After |
|---|---|
| Custom (row 2, col 1) | **Media** — black `play.circle` icon |
| Custom (row 2, col 4) | **Other** — black `link` icon |

Storage keys are unchanged (`nfc_link_custom`, `nfc_link_link`) so users keep their saved links.
Note: the analytics `category` parameter now reports "Media"/"Other" instead of "Custom".

## 4. Tutorial — Option A, quick tip tour

Runs on the real home screen. One element highlighted at a time; the user only taps **Next**.

**[confirm] Step order and text**

| # | Highlight | Title | Text |
|---|---|---|---|
| 1 | Social button | Hold to save | Press and hold a button to save your link. |
| 2 | Social button | Tap · Double tap | Tap to recall the link. Double tap to open it. |
| 3 | Message button | Messages | Enter a phone number — we create the WhatsApp link. |
| 4 | Whole button grid | Any link, any button | Names are just a guide. Every button works the same. |
| 5 | Main link field | Or paste here | Paste any link directly into this field. |
| 6 | Write button | Save to ReTag | Tap Write and hold your iPhone near the ReTag. |

Text lives in `Views/Tutorial/TutorialModel.swift` (`TutorialContent.steps`).

**[confirm] Look**
- Screen dimmed to 72 % black; the highlighted element is cut out (fully visible, original look).
- A 2.5 pt brand-blue rounded ring around it, gently pulsing.
- A white card (18 pt corners) with: **bold title**, one line of text, `1/6` progress top-right,
  **Skip** bottom-left (grey text), **Next** bottom-right (blue capsule; **Done** on the last step).
- Card sits under the highlighted element, or above it when there is no room.
- While the tour is open, taps on the app are blocked (no accidental saves/writes).

**[confirm] When it shows / reopening**
- Automatically once, on first launch (0.6 s after the home screen appears).
- Skip or Done = never auto-shows again.
- Reopen any time with the **?** icon in the top-right corner of the home screen (same 40 % white
  as the header style).
- Analytics: `tutorial_completed`, `tutorial_skipped` (with `step`).

---

## Files

New
- `Utility/Links/LinkNormalizer.swift` — one shared normalizer (was duplicated); keeps `tg://`, `whatsapp://`, `mailto:` … untouched
- `Utility/Links/ServiceDetector.swift` — service recognition, `ButtonIcon`, `ServiceBranding`
- `Utility/Phone/PhoneNumberService.swift` — countries, search, parse, format, validate, WhatsApp link
- `Utility/Phone/PhoneMetadata.json` — generated libphonenumber data
- `Utility/Phone/MessageInputModel.swift` — smart field rules (phone ↔ link)
- `Views/HomeScreen/MessageSmartInputView.swift` — field UI + country picker
- `Views/HomeScreen/ButtonIconView.swift` — renders SF Symbol or brand SVG at the same size/color
- `Views/Tutorial/TutorialModel.swift`, `Views/Tutorial/TutorialOverlayView.swift`
- `Assets.xcassets/Brands/*` — 47 brand icons
- `scripts/generate-phone-metadata.js`

Changed
- `NFCIconType` (Media/Other), `NFCIcon` (displayLabel/displayIcon), `NFCIconButton` (uses them)
- `EditLinkSheet` (live button preview, Messages smart field)
- `NFCViewModel` (Messages model, injectable `UserDefaults`, shared normalizer, branded toast)
- `NFCToolsView` (tutorial anchors/overlay, **?** button, sheet height)
- `InputSectionView` (shared normalizer), `NFCReader` (writes app-scheme links as URI records)
- `FirebaseAnalyticsManager` (tutorial events)

## Tests

Unit tests (`RAZN NFCTests`, run with ⌘U):

| File | Covers |
|---|---|
| `LinkNormalizerTests` | https prefixing, app schemes kept unchanged, URL vs phone heuristic |
| `ServiceDetectorTests` | the 6 services in the brief + others, subdomains, country TLDs, lookalike hosts, unknown → nil, every brand asset exists |
| `QuickButtonTests` | Media/Other names+icons, unchanged storage keys, name+icon after save, icon-only mode, removal |
| `PhoneNumberServiceTests` | metadata load, search (`Ita`, `39`, `+39`, localized), parse/clean, `+39`/`0039`, national prefix, Italian leading 0, validation, formatting (complete + as-you-type), WhatsApp link round-trip, default country |
| `MessageInputModelTests` | the brief's example `🇮🇹 +39 │ 366 676 0704 → +393666760704 → wa.me`, typing, paste, `+39` on keypad, invalid numbers, URL stays unchanged, mode switching, reopen, clear |
| `NFCViewModelSaveTests` | end-to-end save through the view model (WhatsApp, Telegram, Instagram, clear), app-scheme recall |
| `TutorialManagerTests` | step order, short copy, first-launch only, Next/Skip/Done/Back, reopen |
| `FirebaseAnalyticsManagerTests` | + tutorial event names |

Manual QA checklist (device):
- [ ] Message → hold → type `3666760704` → Save → button shows WhatsApp; double tap opens WhatsApp chat
- [ ] Message → paste `+39 366-676-0704` → country/format correct
- [ ] Message → country picker → search `Ita`, `39`, `Germ` → select → keyboard returns to number
- [ ] Message → paste `https://t.me/<user>` → no country selector, saved unchanged, button shows Telegram
- [ ] Social → paste Instagram link → button shows Instagram; clear → back to Social
- [ ] Media/Other names and icons; old "Custom" links still there after update
- [ ] Tutorial on fresh install; Skip on step 3; reopen from **?**; Done on step 6
- [ ] Tutorial highlight positions on small (SE) and large (Pro Max) screens
- [ ] Write a `wa.me` link to a ReTag and scan it
- [ ] Dark sheet + white field look consistent; long names (Apple Music, Tripadvisor) fit
