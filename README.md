# Sweep

Compile Errors · document 05 · barrage surface.

A three-minute barrage survival run inside a field that is being reclaimed. You only move; the probes on the rig fire by themselves, and two probes of the same kind fuse into a stronger one.

- iOS 17+, iPhone and iPad, SwiftUI, no third-party dependencies, no network.
- One run = 3:00. Three shields, up to six. Patch choice every 45 s. One seeded field per day.
- `xcodegen generate` then open `Sweep.xcodeproj`, or use the two workflows:
  `Build` compiles simulator and unsigned device builds; `Shots` captures eight store screenshots.

## Layout

```
Sources/Core     Models, Engine (simulation), Progress (local only)
Sources/UI       Theme, FieldView (canvas), RunView (HUD, overlays)
Sources/App.swift  Home, launch routes for the screenshot pipeline
Resources/Assets.xcassets  Icon, accent, launch background
docs/            Landing page, privacy, support, icons (GitHub Pages)
```
