# Release Guide — Bus Rush

## 1. One-time setup

1. Open `BusRush.xcodeproj` and select the **BusRush** target, then **Signing & Capabilities**.
2. Choose your **Team**.
3. Change the **Bundle Identifier** from the placeholder `com.yourcompany.busrush` to your own, for example `com.yourname.busrush`. Change the test targets to match (`.tests`, `.uitests`).
4. In App Store Connect, create a new app with the same bundle ID, the name **Bus Rush: Traffic Puzzle**, primary language English, and SKU `busrush001`.

## 2. Version and build

- **Marketing version:** `MARKETING_VERSION` = 1.0
- **Build number:** `CURRENT_PROJECT_VERSION` = 1. Increase it for every upload.

## 3. Simulator testing

```bash
xcodebuild -project BusRush.xcodeproj -scheme BusRush -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' build
xcodebuild test -project BusRush.xcodeproj -scheme BusRush -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:BusRushTests
```

Check by hand: play levels 1–3 (hint hand), lose a level on purpose (station jam and out of moves), use every booster, pause and resume, put the app in the background during a move, rotate the iPad (it stays in portrait), and play with sound off and with the silent switch on.

## 4. Archive

In Xcode: choose **Any iOS Device (arm64)**, then **Product → Archive**. Or from the command line:

```bash
xcodebuild -project BusRush.xcodeproj -scheme BusRush -configuration Release -destination 'generic/platform=iOS' -archivePath build/BusRush.xcarchive archive
```

Then **Window → Organizer → Distribute App → App Store Connect → Upload**.

## 5. TestFlight

1. After upload, wait for the build to finish processing in App Store Connect (TestFlight tab).
2. Answer the export compliance question. The build already declares no non-exempt encryption.
3. Add internal testers, or create an external group (external testing needs a short Beta App Review).
4. Testers install TestFlight and the build. Ask them to cover all five difficulty bands, boosters, rewards and iPad layout.

## 6. App Store submission

- Text, keywords and screenshots: `store/APP_STORE.md` and `store/screenshots/`
- Privacy Policy URL: https://sameer348.github.io/BUS-TRAFFIC-PUZZLE/privacy.html
- App Privacy: **Data Not Collected**
- Age rating questionnaire: answer *None* everywhere, which gives 4+
- Pricing: Free; no in-app purchases

## 7. App Review checklist

- [ ] Real bundle ID and team set; Release build archives without warnings
- [ ] App icon shows correctly (single 1024 px universal icon, no transparency)
- [ ] Launches offline in airplane mode and every screen works
- [ ] No placeholder text or debug UI (DEBUG launch arguments are compiled out of Release)
- [ ] No mention of other platforms, prices or "beta" in the metadata
- [ ] Screenshots match the current build (6.9" iPhone 1320×2868, 13" iPad 2064×2752)
- [ ] Privacy policy URL loads
- [ ] App Privacy answered as Data Not Collected; the privacy manifest is in the bundle
- [ ] iPad: runs full screen in portrait (`UIRequiresFullScreen` is set)
- [ ] All 500 levels pass the solver test (`LevelSystemTests`)
