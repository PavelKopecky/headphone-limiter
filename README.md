# Headphone Limiter

A macOS menu bar app that keeps your headphone listening level under a maximum you set in dB SPL, much like Reduce Loud Audio on iPhone. It is free.

Requires macOS 26 or later on Apple silicon.

## Install

1. Open `Headphone Limiter <version>.dmg` and drag Headphone Limiter to Applications.
2. Open it. It lives in the menu bar and has no Dock icon.
3. Choose your headphones from the menu under the output's name, and set the limit.

A DMG that is not signed with a Developer ID and notarized is blocked by Gatekeeper when downloaded. Allow it once in System Settings › Privacy & Security.

## Permission

The app needs **System Audio Recording** to measure what is playing. It reads the level of the audio in memory and never records or stores it.

macOS asks on first use. If access is denied, the popover shows **Allow Audio Recording…**, which opens the matching pane in System Settings. Without access, the app still caps the volume for a worst-case, full-scale signal.

## How the estimate works

```
level (dB SPL) = full-scale level of the headphones on this output
               + your calibration offset
               + device volume (dB)
               + measured signal (A-weighted, dBFS)
```

- **Full-scale level** comes from the headphones' specs: sensitivity, impedance, and the voltage of the Mac's headphone jack or of your DAC or amp. Wireless headphones use a nominal 110 dB, which you can calibrate.
- **Measurement** uses a Core Audio process tap. It sees the signal before the device volume is applied, and it only reads audio: it is not in the playback path.
- **Enforcement.** The volume is capped at the setting that keeps a loud master (−6 dBFS) under your limit, or a full-scale signal when audio cannot be measured. If a passage still measures above the limit, the volume is lowered to 1 dB below it. The app never raises the volume.

Built-in profiles cover common wired headphones and IEMs, every AirPods model and Beats. AirPods and Beats are recognised automatically. You can add your own headphones from their specs.

## Limitations

- **It is an estimate, not a measurement at your ear.** Profiles use nominal specs. Fit and seal, ear-pad wear, unit-to-unit variance, EQ, spatial audio and the processing inside wireless headphones all change the real level. Use calibration to correct for a known offset.
- **It is not a medical or hearing-protection device.**
- It can only limit an output whose volume macOS can set. For an output with a fixed volume, the menu bar item shows a warning.

## Building

You need the Command Line Tools with Swift 6.2 or later (macOS 26 SDK). Xcode is not required.

```sh
./build.sh          # dist/Headphone Limiter.app
./build.sh --dmg    # also dist/Headphone Limiter <version>.dmg and its dSYM.zip
./build.sh --icon   # also re-render Resources/AppIcon.icns from Tools/MakeIcon.swift
./snapshots.sh      # every popover state as PNG in dist/snapshots, without audio
```

The version is `CFBundleShortVersionString` in `Resources/Info.plist`. The build number is the git commit count, so `--dmg` builds only from a clean, committed tree.

Set `SIGN_IDENTITY` to a code-signing identity (`security find-identity -v -p codesigning`) to sign with it, with the hardened runtime and a secure timestamp. Without it the app is signed ad hoc, and macOS asks for audio permission again after every rebuild. To notarize a Developer ID build, store credentials once with `xcrun notarytool store-credentials <profile>`, then run `NOTARY_PROFILE=<profile> SIGN_IDENTITY=<identity> ./build.sh --dmg`.

The release binary is stripped. The symbols of the latest build are in `dist/Headphone Limiter.app.dSYM`, and `--dmg` also writes `dist/Headphone Limiter <version> (<build>).dSYM.zip`, which later builds leave in place. Keep that file with each release to symbolicate its crash reports.

Development notes are in [CLAUDE.md](CLAUDE.md). The design specification is [docs/DESIGN.md](docs/DESIGN.md).
