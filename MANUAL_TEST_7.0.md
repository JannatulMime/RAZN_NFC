# Manual test checklist: Upgrade 7.0 feedback

Use a fresh install (delete the app first) so the tutorial appears.

**How to enter a link**

- **Main field:** copy the link, then tap **Paste** next to "Paste your link". The label appears in the field.
- **Slot:** long-press any **+**, tap **Paste** (or type the link) in "Add a link", check the preview tile, then tap **Save**. The slot name appears under the icon.

On the simulator you can put text on the clipboard with:
`printf '%s' "LINK" | xcrun simctl pbcopy booted`

---

## 1. Italy +39 phone number (bug fix)

**Steps**

1. Long-press a **+**.
2. Type `3666760704`. The field switches to phone mode.
3. Pick **Italy (+39)** from the country picker.
4. Tap **Save** while the keyboard is still open.
5. Long-press the same slot again.

| Check | Expected |
|---|---|
| Number while typing | `366 676 0704` |
| Number after reopening the slot | `+39 366 676 0704` (all 10 digits) |
| Saved link (double-tap the slot) | Opens WhatsApp with `wa.me/393666760704` |
| Backspace in the number | Removes exactly one digit per press, including after a space |

Repeat with Germany `+49 1512 3456789` to make sure other countries still work.

## 2–9. Main field labels (paste into the main field)

| # | Input | Expected label |
|---|---|---|
| 2 | `https://www.facebook.com/share/192dHKbm9x/?mibextid=wwXIfr` | `Facebook` |
| 2 | `https://facebook.com/profile.php?id=100064512345678` | `Facebook` |
| 2 | `https://www.facebook.com/reel/123456789012345` | `Facebook` |
| 2 | `https://facebook.com/razn.it` | `Facebook • razn.it` |
| 3 | `https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC?si=abc` | `Spotify • Track` |
| 3 | `https://open.spotify.com/intl-it/album/1ATL5GLyefJaxhQzSPVrLX` | `Spotify • Album` |
| 3 | `https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M` | `Spotify • Playlist` |
| 3 | `https://open.spotify.com/artist/0OdUWJ0sBjDrqHygGUXeCF` | `Spotify • Artist` |
| 3 | `https://spotify.link/AbCdEf123` | `Spotify` |
| 4 | `https://revolut.me/razpayment` | `Revolut • razpayment` |
| 4 | `revolut.me/@razpayment` | `Revolut • razpayment` (no @) |
| 5 | `https://g.page/r/CRz1aBcDeFgHEBM/review` | `Google • Review` |
| 5 | `https://search.google.com/local/writereview?placeid=ChIJxyz` | `Google • Review` |
| 6 | `https://razn.it` | `RAZN • razn.it` |
| 6 | `https://razn.it/start` | `RAZN • Start` |
| 6 | `https://razn.it/pages/il-centimetro-rosso-di-vlad` | `RAZN • Il Centimet…sso Di Vlad` (shortened in the middle) |
| 7 | `https://www.linkedin.com/in/razvan-chiricia-2855b9413` | `LinkedIn • Razvan Chiricia`, no ID. On narrow phones the name is cut at the end (`LinkedIn • Razvan…`) and "LinkedIn •" is never cut. |
| 8 | `https://youtube.com/@razvanchiricia1708?si=AbCdEf` | `YouTube • @razvan…1708`: no `?si=`, ends with `1708` |
| 9 | `https://snapchat.com/add/razn.it` | `Snapchat • @razn.it` |
| 9 | `https://snapchat.com/t/A7WGgiVe` | `Snapchat` |
| – | `https://www.example.com/path?q=1` | `example.com • Path` (main field rule for unknown sites is unchanged) |

## 6 + 10. Slot names (save into a slot)

| Input | Expected slot |
|---|---|
| `https://razn.it/start` | RAZN logo with the name `RAZN` |
| `https://internationalbusinessmachines.com` | Link icon with `Internat…` |
| `https://supermarkets.org` | `Supermar…` |
| `https://abcdefghijk.net` (11 letters) | `Abcdefghijk` (no …) |
| `https://www.example.it/a/b` | `Example` |
| `https://shop.mybrand.co.uk` | `Mybrand` |
| `https://www.instagram.com/razn.it` | Instagram logo with `Instagram` (unchanged) |
| `https://wa.me/393666760704` | WhatsApp logo with `WhatsApp` (unchanged) |

For all of them the slot text is the **same font size** as the other slots. It must not shrink for long names.

## 11. Freeze when returning from the background

1. Open the app and save one or two links.
2. Press Home, wait 10 to 30 seconds, then open the app again. Repeat 5 times.
3. Also try it with the keyboard open in the main field.

**Expected:** the screen responds immediately. Taps, scrolling and the Paste button react at once, with no pause and no layout jump.

A real device is best for this test. The simulator hides small pauses.

## 12. Tutorial

Delete and reinstall the app, or tap **?** at the top right. Tap **Next** through all the steps.

| Step | Expected text |
|---|---|
| 1/6 | Hold to save: "Hold any + to save a link." |
| 2/6 | Tap or double tap: "Tap to recall. Double tap to open." |
| 3/6 | "Enter a phone number. We create the WhatsApp link." |
| 4/6 | Any link, any +: "Save any link in any +. We recognize the service automatically." |
| 5/6 | "Paste any link here to use it directly with your ReTag." |
| 6/6 | "Tap Save to ReTag, then hold your iPhone near the ReTag." |

The text must contain no long dashes (—).

## 13. Spacing

Compare with the previous build on the same phone, ideally a small one (iPhone SE / 13 mini / 16e) and a large one (Pro Max).

| Check | Expected |
|---|---|
| RAZN logo and **?** button | About 12 pt lower than before, still clear of the status bar / Dynamic Island |
| **Explore** at the bottom | About 10 pt higher, still clear of the home indicator |
| Nothing overlaps | Slots, Save to ReTag button and Explore all fully visible |

## 14–15. Things that must not change

- The **Add a link** panel looks and works as before.
- Instagram, WhatsApp, Telegram, TikTok and PayPal labels are unchanged. For example `https://t.me/razvanchiricia` shows `Telegram • @razvanchiricia`.
- Snapchat in a slot shows `Snapchat`.
- There are still 8 **+** slots in the same order. Saved links from the previous build are still there after updating (install over the old build without deleting it).
- The tutorial still opens from **?**.
