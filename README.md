<p align="center"><img src="store/AppIcon-1024.png" width="160" alt="Bus Rush app icon"></p>

# Bus Rush: Traffic Puzzle

A native iOS traffic puzzle game for iPhone and iPad, written in **Swift 6** with **SwiftUI** and **SpriteKit**.
It has no ads, no tracking, no accounts and no in-app purchases, and it works completely offline.

**Privacy Policy:** https://sameer348.github.io/BUS-TRAFFIC-PUZZLE/privacy.html

**App icon (1024×1024, App Store):** [store/AppIcon-1024.png](store/AppIcon-1024.png)

| iPhone | | | |
|---|---|---|---|
| <img src="store/screenshots/iphone/01-gameplay.png" width="200"> | <img src="store/screenshots/iphone/02-menu.png" width="200"> | <img src="store/screenshots/iphone/03-expert.png" width="200"> | <img src="store/screenshots/iphone/06-rewards.png" width="200"> |

| iPad | | |
|---|---|---|
| <img src="store/screenshots/ipad/01-gameplay.png" width="260"> | <img src="store/screenshots/ipad/03-expert.png" width="260"> | <img src="store/screenshots/ipad/04-levels.png" width="260"> |

## How it plays

- A bus lot is jammed with buses. Each bus has an arrow and can only drive that way.
- Tap a bus. If its road is clear, it leaves the lot and parks in a free **bay** at the station. If something is in the way, it **bumps** and you lose a move.
- Riders wait in line. The rider at the front boards a waiting bus of the same colour. A full bus departs and frees its bay.
- If every bay is full and nobody can board, the station **jams** and you lose. You also lose if you run out of moves.
- Every colour also has a shape (circle, square, triangle, star…), so the game is colour-blind friendly.

## Features

- **500 levels** in five bands (Tutorial 1–20, Easy 21–100, Medium 101–200, Hard 201–350, Expert 351–500), plus an endless mode after level 500
- Minibuses (4 seats), city buses (6) and double-deckers (8). Cones block lanes on later levels.
- **Procedural level generator** with a **solver**. Every level is checked to be solvable (see below).
- Six boosters, all earned by playing: Undo, Extra Bay, Call Riders, Repaint, Clear Cone, +5 Moves
- Stars, coins, daily rewards (7-day cycle), milestones every 25 levels, 12 achievements, a coins-only booster shop
- Unlockable bus themes (by stars) and rider hats (by coins)
- Original art drawn in code, and original sound effects and music synthesised by a script
- Haptics, separate sound and music volume, statistics screen, How to Play, About
- Twelve screens: Splash, Main Menu, Level Select, Gameplay, Pause, Level Complete, Level Failed, Settings, How to Play, Statistics, Rewards, About

## Project layout

```
BusRush/
  App/            App entry and screen router
  Models/         Core types (grid, bus, level) and colour palette/themes
  Engine/         GameState (rules + boosters), Solver, LevelGenerator
  Scene/          SpriteKit scene, bus nodes, texture factory (all art in code)
  ViewModels/     GameViewModel (one play session, undo history)
  Services/       Local progress (JSON), audio, haptics
  Views/          SwiftUI screens
  Resources/      Assets, privacy manifest, generated audio
BusRushTests/     Unit tests (rules, boosters, all 500 levels, save/load, privacy)
BusRushUITests/   UI navigation tests
Tools/            Audio generator, icon generator, screenshot script, privacy audit
store/            App Store text and screenshots
docs/             GitHub Pages: privacy policy; privacy audit; release guide
```

## Requirements and building

- Xcode 26 or newer (built and tested with Xcode 27.0, Swift 6.4)
- Deployment target: iOS 17.0, for iPhone and iPad, portrait only
- No third-party dependencies, no Swift packages, no CocoaPods

```bash
open BusRush.xcodeproj
```

Choose the **BusRush** scheme and an iPhone or iPad simulator, then press Run. From the command line:

```bash
xcodebuild -project BusRush.xcodeproj -scheme BusRush -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' build
```

## Tests

```bash
xcodebuild test -project BusRush.xcodeproj -scheme BusRush -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:BusRushTests
xcodebuild test -project BusRush.xcodeproj -scheme BusRush -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -only-testing:BusRushUITests
```

Results from the last run (12 Dec 2026, Xcode 27.0):

- **BusRushTests: 48 tests passed, 0 failed** (iPhone 17 Pro Max simulator)
- **BusRushUITests: 3 tests passed, 0 failed** (iPad Pro 13-inch M5 simulator)

What the tests cover: passenger matching and boarding order, bus movement and blocking, collisions with buses and cones, parking bays, station jams, running out of moves, winning, undo, restart, every booster, the 500 levels (count, uniqueness, determinism, well-formedness, the planned solution wins, and an **independent solver run that solves all 500**), endless levels, save/load round-trip and corrupt-file recovery, daily rewards, achievements, and privacy checks on the built app (no permission keys, no background modes, no embedded frameworks, privacy manifest).

## How levels are made and validated

`LevelGenerator` builds each level from its number with its own SplitMix64 random generator, so a level is the same on every device:

1. It places buses (and cones on later levels) on the grid.
2. It turns around or removes buses until the lot can always be emptied.
3. It plans a route that digs out buried buses while others wait in bays. Harder levels dig deeper and keep buses waiting longer.
4. It writes the rider line from that plan.
5. It replays the plan through the real game rules. A level that does not replay to a win is thrown away, so an impossible level can't be produced.

`Solver` is a separate depth-first search with memoised dead positions. The test suite uses it to solve all 500 levels independently, and the game uses it for the hint button on tutorial levels.

## Regenerating assets

```bash
python3 Tools/gen_audio.py
swift Tools/IconGen.swift BusRush/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
bash Tools/take_screenshots.sh <simulator-udid> iphone
```

## Privacy

Bus Rush collects **no data**. It has no network code, no SDKs, no advertising identifier and no permission prompts, and it saves progress only to a JSON file in the app's own storage. Run the static audit with:

```bash
./Tools/privacy_audit.sh
```

See [docs/PRIVACY_AUDIT.md](docs/PRIVACY_AUDIT.md) and the [privacy policy](https://sameer348.github.io/BUS-TRAFFIC-PUZZLE/privacy.html).

## App Store

- Store text, keywords and the privacy answers: [store/APP_STORE.md](store/APP_STORE.md)
- Signing, archive, TestFlight and the review checklist: [docs/RELEASE.md](docs/RELEASE.md)

The app has not been submitted to the App Store yet. Before submitting, set your own bundle ID and team (see the release guide).
