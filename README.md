# Compile Errors: Stack

Native SwiftUI build of the block-placement volume of the Compile Errors series.

- Bundle id `com.lixing.compileerrorsstack`, iOS 17+, iPhone and iPad, portrait on phone.
- Eight-by-eight archive surface, three blocks in the tray, no timer.
- Score: two points per cell placed, `80 × lines × chain` per clear, plus an 18-point
  bonus per cell for any rune that appears four or more times inside a clear.
- Daily grid: `FNV-1a("STACK" + UTC yyyy-MM-dd)` seeds a SplitMix64 stream, so the same
  date hands out the same blocks on every device and on the web prototype.
- Endless run uses a clock seed and stores its own best.
- Everything is local: no accounts, no network calls, no third-party SDKs.

## Layout

    Sources/Core/Models.swift    runes, piece catalogue, seed hashing
    Sources/Core/Engine.swift    board, tray, clears, chains, preview fixtures
    Sources/Core/Progress.swift  best scores and days opened
    Sources/UI/Theme.swift       desk palette and shared parts
    Sources/UI/Board.swift       grid, cell tiles, piece rendering
    Sources/UI/PlayView.swift    drag placement, HUD, game-over panel
    Sources/App.swift            entry, home desk, `--screen=` preview routes
    docs/                        public landing, privacy and support pages
    shots/                       simulator screenshots for the store listing

## Build

    xcodegen generate
    xcodebuild -project Stack.xcodeproj -scheme Stack -sdk iphonesimulator \
      -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build

Screenshots: `.github/workflows/shots.yml` launches the app with `--screen=home|play|verdict`
on an iPhone 16 Pro Max and an iPad Pro 13-inch and writes `shots/*.png`.

Signed device builds go out through `lm203688/followdeck-ios` (`game-release.yml`,
`game_repo=lm203688/stack`, `project_name=Stack`, `scheme=Stack`).
