# Headphone Limiter

macOS 26+ menu bar app (Apple silicon, SwiftPM, no Xcode project) that keeps headphone level under a set dB SPL maximum. User-facing overview: `README.md`. Binding UI and model spec: `docs/DESIGN.md`.

## Commands

- `./build.sh` builds a release `dist/Headphone Limiter.app` (stripped, hardened runtime, symbols in `dist/Headphone Limiter.app.dSYM`) and never launches it. `--dmg` adds `dist/Headphone Limiter <version>.dmg`; `--icon` re-renders `Resources/AppIcon.icns` from `Tools/MakeIcon.swift`. `SIGN_IDENTITY=<identity>` signs with a stable identity; ad hoc otherwise. `NOTARY_PROFILE=<notarytool keychain profile>` with `--dmg` and `SIGN_IDENTITY` notarizes and staples the DMG.
- `./snapshots.sh [dir]` renders every popover state of `docs/DESIGN.md` §5 from the fixtures in `Tools/Snapshots.swift` to PNG (default `dist/snapshots`), light and dark at 2×, plus the menu bar glyphs at 4× and 1×. Run it again with Increase Contrast on for the `-contrast` variants. It compiles only `Model/`, `Catalog/` and `UI/` with `swiftc` and touches no audio, so agents may run it. Give every new state a fixture.
- `swift Tools/MakeBanner.swift docs/assets/banner.png` re-renders the README banner from `Resources/AppIcon.icns`. The README's popover images are `01-measuring` snapshots copied to `docs/assets/popover-{light,dark}.png`.
- `open "dist/Headphone Limiter.app"` runs the app; only with a person present (see Safety).
- Version: `CFBundleShortVersionString` in `Resources/Info.plist`. The build number is the git commit count, set by `build.sh`.

## Architecture (`Sources/HeadphoneLimiter`)

- `App/`: app entry and lifecycle. The `MenuBarExtra` scene, `AppDelegate` (starts the engine after launch, tears it down before quit) and the adapters that feed engine state to the views.
- `Audio/`: everything that talks to Core Audio. `LoudnessTap` (process tap, private aggregate device, real-time IO block), `AWeighting`, `OutputDevice` (default output, volume), `CoreAudioProperty` (listeners), and `Limiter`, the engine: it enforces the ceiling from volume and mute listeners, runs the tap and its 10 Hz tick only while the popover is open (measuring for display only), and publishes the `DisplaySnapshot`.
- `Model/`: plain values and pure rules. `HeadphoneProfile`/`HeadphoneSpec`, `LimitPolicy` (ceiling and zones), `ProfileMatching` (device → profile), `Settings` (the only UserDefaults owner), `DisplaySnapshot`/`MenuBarState`, and `LimiterActions` (what views may ask of the engine).
- `Catalog/`: preset data. `PresetCatalog` (built-in profiles) and `MacJack` (headphone-jack voltage of Apple silicon Macs).
- `UI/`: SwiftUI views. `PopoverView` (layout switch and main layout), `HeaderBar` (status circle, profile dropdown, Options menu, switch), `LevelPlatter` (hero, status glyph, meter), `ControlRows` (volume gauge and Limit grid rows, calibration row), `ChoiceTiles` (unknown output), `ProfileForm` (custom profiles), `LimitInput` (scroll and arrow-key limit input), `MenuBarLabel` (menu bar glyph) and `Design` (tokens and the `Motion` helpers).

## Invariants

- UserDefaults keys (domain `local.headphonelimiter`) are a compatibility contract: `enabled`, `limit.<profileId>`, `offset.<profileId>`, `assignments` (device UID → profile id or `"none"`), `customProfiles` (JSON), `recentProfiles`. The retired `showMenuBarLevel` and `captureConfirmedRequirement` are not read or written; do not reuse them. Built-in ids `dt770`, `airPodsPro2` and `generic` must keep resolving. Add keys; never rename or reinterpret them.
- The tap runs only while the popover is open and a profile applies, so the system's recording indicator shows only then. It is pre-volume and read-only: it measures the signal before device volume and is not in the playback path. Level = full-scale level + calibration offset + device volume gain + signal dBFS (A-weighted, 1 s).
- The ceiling always assumes a full-scale signal: max gain = limit − (full-scale level + calibration offset). The measurement only feeds the display and never moves the volume.
- The app never raises the volume. It only lowers it to the ceiling.
- No API reports System Audio Recording consent. Capture is confirmed by the first non-zero tap sample, once per session, and nothing about it is persisted; until then the hero shows the bound (`≤`, a full-scale signal at the current volume). Before confirmation, a tap that delivers exact zeros for 3 s is recreated once per opening. A denial is not detected and a tap error is only logged (`docs/DESIGN.md` §5 rules, §14).
- The built-in headphone jack is never auto-matched to a profile; without a stored choice it is an unknown output.
- No private API (the TCC SPI was removed) and no external dependencies.
- The tap's IO block runs on the real-time thread: no allocation, blocking locks (a try-lock only), logging or main-actor work there.
- Views take value types only (`DisplaySnapshot` and friends), never `Limiter` or `LoudnessTap`, so snapshots render without audio. `Model/`, `Catalog/` and `UI/` must not depend on `Audio/` or `App/`; `snapshots.sh` fails to compile if they do.

## Toolchain

- Minimum: Swift 6.2 with the macOS 26 SDK (`swift-tools-version:6.2`). The local toolchain is Command Line Tools only (Swift 6.4, macOS 27 SDK). No Xcode, so no `actool`: the icon is an `.icns`, not an Icon Composer file.
- The `@State` macro fails to build (SwiftUIMacros plugin missing). Use `ObservableObject` with `@StateObject`/`@Published`. Compile-check any other macro (`@Observable`, `#Preview`) before relying on it.
- Parallel agents build with their own scratch path, `swift build -c release --scratch-path .build/agent-<name>`, and delete it afterwards. `build.sh` uses `.build/release-app`.

## UI rules

- `docs/DESIGN.md` §13 is a closed text inventory: render no string outside it. No captions, hints, footers, status sentences or explanatory text; convey state with colour, shape and glyph (§1).
- Tokens (§2) live in `enum Design` (`UI/Design.swift`); no layout literals in views. Every animation and transition goes through the Reduce Motion–aware `Motion` modifiers there (`.motion`, `.motionTransition`, `.glassTransition`, `.numericTransition`, `.symbolReplaceTransition`, `.pulse`), never a raw `.animation`, `.transition` or `.glassEffectTransition`.
- System semantic colours only; hex values appear only in the icon.
- Liquid Glass: the popover is already glass. Only controls (buttons, tiles, menus) are glass; no `.glassEffect` cards or backgrounds. Group neighbouring glass controls in a `GlassEffectContainer`. Switch, slider and stepper stay native.
- Check every UI change in light, dark and Increase Contrast with `./snapshots.sh`.

## Safety

- Never test audio unattended. Do not launch the app, instantiate `Limiter` or `LoudnessTap`, change the system volume or output device, play audio, or trigger permission prompts without a person present. Hardware tests are done by a human.
