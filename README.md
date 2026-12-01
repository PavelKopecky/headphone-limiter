<p align="center">
  <img src="docs/assets/banner.png" alt="Headphone Limiter" width="100%">
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/popover-dark.png">
    <img src="docs/assets/popover-light.png" alt="The Headphone Limiter popover" width="300">
  </picture>
</p>

A macOS menu bar app that keeps your headphone listening level under a maximum you set in dB SPL, much like Reduce Loud Audio on iPhone. It is free.

Requires macOS 26 or later on Apple silicon.

> [!NOTE]
> This app is vibecoded: AI wrote all of it, and I have not reviewed any of the code. I'm making it public in case it's useful to someone else, not claiming it is perfect in any way. Contributions and suggestions for improvement are welcome.

## Install

1. Open `Headphone Limiter <version>.dmg` and drag Headphone Limiter to Applications.
2. Open it. It lives in the menu bar and has no Dock icon.
3. Choose your headphones from the menu under the output's name, and set the limit.

A DMG that is not signed with a Developer ID and notarized is blocked by Gatekeeper when downloaded. Allow it once in System Settings › Privacy & Security.

## How it works

The volume is capped so that even a full-scale signal stays under your limit. The cap comes from the headphones' specs: sensitivity, impedance, and the voltage of the Mac's headphone jack or of your DAC or amp. Wireless headphones use a nominal 110 dB at full scale, which you can calibrate. The app never raises the volume.

While the popover is open, it shows the loudest the headphones can reach at the current volume (`≤ 77 dB`), or the level of what is playing once it can capture audio. It captures only then, so macOS shows its recording indicator only while the popover is open. It asks for **System Audio Recording** the first time the popover opens, reads the level in memory and never records or stores audio. Without that permission it still limits the volume.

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
