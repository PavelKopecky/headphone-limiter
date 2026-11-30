# Headphone Limiter: final design spec (macOS 26, Liquid Glass)

This spec is binding.

## 1. Principles

1. **Glass is the control layer.** The MenuBarExtra window is already a Liquid Glass panel. Nothing inside it gets `.glassEffect` as a card. Only buttons, tiles and menus are glass. Native `Toggle(.switch)`, `Slider` and `Stepper` bring their own glass knobs.
2. **One platter.** Only the level (number + meter) sits on a platter. Everything else sits directly on the panel.
3. **State is colour + shape + glyph.** Every colour cue has a non-colour twin (position, glyph or opacity), to satisfy Differentiate Without Colour.
4. **Closed text inventory (§13).** No string outside it may be rendered.
5. **Stable geometry.** OK, loud, over, silent, muted and worst case share one layout. The window resizes only on a mode change: form, unknown output, not limited, no output, calibration row, or permission button.

---

## 2. Tokens

Put all tokens in one `enum Design` (static lets), shared by the app and the snapshot tool.

### 2.1 Layout (pt)

| Token | Value |
|---|---|
| `popoverWidth` | 300, fixed (`.frame(width: 300)`) |
| `outerPadding` | 14 on all sides (content width 272) |
| `sectionSpacing` | 12: header → platter, platter → gauge, gauge → limit row, limit row → calibration row, last row → permission button |
| `platterPadding` | 12 (platter content width 248) |
| `headerHeight` | 36 |
| `statusCircle` | 30 diameter, glyph 14 pt semibold |
| `headerSpacing` | 10 (HStack), name stack inner spacing 1 |
| `heroRowHeight` | 52, fixed in every state |
| `heroToMeter` | 10 |
| `meterLaneHeight` | 14; segment height 8, centred |
| `meterSegments` | 35 (40–110 dB, 2 dB each); gap 2; width = (248 − 34·2) / 35 ≈ 5.14 |
| `limitMarker` | 2 × 14 capsule (overhangs the segments 3 pt above and below) |
| `gaugeTrack` | height 4; `ceilingMarker` 2 × 12 capsule; speaker glyphs 11 pt; HStack spacing 8 |
| `limitRow` | height 22; value label fixed width 52, trailing |
| `calibrationRow` | height 22 |
| `permissionButton` | full width, height 28 (`.controlSize(.regular)`) |
| `tile` | 2 tiles, each (272 − 10) / 2 = 131 wide, min height 72, gap 10; symbol 20 pt; VStack spacing 6 |
| `formRow` | height 32; inset divider leading 12; numeric field width 64 |
| `hoverHighlightPadding` | 4 horizontal, 1 vertical |

Resulting heights:
- main state ≈ 238 pt;
- with the calibration row ≈ 272;
- not limited / no output ≈ 64.

### 2.2 Radii and shapes

| Element | Shape |
|---|---|
| Popover | system, untouched |
| Level platter | `.rect(corners: .concentric(minimum: 14), isUniform: true)`. If concentric resolution looks wrong on hardware: `RoundedRectangle(cornerRadius: 14, style: .continuous)` |
| Choice tiles | `.buttonBorderShape(.roundedRectangle(radius: 14))` |
| Form group | same as the platter |
| Meter segments | `RoundedRectangle(cornerRadius: 1.5, style: .continuous)` |
| Gauge track, gauge fill, markers, rest bar, hover highlight | `Capsule` |
| Options button | `.buttonBorderShape(.circle)` |
| Status circle | `Circle` |

### 2.3 Typography

The typeface is SF Pro, default design, everywhere. No Rounded design. Every numeral uses `.monospacedDigit()`.

| Role | Style |
|---|---|
| Device name | `.headline` (13 semibold), `lineLimit(1)`, tail truncation |
| Profile pop-up label | `.subheadline` (11), `.secondary`, `lineLimit(1)`, middle truncation |
| Hero number | `.system(size: 44, weight: .semibold)` |
| Hero unit `dB` | `.system(size: 17, weight: .medium)`, `.secondary` |
| Hero `≤` prefix | `.system(size: 26, weight: .regular)`, `.secondary` |
| Status glyph | `.system(size: 17)`, palette rendering |
| Limit label | `.body` (13) |
| Limit value | `.body`, `.secondary` |
| Calibration value | `.subheadline`, `.secondary` |
| Tile label | `.subheadline.weight(.medium)` |
| Form labels and fields | `.body`; fields trailing-aligned |
| Form result | `.title3.weight(.semibold)` (15) |
| Form issue | `.subheadline`, `.secondary` |
| Menu bar level | system menu bar font, `.monospacedDigit()` |

### 2.4 Colour

These are system semantic colours only. There are no hex values in the app UI; hex appears only in the icon.

| Token | Value | Used on |
|---|---|---|
| `zoneOK` | `Color.green` | meter segments below limit − 5 |
| `zoneLoud` | `Color.yellow` | segments from limit − 5 to the limit |
| `zoneOver` | `Color.red` | segments above the limit; over-limit glyph |
| `attention` | `Color.orange` | attention glyph, permission button tint, ceiling marker when engaged, form issue icon |
| accent | `Color.accentColor` | status circle (active), slider fill, switch, Save |
| `unlit` | `.fill.tertiary` | unlit segments, gauge track |
| `aboveCeiling` | `.quinary` | gauge range from the ceiling to 1 |
| `platter` | `.fill.quaternary` | level platter, form group, hover highlight |
| `gaugeFill` | `.primary.opacity(0.85)` | volume fill |
| `restBar` | `.tertiary` | silent rest bar |

Rules:
- Zone colours are applied to fills and glyphs only, never to text. The hero number stays `.primary`, or `.secondary` when disabled or worst case.
- Segment colour is positional: each segment is coloured by its own dB band, not by the current level.
- Increase Contrast and Reduce Transparency come from the hierarchical styles and system glass. There are no custom branches.

### 2.5 Glass map

| Surface | Treatment |
|---|---|
| Root / popover | none (no `.glassEffect`, no `.background`) |
| Platter, meter, gauge, text | plain shapes |
| Status circle | solid fill (it is an indicator, not a control) |
| Options button | `Menu` + `.buttonStyle(.glass)`, `.buttonBorderShape(.circle)`, `.controlSize(.small)`, `.menuIndicator(.hidden)`, in `GlassEffectContainer(spacing: 4)` |
| Profile pop-up | borderless (`.menuStyle(.button)`, `.buttonStyle(.borderless)`), hover highlight capsule |
| Choice tiles | suggestion tile `.glassProminent`; others `.glass`; `GlassEffectContainer(spacing: 4)`; leave with `.glassEffectTransition(.materialize)` |
| Permission button | `.buttonStyle(.glassProminent)`, `.tint(.orange)` |
| Form Cancel / Save | `.glass` / `.glassProminent`, in `GlassEffectContainer(spacing: 4)` |
| Form Delete | `.buttonStyle(.borderless)`, `.foregroundStyle(.red)` |
| Switch, slider, stepper | native |

### 2.6 Motion

Every animation goes through one helper, which reads `@Environment(\.accessibilityReduceMotion)`.

| What | Animation | Reduce Motion |
|---|---|---|
| Hero number | `.contentTransition(.numericText(value:))`, `.snappy(duration: 0.25)`, keyed on the **rounded Int** | `.opacity`, 0.2 s |
| Number ↔ rest bar ↔ muted glyph | `.transition(.blurReplace)`, `.smooth(duration: 0.25)` | `.opacity` |
| Meter lit count | not animated (meters are instant) | same |
| Segment colour change | `.easeOut(duration: 0.12)` | same |
| Limit marker / ceiling marker position | `.smooth(duration: 0.2)` | same |
| Gauge fill | `.smooth(duration: 0.2)`; backstop drop `.spring(duration: 0.3, bounce: 0.15)` | `.easeOut(duration: 0.15)` |
| Ceiling push-back | marker scale 1 → 1.35 → 1, `.spring(duration: 0.35, bounce: 0.3)`, keyed on `ceilingPushCount` | 0.2 s opacity blink |
| Over-limit glyph | `.symbolEffect(.bounce, value: reductionCount)`; appear/disappear `.contentTransition(.symbolEffect(.replace))` | no bounce |
| Status circle | fill `.smooth(duration: 0.25)`; glyph `.contentTransition(.symbolEffect(.replace))` | fill fade only |
| Mode change (main ↔ form ↔ tiles ↔ header-only) | `.transition(.blurReplace)`, `.smooth(duration: 0.3)` | `.opacity` |
| Calibration row / permission button | `.transition(.opacity.combined(with: .move(edge: .top)))`, `.smooth(duration: 0.25)` | `.opacity` |
| Form rows appearing | same as the calibration row | `.opacity` |

---

## 3. Component inventory

| Component | Responsibility | Input (value types only) |
|---|---|---|
| `PopoverView` | Switches layout by `PopoverMode`; owns transitions | `DisplaySnapshot`, `PopoverUIState` |
| `HeaderBar` | Status circle, name stack, options, switch | mode, device name, profile, enabled |
| `StatusCircle` | Profile symbol on accent or neutral fill | symbol, active |
| `ProfileMenu` | The dropdown (§8) | catalogue, current, recents, flags |
| `OptionsMenu` | `ellipsis` menu (§9) | launch-at-login state, show-level flag |
| `LevelPlatter` | `HeroRow` + `LevelMeter`; one accessibility element | reading, limit, enabled |
| `HeroRow` | prefix / number / rest bar / muted glyph, unit, trailing `StatusGlyph` | reading, status |
| `StatusGlyph` | over-limit arrow or attention triangle | status, reductionCount |
| `LevelMeter` | One `Canvas`: 35 segments + limit marker | level, limit, style (normal / bound / mono) |
| `VolumeGauge` | Read-only track, fill, above-ceiling range, ceiling marker | volume, ceiling, engaged, pushCount |
| `LimitRow` | "Limit", `Slider(70...100)` whole-dB, value | limit, enabled |
| `CalibrationRow` | `tuningfork`, value, `Stepper(-15...15)` | offset |
| `PermissionButton` | Opens the Audio Recording privacy pane | — |
| `ChoiceTiles` | Unknown-output tiles | suggestion, catalogue |
| `ProfileForm` | Create / edit custom profile | `ProfileDraft` (`ObservableObject`) |
| `MenuBarLabel` | Template glyph (§10) + optional level | `MenuBarState` (throttled) |
| `MenuBarGlyph` | Draws the template `NSImage` variants in code | variant |

Local UI state lives in `final class PopoverUIState: ObservableObject` (`@StateObject`, no `@State`):
- `page` (`.main` / `.form(ProfileDraft)`);
- `isCalibrating`;
- `deleteArmedUntil`.

It resets when the popover closes.

---

## 4. Main layout (profile active, measuring)

```
┌──────────────────────────────────────────┐ 300
│ (◉) External Headphones        (…)  [━●] │ header 36
│     DT 770 Pro 80 Ω ⌃⌄                   │
│ ╭──────────────────────────────────────╮ │ 12
│ │ 72 dB                             ⓘ  │ │ hero row 52 (glyph slot trailing)
│ │ ▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▯▯▯▯▯▯▯┃▯▯▯▯▯▯▯▯▯▯▯ │ │ meter lane 14
│ ╰──────────────────────────────────────╯ │
│ 🔈 ━━━━━━━━━━━━━━━━━┃·············· 🔊  │ gauge 12
│ Limit  ━━━━━━━━━━━◯────────────  85 dB   │ limit row 22
│ 𝄞     +2 dB                      [−|+]   │ calibration row (conditional)
└──────────────────────────────────────────┘
```

### 4.1 Header

`HStack(spacing: 10)`:

- `StatusCircle`. The glyph is the profile's `symbol`:
  - `headphones`, `airpods`, `airpods.gen3`, `airpods.gen4`, `airpodspro`, `airpods.pro`, `airpodsmax`, `earpods`, `earbuds`, `beats.headphones`, `beats.earphones`, `beats.fitpro`, `beats.solobuds`, `beats.studiobuds`, `beats.studiobuds.plus`, `beats.powerbeats.pro`, `beats.powerbeats.pro.2` (all verified to exist; `airpods.gen4.anc` does **not** exist, so use `airpods.gen4` for both AirPods 4 models);
  - the circle is accent with a white glyph when limiting is on and a profile applies, otherwise `.fill.tertiary` with a `.secondary` glyph.
- Name stack `VStack(alignment: .leading, spacing: 1)`:
  - device name;
  - `ProfileMenu` label: `Text(profileName)` + `Image(systemName: "chevron.up.chevron.down")` at 8 pt semibold `.tertiary`, with `.menuIndicator(.hidden)` and `.fixedSize()`;
  - on hover, a `.fill.quaternary` capsule behind the label;
  - the label is disabled while the form is open, and hidden in the unknown-output and no-output states.
- `Spacer(minLength: 8)`.
- `OptionsMenu` (`ellipsis`).
- The switch, trailing-most: `Toggle(isOn:)`, `.toggleStyle(.switch)`, `.controlSize(.small)`, `.labelsHidden()`. It is disabled (not hidden) when no profile applies.

### 4.2 Level platter

**Hero row.** `HStack(alignment: .firstTextBaseline, spacing: 3)`, fixed height 52:
- optional `≤`;
- the number, the rest bar or the muted glyph;
- `dB`;
- `Spacer`;
- the `StatusGlyph` slot: 22 × 22, always reserved, centred on the number's cap height through `.alignmentGuide`.

**Rest bar (silent).** This fixes the "––" bug. No dash character is rendered anywhere.
- `Capsule` 24 × 4, `.tertiary`, vertically centred on the digits' x-height, leading-aligned where the number would start.
- `dB` stays visible, in `.tertiary`.

**Meter.** One `Canvas`. Lit count = `floor((level − 40) / 70 × 35)`, clamped to 0…35. The limit marker sits at the exact limit fraction (it may fall mid-segment), in `.primary`.

### 4.3 Volume gauge (read-only, on the panel)

`speaker.fill` · track · `speaker.wave.3.fill` (both 11 pt, `.secondary`). There is no knob and no dB readout.
- **Track:** capsule in `.fill.tertiary`. The range from the ceiling to the end is overdrawn in `.quinary`.
- **Fill:** from 0 to the volume, `gaugeFill`, minimum width 4.
- **Ceiling marker:** at `maxVolumeFraction`, `.secondary`. It turns `attention` and pulses when engaged. It moves live while the Limit slider is dragged; that live link is the explanation.
- **Hidden** when the device has no volume control.

### 4.4 Limit row

`HStack(spacing: 10)`: `Text("Limit")` · `Slider(value: wholeDB, in: 70...100)` (regular size, no ticks) · `Text("85 dB")` (fixed 52 wide, trailing).
- The binding rounds to whole dB.
- Writes go to `limits[profile.id]`, persisted under `limit.<id>`.
- Every change is persisted, whatever made it (drag, arrow keys, VoiceOver, scroll). `Settings` writes only that profile's key, and only when the whole-dB value changes.

### 4.5 Calibration row

Shown only when `profile.needsCalibration` **and** (offset ≠ 0, or `isCalibrating` is true).

`HStack(spacing: 10)`: `Image(systemName: "tuningfork")` 13 pt `.secondary` · `Spacer` · `Text("+2 dB")` (fixed 52, trailing) · `Stepper("", value:, in: -15...15, step: 1).labelsHidden()`.
- The values are `+N dB`, `0 dB` and `−N dB` (U+2212).
- Writes go to `offsets[profile.id]`, persisted under `offset.<id>`.
- The live hero above shows the effect.
- `isCalibrating` is set by the dropdown's "Calibrate…" item and cleared when the popover closes. A non-zero offset therefore keeps the row visible, and calibration is never silently hidden.

### 4.6 Permission button

Shown only in the *probably denied* state, after the last row: `Button { Label("Allow Audio Recording…", systemImage: "waveform.badge.mic") }`, full width. It opens `x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture`.

---

## 5. States

The UI reads one derived mode, computed once per tick in the model and published only when it changes (§14).

| # | State | Trigger | Header (circle / pop-up / switch) | Hero | Meter | Status glyph | Gauge | Limit / calib | Menu bar |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Measuring, OK | measured level ≤ limit − 5 | accent / profile / on | `72 dB` primary | lit, green | — | normal | shown | glyph (+ `72 dB`) |
| 2 | Loud | limit − 5 < level ≤ limit + 0.5 | same | `83 dB` | reaches the yellow band | — | normal | shown | same |
| 3 | Over limit | level > limit + 0.5, or a backstop reduction in the last 2 s | same | number stays primary | reaches the red band | `arrow.down.circle.fill`, white on red, bounces on each reduction | fill springs down | shown | same |
| 4 | Silent | measuring, no signal, not muted | same | rest bar + `dB` tertiary | all unlit | — | normal | shown | glyph, no number |
| 5 | Muted | device muted | same | `speaker.slash.fill` 28 pt `.tertiary` in the number slot; `dB` hidden | all unlit | — | fill opacity 0.3 | shown | glyph, no number |
| 6 | Ceiling engaged | volume ≥ ceiling − 0.005, or a ceiling push in the last 2 s | same | as measured | as measured | as measured | marker orange, pulses per push | shown | same |
| 7 | Worst case, waiting | capture not yet confirmed this session, no playback detected | same | `≤ 77 dB`, number `.secondary` | zone colours at 40 % opacity | — | normal | shown | glyph, no number |
| 8 | Worst case, probably denied | output running while the tap delivers exact zeros for 3 s, again for 3 s after one tap restart, and capture never confirmed for this code | same | `≤ 77 dB` | 40 % | `exclamationmark.triangle.fill` orange | normal | shown + permission button | glyph + attention dot |
| 9 | Worst case, tap error | tap failed to start | same | `≤ 77 dB` | 40 % | orange triangle, `.help(error)` | normal | shown | glyph + attention dot |
| 10 | No volume control | profile applies, device has no settable volume | same | measured level, fixed-gain estimate | normal | orange triangle | hidden | shown | glyph + attention dot |
| 11 | Limiting disabled | switch off | `.fill.tertiary` / profile / off | number `.secondary` | lit segments monochrome `.secondary`, no limit marker | — | no `.quinary` range, no marker | shown at 0.5 opacity, still adjustable | slashed glyph |
| 12 | Unknown output | headphone-like output (jack, USB, Bluetooth), no match, no stored choice | `.fill.tertiary` + `headphones` / hidden / disabled | replaced by choice tiles (§6) | — | — | — | — | glyph + attention dot |
| 13 | Not limited | stored "none", or auto-classified speakers / HDMI / DisplayPort / AirPlay / virtual / aggregate | `.fill.tertiary` + `hifispeaker.fill` / `Not Headphones` / disabled | header only | — | — | — | — | glyph at 40 % alpha |
| 14 | No output device | device == nil | `.fill.tertiary` + `speaker.slash.fill`; name slot `No Output`; pop-up hidden; switch disabled | header only | — | — | — | — | glyph at 40 % alpha |
| 15 | Custom profile form | New / Edit / Duplicate | header stays; pop-up disabled | replaced by the form (§7) | — | — | — | — | unchanged |
| 16 | Calibrating | "Calibrate…" chosen, or offset ≠ 0 | unchanged | live | live | live | live | calibration row shown | unchanged |

Rules:
- "Starting" is not a state. It renders as state 7.
- Precedence of the trailing glyph: attention (8, 9, 10) over over-limit (3).
- In state 10, the attention glyph stays and the over-limit arrow is not shown, because the app cannot lower the volume.
- States 1–11 and 16 share one layout. Only the conditional rows (calibration row, permission button) and the gauge in state 10 add or remove height.
- Mute does not skip the ceiling check. The UI is unaffected.
- The ceiling assumes a full-scale signal (the stricter ceiling) only while the measurement is known to be missing: in states 8 and 9. Otherwise, state 7 included, it assumes loud music, so a launch, a new output with nothing playing, or the tap restart that follows a just-granted permission does not lower the volume.

**Accessibility** for these states:

| Element | Label | Value | Notes |
|---|---|---|---|
| Platter (one element) | "Headphone Level" | "72 decibels, limit 85" / "Silent" / "Muted" / "At most 77 decibels" | trait `.updatesFrequently` |
| Status glyph | "Over Limit" / "Audio Recording Not Allowed" / "Audio Unavailable" / "No Volume Control" | — | |
| Gauge | "Volume" | "62 percent, maximum 70 percent" | |
| Status circle | — | — | `.accessibilityHidden(true)`; the pop-up conveys the profile |

---

## 6. Unknown output: choice tiles

Two tiles in `GlassEffectContainer(spacing: 4)`, HStack spacing 10. Each tile: `VStack(spacing: 6) { Image (20 pt); Text }`.

| Tile | With a suggestion | Without a suggestion |
|---|---|---|
| Left | `Menu(primaryAction: assign(suggestion))`, `.glassProminent`. Symbol and name of the suggested profile. Click assigns it; the menu indicator (`chevron.down` 9 pt after the text) opens the full catalogue (§8.1, catalogue part only) | `Menu`, `.glass`, `headphones` + `Headphones` + `chevron.down`; opens the full catalogue |
| Right | `Button`, `.glass`, `speaker.wave.2` + `Not Headphones` → `assign(nil)` | same |

- **Suggestion source.** A Bluetooth product ID (`modelUID`) match against preset `productIDs` comes first. If there is none, a name-pattern match is used. An auto-match never reaches this state: it is applied directly.
- **On a choice:** the tiles leave with `.glassEffectTransition(.materialize)`, and the main layout arrives with `.blurReplace` (0.3 s).
- **Exit from the form:** choosing "New Headphones…" from the left tile's catalogue opens the form. Saving assigns the new profile to this output.

---

## 7. Custom profile form

The form replaces everything below the header. The header stays, with its pop-up disabled. There is no title. The Name field comes first, and the Delete button's presence marks edit mode.

```
╭──────────────────────────────────────╮  form group (platter style)
│ Name                      My DT 770  │  row 32
│──────────────────────────────────────│
│ Connection     Mac Headphone Jack ⌃⌄ │
│──────────────────────────────────────│
│ Sensitivity          96   dB/mW ⌃⌄   │
│──────────────────────────────────────│
│ Impedance            80   Ω          │  only when needed
│──────────────────────────────────────│
│ Voltage              2.0  V          │  DAC or Amp only
╰──────────────────────────────────────╯
 🔊                             ≈ 109 dB    result row, height 28
 Delete                 ( Cancel ) ( Save )
```

**Rows** are `HStack { Text(label); Spacer(); field; unit }`:
- Numeric fields are `TextField("", text:)` with `.textFieldStyle(.plain)`, trailing alignment, width 64. The unit is `.secondary`.
- Name is flexible and trailing-aligned, with the prompt `Name`, and is focused on appear (`@FocusState`).

**Connection** is a borderless `.menu` picker with `Mac Headphone Jack`, `DAC or Amp`, `Wireless`.
- `Wireless` hides the sensitivity, impedance and voltage rows.
- The Mac jack voltage is derived from the Mac model (`hw.model` against the jack table), and falls back to the highest voltage for unknown models. It is never a field.

**Sensitivity unit** is a borderless `.menu` picker (`dB/mW`, `dB/V`) with `.fixedSize()`.
- Impedance is shown when the unit is dB/mW or the connection is Mac Headphone Jack.
- Voltage is shown for DAC or Amp only.

**Result row** (fixed 28 pt slot):
- **Valid:** `speaker.wave.3.fill` `.secondary` leading. Trailing is `≈ 109 dB` (whole dB) in the result style, with `numericText`. Wireless always shows `≈ 110 dB`.
- **A non-empty field is out of range:** `exclamationmark.circle.fill` orange plus the range text, and the offending row's label turns `.red`. The range texts are `70–130 dB`, `8–1000 Ω` and `0.1–10 V`. `Issue` must therefore carry its field.
- **Empty required fields:** Save is disabled, and nothing is shown.
- The Mac-jack ">1 kΩ" message is dropped, because it is the same bound as `8–1000 Ω`.

**Buttons:**
- **Cancel** and **Save** sit trailing. Save is the default action (Return) and is disabled until valid; Cancel responds to Esc.
- **Delete** sits leading and appears only when editing. It is two-step: the first click arms it and the label becomes `Delete?` for 3 s; a second click deletes. Do not use `confirmationDialog`, because it can dismiss the MenuBarExtra window.

**On save:**
- A new or duplicated profile is assigned to the current output.
- An edit keeps the id, so `limit.<id>` and `offset.<id>` survive.
- When the connection changes away from wireless, the stored offset is cleared.

**Transitions:** in and out with `.blurReplace` (0.3 s). Rows appear and disappear with the row transition in §2.6.

---

## 8. Dropdown (profile pop-up)

A native `Menu`, which becomes an NSMenu with keyboard navigation and type-select.
- Items are `Toggle(isOn:)` with `Label(name, systemImage: symbol)`, so the current choice gets the native checkmark wherever it appears.
- Choosing an item assigns it immediately, and the popover stays open.

### 8.1 Structure

```
✓ DT 770 Pro 80 Ω                         current
  AirPods Pro 3                           up to 3 recents (should, §12), no header
──────────
  AirPods                ▸  every AirPods model, newest first
  Beats                  ▸  models, newest first
  Over-Ear & On-Ear      ▸  brand ▸ model
  In-Ear                 ▸  brand ▸ model (IEMs, earbuds, EarPods under Apple)
  Generic Headphones
──────────
  My Headphones                           native section header; only if custom profiles exist
  My DT 770
──────────
  New Headphones…
  Edit "My DT 770"…                       only when the current profile is custom
  Duplicate "DT 770 Pro 80 Ω"…            only when the current profile is a wired preset
  Calibrate…                              only when the current profile needsCalibration
──────────
  Not Headphones                          speaker.wave.2; checked when not limited
```

### 8.2 Rules

- **Auto-match.** The auto-matched profile shows checked when it applies. Selecting the profile that auto-match would produce **removes** the device's entry in `assignments`. Selecting anything else stores it. There is no "Automatic" item.
- **Sorting.** Brands sort alphabetically and case-insensitively; models sort by name within a brand. Over-Ear and In-Ear always use brand submenus.
- **Model fields the presets work must provide:** `category` (`airpods` / `beats` / `overEar` / `inEar` / `generic`), `brand`, `symbol`, `productIDs`, `namePatterns`, and a release order for AirPods/Beats.
- **Duplicate** opens the form prefilled with the preset's spec, and the name `<preset name> Custom`.
- **Existing data.** The built-in ids `dt770`, `airPodsPro2` and `generic` keep working. `generic` is the "Generic Headphones" item.

---

## 9. Options menu (`ellipsis`)

```
✓ Show Level in Menu Bar          default on (today's behaviour); new key `showMenuBarLevel`
  Open at Login                   SMAppService.mainApp; checkmark from .status; default off (no auto-registration)
──────────
  About Headphone Limiter         NSApp.activate(); NSApp.orderFrontStandardAboutPanel(nil)
  Quit Headphone Limiter     ⌘Q
```

- The About panel is the standard one. It shows the icon, the name and "Version X (build)" from `CFBundleShortVersionString` / `CFBundleVersion`. Set no `NSHumanReadableCopyright` or credits.
- ⌘Q also works while the popover is key.
- The old footer Quit row is removed.

---

## 10. Menu bar item

The item is a custom template glyph drawn in code (`MenuBarGlyph`, an `NSImage` with `isTemplate = true`, drawn at 1× and 2×). It is the icon's motif, a capped meter, and is not confused with the system Sound item's `headphones` glyph.

**Glyph geometry.** The canvas is 18 × 16 pt, measured y-down from the top-left.

| Element | Geometry |
|---|---|
| Ceiling line | capsule from x 1 to 17, y 3.0 to 4.5 |
| Bars | 5 bars, each 2 pt wide with 1.5 pt gaps (x 1–17); bottoms at y 15, with the bottom corners rounded 1 pt |
| Bars 2–4 | tops at y 5.5 (1 pt below the line), flat |
| Bars 1 and 5 | tops at y 9.5, fully rounded |

**Variants:**

| Variant | States | Drawing |
|---|---|---|
| Active | 1–7, 15, 16 | glyph |
| Attention | 8, 9, 10, 12 | glyph + 4 pt dot centred at (16, 2), knocked out with a 1.5 pt clear ring |
| Disabled | 11 | glyph + diagonal slash from (2, 1) to (16, 15), 1.5 pt, with a 1.25 pt clear gap on each side |
| Inactive | 13, 14 | glyph at 40 % alpha |

**Level text** is shown when "Show Level in Menu Bar" is on and the state is 1, 2, 3, 6 or 10 (a real measurement):
- format `72 dB`, `.monospacedDigit()`;
- hidden when silent, muted, worst case, disabled or inactive.

**Performance.** The label observes a derived `MenuBarState` (variant + `Int?` level). It is published only when the value changes, and the level is throttled to at most 2 Hz. The label never observes the 10 Hz feed.

**Accessibility:** label "Headphone Limiter", value `72 dB` when shown.

---

## 11. App icon

**Concept:** a level meter capped by a ceiling line under a headphone band. The menu bar glyph shares the motif.

**Canvas.** 1024 × 1024, coordinates y-down. The body is the macOS 26 squircle: 824 × 824 at (100, 100), continuous corner radius 185, with the system drop shadow baked into the margin.

| Layer (back → front) | Geometry | Fill |
|---|---|---|
| Background | full body | linear, top `#2B3150` → bottom `#10131F` |
| Headphones | arc centre (512, 560), radius 250, stroke 70, round caps, from 180° to 360° (the top half); ear cups are rounded rects 132 × 236, radius 56, centred at (262, 640) and (762, 640); the inner 46 of each cup is the ear pad | `#FFFFFF` → `#E1E5ED` at 92 %; pads `#B4BBCB` → `#8E97AB` |
| Meter | 5 bars 44 wide with 18 gaps (x 366–658), baseline y 760; natural heights 120 / 200 / 280 / 200 / 120; bars 2–4 clipped flat at y 560 (top radius 6); bars 1 and 5 fully rounded (radius 22) | linear per bar, bottom `#2FD6B5` → top `#4AA8FF` |
| Ceiling line | capsule 320 × 18 centred at (512, 542) | `#FFFFFF` 100 %, outer glow blur 12, white at 35 % |

**Appearances.**
- Dark: background `#1A1D2E` → `#0B0D16`.
- Tinted and clear: a luminance hierarchy of ceiling line > headphones > bars, so the concept reads by shape alone.

**Small sizes.**
- 16 and 32 px: hand-tuned renders with 3 bars (2–4 only), no glow, a ceiling line at least 2 px thick, and cups simplified to solid capsules.
- 64 px and up: the full geometry.

**Delivery** (Command Line Tools only):
- A dev script (Swift + CoreGraphics, with the geometry as named constants) renders `AppIcon.iconset` (16…512 @1x/@2x).
- `iconutil -c icns` turns it into `AppIcon.icns`, which `CFBundleIconFile` points to.
- An `.icns` carries only the light appearance. The dark, tinted and clear appearances need an Icon Composer file, which needs `actool` (Xcode); until then macOS derives them from the light art.
- Verify on hardware that Finder and the Dock do not wrap it in the grey compatibility plate.

---

## 12. QoL, prioritised

### Must (this release)
1. Dropdown (§8), replacing the "Not X?" link and the full-list picker.
2. Rest bar replacing "––". Muted and no-volume-control are shown as distinct states.
3. Auto-classify obvious non-headphones as *not limited*: built-in speakers (`'ispk'`), HDMI, DisplayPort, AirPlay, virtual and aggregate devices, and Apple Bluetooth speakers by product ID (Beats Pill). Only the jack, USB and Bluetooth can reach *unknown*.
4. Bluetooth product-ID matching for AirPods and Beats, with a name fallback. This drives auto-match and the tile suggestion.
5. *Probably denied* detection from public API (`kAudioDevicePropertyDeviceIsRunningSomewhere` + exact-zero samples for 3 s, twice, with a tap restart between), with the single permission button. The private TCC SPI is removed. One tap restart is attempted when the popover opens while capture is unconfirmed.
6. Open at Login (SMAppService, default off), About, and Quit ⌘Q in the Options menu.
7. Show Level in Menu Bar toggle, and the custom menu bar glyph with its variants.
8. Mac jack voltage derived from the Mac model.
9. Keyboard:
   - Return / Esc in the form;
   - ⌘Q;
   - arrow keys on the focused slider and stepper (native);
   - type-select in menus (native);
   - full Tab order: pop-up → options → switch → slider → stepper → permission button.
10. Accessibility per §5, plus Reduce Motion per §2.6. Verify light, dark and Increase Contrast in snapshots.

### Should (this release if time allows, in this order)
11. Recents: up to 3 in the dropdown, new key `recentProfiles` ([String]).
12. "Duplicate …" for wired presets.
13. Scroll over the platter or the Limit row changes the limit by ±1 dB per wheel notch, and by 1 dB per 8 pt of accumulated trackpad delta. Use a hover-scoped local `.scrollWheel` monitor, installed on appear and removed on disappear.
14. Haptic `.alignment` feedback on the limit at every 5 dB, and on the calibration stepper at 0.
15. ←/→ adjusts the limit while the popover is key and no text field has focus.

### Later (out of scope now; product decisions need the owner)
16. Apply Generic Headphones to unknown headphone-like outputs until a choice is made (product decision).
17. Timed pause (15 min / 1 h / until output changes).
18. Quick-value menu on the limit value (75–100 in 5 dB steps).
19. Option-click diagnostics block.
20. Menu bar "live meter" glyph mode.
21. Global hotkey; App Intents; weekly exposure; export and import of custom profiles; a searchable catalogue if the submenus grow too long.

These are rejected:
- an interactive volume slider, because it is a product change that would let the app raise volume;
- notifications on reductions, because they are noise;
- any onboarding screen.

---

## 13. Text inventory (closed)

Nothing outside this list may be rendered. A string not on this list is a bug.

### 13.1 Visible in the popover

| String | Where | Why essential |
|---|---|---|
| `<device name>` (Core Audio) | header line 1 | identifies which output is being limited |
| `No Output` | header line 1 | there is no device name to show |
| `<profile name>` | pop-up label | the profile determines the estimate; it is the dropdown's value |
| `Not Headphones` | pop-up label, right tile, menu item | the one name for "this output is not limited" |
| hero digits, `dB` | hero | the reading |
| `≤` | hero | marks a bound, not a measurement |
| `Limit` | limit row | without it the slider is ambiguous next to the volume gauge |
| `NN dB` | limit row | the value being set |
| `+N dB` / `0 dB` / `−N dB` | calibration row | the calibration value |
| `Headphones` | left tile (no suggestion) | the choice needed to start limiting |
| `<suggested profile name>` | left tile | a one-click correct choice |
| `Allow Audio Recording…` | permission button | the only action that fixes a denial |
| `Name` (prompt), `Connection`, `Sensitivity`, `Impedance`, `Voltage` | form | field labels |
| `Mac Headphone Jack`, `DAC or Amp`, `Wireless` | form picker | connection choices |
| `dB/mW`, `dB/V`, `Ω`, `V` | form units | units of the entered numbers |
| `≈ NNN dB` | form result | the outcome of the specs |
| `70–130 dB`, `8–1000 Ω`, `0.1–10 V` | form issue slot | the valid range for the red-labelled field |
| `Delete`, `Delete?`, `Cancel`, `Save` | form buttons | actions; `Delete?` is the armed state |

### 13.2 Menus

| String | Why |
|---|---|
| Profile names, brand names (data) | the choices |
| `AirPods`, `Beats`, `Over-Ear & On-Ear`, `In-Ear`, `Generic Headphones` | catalogue groups |
| `My Headphones` | section header separating custom profiles |
| `New Headphones…`, `Edit "<name>"…`, `Duplicate "<name>"…`, `Calibrate…` | actions |
| `Show Level in Menu Bar`, `Open at Login`, `About Headphone Limiter`, `Quit Headphone Limiter` | app settings and lifecycle |

### 13.3 Menu bar

`NN dB` only.

### 13.4 Non-visible strings (tooltips, VoiceOver, system)

| String | Where |
|---|---|
| `Limit Loudness` | switch tooltip and accessibility label |
| `Options` | options button tooltip and accessibility label |
| `Over Limit`, `Audio Recording Not Allowed`, `No Volume Control`, the tap error's `localizedDescription` | status glyph tooltip and accessibility label |
| `Calibration` | calibration glyph and stepper tooltip and accessibility label |
| `Headphone Level`, `Volume`, the accessibility values in §5 | VoiceOver |
| `Headphone Limiter` | menu bar item accessibility label |
| `NSAudioCaptureUsageDescription`: keep the current single sentence | system permission prompt (required by TCC) |

### 13.5 Explicitly removed

These strings must not reappear:
- "Headphone audio level"
- "Limit 85 dB" caption
- "Worst case for a full-scale signal"
- "Volume is capped for a worst-case signal…"
- status pills (OK / Loud / Over limit / Silent / Capped)
- the gain readout (`−31.8 dB`)
- "Lowered … / Held at …" lines
- "Maximum level"
- "Not X?"
- "What is connected?"
- form titles
- "at full volume"
- "Enter the …" messages
- "Wired (Mac headphone jack)", "Wired (other DAC/amp)", "Bluetooth / wireless"
- "Max output" / "V RMS"
- "Not limiting this output"
- the footer Quit
- "––"
- keyboard-shortcut hints inside rows
- any footer, caption, hint or explanatory sentence

---

## 14. Model contract the UI needs

- **One derived snapshot.** `Limiter` computes a `DisplaySnapshot` (Equatable) once per tick, quantised to the display grain: 1 dB for the number, one segment for the meter, 0.5 % for the gauge. It is published only on change. Its fields:
  - `mode`: `noDevice`, `unknown(suggestion)`, `notLimited`, or `limiting`;
  - `enabled`;
  - `reading`: `.silent`, `.muted`, `.level(Int, zone)`, or `.bound(Int, cause: waiting / probablyDenied / tapError(String))`;
  - `volume: Double?`, `ceiling: Double?`, `ceilingEngaged`;
  - `reductionCount`, `ceilingPushCount` (replacing the `lastReduction` strings);
  - `noVolumeControl`.
- **Fixtures.** Views take value types only. `PopoverView(snapshot:actions:)` lets the snapshot tool render all 16 states from fixtures, in light, dark and Increase Contrast at 2×, over a `.windowBackground` stand-in, without `Limiter` or `LoudnessTap`.
- **Capture confirmation.** Capture is confirmed once per session (on the first non-zero sample) and is not reset by device changes. The worst-case states therefore appear only before the first confirmation, or after a tap error. Consent belongs to the code's designated requirement, so that requirement is stored (`captureConfirmedRequirement`). TCC keeps consent against it: a stable signing identity keeps it across builds, and an ad hoc build's requirement is its own cdhash. A later session of code with the same requirement still restarts a silent tap once, but does not raise *probably denied* or the worst-case ceiling: the silence is an app holding the output open (a call or a Web Audio page), not a denial. Revocation is not detected, as within a session.
- **Worst-case ceiling.** The ceiling assumes a full-scale signal only after a tap error, or while capture is *probably denied* (§5 rules). Otherwise, the bound reading (`.bound(.waiting)`) is shown with the loud-music ceiling.
- **Persisted keys.** `enabled`, `limit.<id>`, `offset.<id>`, `assignments` and `customProfiles` are unchanged. The new keys are additive: `showMenuBarLevel`, `recentProfiles` and `captureConfirmedRequirement`.
- **Headphone jack.** The built-in jack is never auto-matched: anything from a full-size headphone to a sensitive IEM can be plugged in, 10–25 dB apart at the same volume. Without a stored choice it is an unknown output (state 12) with no suggestion.
