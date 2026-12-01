# Headphone Limiter: final design spec (macOS 26, Liquid Glass)

This spec is binding.

## 1. Principles

1. **Glass is the control layer.** The MenuBarExtra window is already a Liquid Glass panel. Nothing inside it gets `.glassEffect` as a card. Only buttons, tiles and menus are glass. Native `Toggle(.switch)`, `Slider` and `Stepper` bring their own glass knobs.
2. **One platter.** Only the level (number + meter) sits on a platter. Everything else sits directly on the panel.
3. **State is colour + shape + glyph.** Every colour cue has a non-colour twin (position, glyph or opacity), to satisfy Differentiate Without Colour.
4. **Closed text inventory (§13).** No string outside it may be rendered.
5. **Stable geometry.** OK, loud, over, silent and muted share one layout. The window resizes only on a mode change: form, unknown output, not limited, no output, or calibration row.

---

## 2. Tokens

Put all tokens in one `enum Design` (static lets), shared by the app and the snapshot tool.

### 2.1 Layout (pt)

| Token | Value |
|---|---|
| `popoverWidth` | 300, fixed (`.frame(width: 300)`) |
| `outerPadding` | 14 on all sides (content width 272) |
| `sectionSpacing` | 12: header → platter, platter → gauge, gauge → limit row, limit row → calibration row |
| `platterPadding` | 12 (platter content width 248) |
| `headerHeight` | 36 |
| `statusCircle` | 30 diameter, glyph 14 pt semibold |
| `headerSpacing` | 10 (HStack), name stack inner spacing 1; value-to-chevron spacing 3 (pop-up) |
| `heroRowHeight` | 52 (the digits' line box), fixed in every state |
| `heroTopTrim` | ascender − cap height of the hero font, rounded down (11): the hero row overlaps the platter padding by this much, so the caps sit about 12 below the platter's top edge, as the meter sits above its bottom edge |
| `heroToMeter` | 10 |
| `meterLaneHeight` | 14; segment height 8, centred |
| `meterSegments` | 35 (40–110 dB, 2 dB each); gap 2; pitch (248 + 2) / 35; every segment edge is rounded to a whole device pixel, so widths alternate by one pixel and every gap is exactly 2 |
| `limitMarker` | 2 × 14 capsule (overhangs the segments 3 pt above and below), x rounded to a whole device pixel |
| `controlGrid` | the gauge and limit rows are rows of one `Grid`, horizontal spacing 10, vertical spacing 12 (§4.3); the calibration row follows 12 below it |
| `gaugeTrack` | height 4; `ceilingMarker` 2 × 12 capsule; the row's `speaker.fill` label 13 pt, framed to the marker's 12 pt so the row is exactly 12 |
| `limitRow` | height 22; value column fixed width 52, trailing |
| `calibrationRow` | min height 22 (the regular stepper makes it 24); value-to-stepper spacing 4 |
| `tile` | 2 tiles, each (272 − 10) / 2 = 131 wide (`.buttonSizing(.flexible)`, or the menu tile keeps its label's width), gap 10; symbol 20 pt in a 24 pt frame; VStack spacing 6; content top-aligned with insets of 10 above and below, inside the glass style's own 4 pt, so a one-line pair is 72 high and a two-line title makes both tiles 86; catalogue chevron 8 from the tile's top and trailing edges |
| `formRow` | height 32; divider inset 12 on both sides; numeric field width 64; label, field and unit spacing 8; unit column 58, its static units indented 3 to the pop-up's text; borderless pop-ups' chevrons end at the content edge (the Connection pop-up overhangs its 6 pt trailing inset) |
| `focusRing` | 3, outside the field well, `keyboardFocusIndicatorColor` |
| `hoverHighlightPadding` | 4 horizontal, 1 vertical |

Resulting heights (all whole points):
- main state 223 pt (199 without the gauge, state 7);
- with the calibration row 259;
- not limited / no output 64.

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
| Status glyph | `.system(size: 17)`, palette rendering |
| Limit label | `.body` (13) |
| Limit value | `.body`, `.secondary` |
| Calibration value | `.body`, `.secondary` |
| Tile label | `.subheadline.weight(.medium)`, up to 2 lines, centred |
| Form labels and fields | `.body`; fields trailing-aligned |
| Form result | `.title3.weight(.semibold)` (15) |
| Form issue | `.subheadline`, `.secondary` |

### 2.4 Colour

These are system semantic colours only. There are no hex values in the app UI; hex appears only in the icon.

| Token | Value | Used on |
|---|---|---|
| `zoneOK` | `Color.green` | meter segments below limit − 5 |
| `zoneLoud` | `Color.yellow` | segments from limit − 5 to the limit |
| `zoneOver` | `Color.red` | segments above the limit |
| `attention` | `Color.orange` | attention glyph, ceiling marker when engaged, form issue icon |
| accent | `Color.accentColor` | status circle (active), slider fill, switch, Save |
| `unlit` | `.fill.tertiary` | unlit segments |
| `gaugeTrack` | plain `NSColor.systemFill` (10 % white or black): the Limit slider's track tone | gauge track from 0 to the ceiling |
| `faintFill` | plain 6.5 % white (dark) or 4.5 % black (light), matched to the vibrant `.fill.tertiary` on the panel | gauge range from the ceiling to 1 (one step lighter, as far from the panel as unlit segments from the platter); form field wells; status circle when inactive |
| `platter` | plain 6 % white (dark) or 4 % black (light), matched to the vibrant `.fill.quaternary` on the panel | level platter, form group |

A fill that can appear as the panel opens or grows is a plain tint, never a vibrant `.fill` style: a vibrant fill blends with the panel's backdrop, which lags for a frame, and then draws black. Canvas drawing (the meter) is not vibrant.
| hover highlight | `.fill.quaternary` (drawn only on hover, so never on the opening frame) | profile pop-up |
| `gaugeFill` | `.secondary` | volume fill; lit segments with limiting off |
| `restBar` | `.tertiary` | silent rest bar |

Rules:
- Zone colours are applied to fills and glyphs only, never to text. The hero number stays `.primary`, or `.secondary` when disabled.
- Segment colour is positional: each lit segment takes the zone of the highest level it shows, its upper edge, except the top lit segment, which takes the reading's own zone (`.level(Int, Zone)`, from the unrounded level). The top segment therefore always matches the reading's zone: 81 at limit 85 reaches yellow, 86 reaches red.
- Zone colours show only while limiting is on. Limiting off (state 8) lights its segments in `.secondary`: 40 % zone colours were too faint to show the position in light mode.
- Over the limit is reachable only without a volume control (state 7) or with limiting off (state 8): the ceiling holds a full-scale signal at the limit.
- Increase Contrast and Reduce Transparency come from the hierarchical styles and system glass. There are no custom branches.

### 2.5 Glass map

| Surface | Treatment |
|---|---|
| Root / popover | none (no `.glassEffect`, no `.background`) |
| Platter, meter, gauge, text | plain shapes |
| Status circle | solid fill (it is an indicator, not a control) |
| Options button | `Menu` + `.buttonStyle(.glass)`, `.buttonBorderShape(.circle)`, `.controlSize(.small)`, `.menuIndicator(.hidden)`, in `GlassEffectContainer(spacing: 4)` |
| Profile pop-up | `.menuStyle(.button)`, `.buttonStyle(.plain)` (the borderless style moves the chevron in front of the name), hover highlight capsule while enabled |
| Choice tiles | suggestion tile `.glassProminent`; others `.glass`; `GlassEffectContainer(spacing: 4)`; leave with `.glassEffectTransition(.materialize)` (`.identity` under Reduce Motion, through the `glassTransition()` Motion helper) |
| Form Cancel / Save | `.glass` / `.glassProminent`, in `GlassEffectContainer(spacing: 4)` |
| Form Delete | `Button(role: .destructive)`, `.buttonStyle(.glass)`, `.foregroundStyle(.red)`, in the same `GlassEffectContainer` as Cancel and Save |
| Switch, slider, stepper | native |

### 2.6 Motion

Every animation goes through one helper, which reads `@Environment(\.accessibilityReduceMotion)`.

| What | Animation | Reduce Motion |
|---|---|---|
| Hero number | none: it changes up to 10 times a second, so it updates in place | none |
| Form result | `.contentTransition(.numericText(value:))`, `.snappy(duration: 0.25)`, keyed on the **rounded Int** | `.opacity`, 0.2 s |
| Number ↔ rest bar ↔ muted glyph | `.transition(.blurReplace)`, `.smooth(duration: 0.25)` | `.opacity` |
| Meter lit count | not animated (meters are instant) | same |
| Limit marker / ceiling marker position; ceiling marker appearing (opacity) | `.smooth(duration: 0.2)` | same |
| Gauge fill | `.smooth(duration: 0.2)` | `.easeOut(duration: 0.15)` |
| Ceiling push-back | marker scale 1 → 1.35 → 1, `.spring(duration: 0.35, bounce: 0.3)`, keyed on `ceilingPushCount` | 0.2 s opacity blink |
| Status glyph | one image that stays in its slot; appear/disappear by opacity, `.smooth(duration: 0.25)` | `.easeInOut(duration: 0.2)` |
| Status circle | fill `.smooth(duration: 0.25)`; glyph `.contentTransition(.symbolEffect(.replace))` | fill fade only |
| Mode change (main ↔ form ↔ tiles ↔ header-only) | `.transition(.blurReplace)`, `.smooth(duration: 0.3)` | `.opacity` |
| Calibration row / volume gauge row (state 7) | `.transition(.opacity.combined(with: .move(edge: .top)))`, `.smooth(duration: 0.25)` | `.opacity` |
| Form rows and the result row appearing (the buttons move with them) | same as the calibration row | `.opacity` |

---

## 3. Component inventory

| Component | Responsibility | Input (value types only) |
|---|---|---|
| `PopoverView` | Switches layout by `PopoverMode`; owns transitions | `DisplaySnapshot`, `PopoverUIState` |
| `HeaderBar` | Status circle, name stack, options, switch | mode, device name, profile, enabled |
| `StatusCircle` | Profile symbol on accent or neutral fill | symbol, active |
| `ProfileMenu` | The dropdown (§8) | catalogue, current, recents, flags |
| `OptionsMenu` | `ellipsis` menu (§9) | launch-at-login state |
| `LevelPlatter` | `HeroRow` + `LevelMeter`; one accessibility element | reading, limit, enabled, needsAttention |
| `HeroRow` | prefix / number / rest bar / muted glyph, unit, trailing `StatusGlyph` | reading, enabled, needsAttention |
| `StatusGlyph` | attention triangle (no volume control) | shown (`DisplaySnapshot.needsAttention`) |
| `LevelMeter` | One `Canvas`: 35 segments + limit marker | level, the reading's zone (nil: monochrome), limit, showsLimit |
| `VolumeGauge` | Read-only track, fill, above-ceiling range, ceiling marker | volume, ceiling, engaged, pushCount |
| `LimitRow` | "Limit", `Slider(70...100)` whole-dB, value | limit, enabled |
| `CalibrationRow` | `tuningfork`, value, `Stepper(-15...15)` | offset, enabled |
| `ChoiceTiles` | Unknown-output tiles | suggestion, catalogue |
| `ProfileForm` | Create / edit custom profile | `ProfileDraft` (`ObservableObject`) |
| `MenuBarLabel` | Template glyph (§10) | `MenuBarState` |
| `MenuBarGlyph` | Draws the glyph variant as a template `NSImage` in code | `MenuBarState` |

Local UI state lives in `final class PopoverUIState: ObservableObject` (`@StateObject`, no `@State`):
- `page` (`.main` / `.form(ProfileDraft)`);
- `isCalibrating`.

Closing the popover clears `isCalibrating` but keeps an open form with what was typed, because looking up a spec in another app closes the popover. The form closes when the output changes (`DisplaySnapshot.deviceUID`), because saving a new profile assigns it to the current output. Delete's arming lives in the draft (`ProfileDraft.isDeleteArmed`), which owns the form's state.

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
│ 🔈     ━━━━━━━━━━━━━━┃············         │ gauge 12
│ Limit  ━━━━━━━━━━━◯────────────  85 dB   │ limit row 22
│ 𝄞                           +2 dB [−|+]  │ calibration row (conditional)
└──────────────────────────────────────────┘
```

### 4.1 Header

`HStack(spacing: 10)`:

- `StatusCircle`. The glyph is the profile's `symbol`:
  - `headphones`, `airpods`, `airpods.gen3`, `airpods.gen4`, `airpodspro`, `airpods.pro`, `airpodsmax`, `earpods`, `earbuds`, `beats.headphones`, `beats.earphones`, `beats.fitpro`, `beats.solobuds`, `beats.studiobuds`, `beats.studiobuds.plus`, `beats.powerbeats.pro`, `beats.powerbeats.pro.2` (all verified to exist; `airpods.gen4.anc` does **not** exist, so use `airpods.gen4` for both AirPods 4 models);
  - the circle is accent with a white glyph when limiting is on and a profile applies, otherwise `faintFill` with a `.secondary` glyph.
- Name stack `VStack(alignment: .leading, spacing: 1)`, which fills the row (`maxWidth: .infinity`) instead of a spacer, so a long device name gets every point up to the Options button:
  - device name;
  - `ProfileMenu` label: `Text(profileName)` + `Image(systemName: "chevron.up.chevron.down")` at 8 pt semibold in the label's `.secondary`, as system borderless pop-ups draw it, with `.menuIndicator(.hidden)` and `.fixedSize()`;
  - on hover, a `.fill.quaternary` capsule behind the label, only while it is enabled;
  - the label is disabled while the form is open, and hidden in the unknown-output and no-output states.
- `OptionsMenu` (`ellipsis`).
- The switch, trailing-most: `Toggle(isOn:)`, `.toggleStyle(.switch)`, `.controlSize(.small)`, `.labelsHidden()`. It is disabled (not hidden) when no ceiling applies (not limited, no output), and then shows off whatever `enabled` holds, because nothing is limited; the stored setting is untouched.

### 4.2 Level platter

**Hero row.** `HStack(alignment: .firstTextBaseline, spacing: 3)`, fixed height 52, pulled up by `heroTopTrim` into the platter padding:
- the number, the rest bar or the muted glyph;
- `dB`;
- `Spacer`;
- the `StatusGlyph` slot: 22 × 22, always reserved, centred on the number's cap height through `.alignmentGuide`; the glyph is trailing-aligned in it and offset by the symbols' 1.5 pt trailing bearing (`statusGlyphTrailingBearing`), so its ink ends with the meter.

Levels at or below 40 dB (the meter's floor, `DisplaySnapshot.levelFloor`) read as silent in the model, so the hero never shows a one-digit or negative level.

**Rest bar (silent).** This fixes the "––" bug. No dash character is rendered anywhere.
- `Capsule`, two hero digits wide (laid over a hidden `00`) × 5, `.tertiary`, vertically centred on the digits' cap height.
- `dB` stays visible, in `.tertiary`, where a two-digit reading puts it.

**Muted glyph.** `speaker.slash.fill` 28 pt `.secondary`, leading-aligned in the same two-digit slot and centred on the digits' cap height, like the status glyph.

**Meter.** One `Canvas`. The lit segments run up to and including the one that holds the level: lit count = `floor((level − 40) / 2) + 1` for a level above 40, clamped to 35, otherwise 0. Colours follow §2.4. The limit marker sits at the limit fraction (it may fall mid-segment), in `.primary`, whenever limiting is on. With limiting off, lit segments are monochrome `.secondary`.

### 4.3 Volume gauge (read-only, on the panel)

The gauge and the Limit row are the rows of one `Grid` with three columns: label or glyph · track or slider · value. The volume track and the Limit slider therefore share both ends. The calibration row (§4.5) is an `HStack` below the grid that ends at the same trailing edge.

`speaker.fill` (13 pt `.secondary`, leading in the first column: the row's label, aligned with `Limit` and the calibration glyph) · track · nothing in the value column. There is no knob, no end glyph and no dB readout.
- **Track:** capsule in `gaugeTrack` up to the ceiling and `faintFill` from the ceiling to the end (without a ceiling, all `gaugeTrack`).
- **Fill:** from 0 to the volume, `gaugeFill`, minimum width 4; none at volume 0.
- **Ceiling marker:** at `maxVolumeFraction`, `.secondary`. It turns `attention` and pulses when engaged. It moves live while the Limit slider is dragged; that live link is the explanation. It fades in and out as limiting turns on and off.
- **Hidden** when the device has no volume control.

### 4.4 Limit row

Grid row: `Text("Limit")` · `Slider(value: wholeDB, in: 70...100)` (regular size, no ticks) · `Text("85 dB")` (fixed 52 wide, trailing). Scrolling over any of the three cells changes the limit (§12 item 12).
- The binding rounds to whole dB.
- Writes go to `limits[profile.id]`, persisted under `limit.<id>`.
- Every change is persisted, whatever made it (drag, arrow keys, VoiceOver, scroll). `Settings` writes only that profile's key, and only when the whole-dB value changes.
- Every keyboard path steps 1 dB: ←/→ anywhere (§12 item 14), and ↑/↓ while the slider has focus. The slider's own key step is not a whole dB, so rounding would make ↑ and ↓ uneven; `Slider(step: 1)` would draw 31 tick marks.

### 4.5 Calibration row

Shown only when `profile.needsCalibration` **and** (offset ≠ 0, or `isCalibrating` is true).

`HStack(spacing: 4)`: `Image(systemName: "tuningfork")` 13 pt `.secondary`, leading · `Spacer` · `Text("+2 dB")` (`.body`, `.secondary`) · `Stepper("", value:, in: -15...15, step: 1).labelsHidden()`, ending at the content edge. The value sits directly before its stepper, the macOS order; a grid cell would leave the stepper far from its value.
- The values are `+N dB`, `0 dB` and `−N dB` (U+2212).
- Writes go to `offsets[profile.id]`, persisted under `offset.<id>`.
- The live hero above shows the effect.
- `isCalibrating` is set by the dropdown's "Calibrate…" item and cleared when the popover closes. A non-zero offset therefore keeps the row visible, and calibration is never silently hidden.

---

## 5. States

The UI reads one derived mode, computed in the model and published only when it changes (§14).

| # | State | Trigger | Header (circle / pop-up / switch) | Hero | Meter | Status glyph | Gauge | Limit / calib | Menu bar |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Measuring | capture confirmed, tap running, measured level ≤ limit − 5 | accent / profile / on | `72 dB` primary | lit, green | — | normal | shown | glyph |
| 2 | Near limit | limit − 5 < level ≤ limit + 0.5 | same | `83 dB` | reaches the yellow band | — | normal | shown | same |
| 3 | At ceiling | volume at most 0.35 dB (`ceilingMargin` + `tolerance`) under the ceiling, or a ceiling push in the last 2 s | same | as 1, 2 or 4 | as the reading | — | marker orange, pulses per push | shown | same |
| 4 | Silent | measuring with no signal, or volume 0, or a level at or below 40 dB; not muted | same | rest bar + `dB` tertiary | all unlit | — | normal | shown | same |
| 5 | Muted | device muted | same | `speaker.slash.fill` 28 pt `.secondary` in the number slot; `dB` hidden | all unlit | — | fill opacity 0.3 | shown | same |
| 6 | Not measured yet | capture not confirmed this session, or this opening's tap not running yet (starting or failed) | same | rest bar, as 4 | all unlit | — | normal | shown | same |
| 7 | No volume control | profile applies, device has no settable volume | same | the fixed level, measured | zone colours, may reach red | orange triangle | hidden | shown | glyph + attention badge |
| 8 | Limiting disabled | switch off | `faintFill` / profile / off | number `.secondary` | lit segments monochrome `.secondary`, no limit marker | — | no above-ceiling range, no marker | shown; only the slider and stepper at 0.5 opacity, still adjustable; labels and values unchanged | slashed glyph |
| 9 | Unknown output | headphone-like output (jack, USB, Bluetooth), no match, no stored choice | as 1 or 8 by the switch, with `headphones` / hidden / live (it turns the Generic cap on and off) | replaced by choice tiles (§6); the Generic Headphones ceiling applies meanwhile | — | — | — | — | glyph + attention badge |
| 10 | Not limited | stored "none", or auto-classified HDMI / DisplayPort / AirPlay / virtual / aggregate | `faintFill` + `speaker.wave.2.fill` (the tile's and menu item's `speaker.wave.2`) / `Not Headphones` / off, disabled | header only | — | — | — | — | glyph at 40 % alpha |
| 10a | Built-in speakers | the Mac's own speakers, whatever is stored for the output (a jack that is a data source of the same device stores its choice under the same UID) | as 10, pop-up hidden | header only | — | — | — | — | glyph at 40 % alpha |
| 11 | No output device | device == nil | `faintFill` + `speaker.slash.fill`; name slot `No Output`; pop-up hidden; switch off, disabled | header only | — | — | — | — | glyph at 40 % alpha |
| 12 | Custom profile form | New / Edit / Duplicate | header stays; pop-up disabled | replaced by the form (§7) | — | — | — | — | unchanged |
| 13 | Calibrating | "Calibrate…" chosen, or offset ≠ 0 | unchanged | live | live | live | live | calibration row shown | unchanged |

Rules:
- Audio is measured only while the popover is open and a profile applies, so the system's recording indicator shows only then (§14). Each opening shows the rest bar (6) until its tap runs; after the first non-zero sample of the session, the hero shows the measurement (1, 2, 4).
- No number is shown until something is measured: an estimate from the volume alone read as a measurement. A tap error is only logged; the rest bar stays.
- The ceiling always assumes a full-scale signal. The measurement never moves the volume.
- An unknown output (9) is capped with Generic Headphones, at Generic's own limit and offset, until the user chooses. The menu bar shows the attention badge while Generic applies, whether as this fallback or chosen.
- The status glyph shows only in state 7 while limiting is on: the app cannot lower the volume, so the reading may be over the limit.
- States 1–8 and 13 share one layout. Only the calibration row and the gauge in state 7 add or remove height.
- Mute does not skip the ceiling check. The UI is unaffected.

**Accessibility** for these states:

| Element | Label | Value | Notes |
|---|---|---|---|
| Platter (one element, children ignored) | "Headphone Level" | "72 decibels", followed by ", limit 85" while limiting is on / "Silent" / "Muted"; then the status glyph's label when it shows, e.g. "109 decibels, limit 85, No Volume Control" | trait `.updatesFrequently` |
| Status glyph | not an element of its own: its label ("No Volume Control") is part of the platter's value | — | tooltip: the label |
| Gauge | "Volume" | "62 percent, maximum 70 percent" | |
| Status circle | — | — | `.accessibilityHidden(true)`; the pop-up conveys the profile |

---

## 6. Unknown output: choice tiles

Two tiles in `GlassEffectContainer(spacing: 4)`, HStack spacing 10. Each tile: `VStack(spacing: 6) { Image (20 pt); Text }`, symbol and title centred on one axis. The title wraps to at most two centred lines (no truncation of model names such as "Beats Studio3 Wireless"). A tile that opens the catalogue carries a `chevron.down` (9 pt semibold) in its top-trailing corner, 8 pt from both edges and outside the button style's padding, so it keeps its place however the title wraps, in both left-tile variants. Both tiles keep the same height and their symbols stay level.

| Tile | With a suggestion | Without a suggestion |
|---|---|---|
| Left | `Button { assign(suggestion) }`, `.glassProminent`. Symbol and name of the suggested profile. Click assigns it; the corner chevron is a borderless `Menu` laid over the tile (6 pt extra hit target around it, label colour white like the prominent button's) that opens the full catalogue (§8.1, catalogue part only). A `Menu(primaryAction:)` would draw a split button and flatten the tile's label | `Menu`, `.glass`, `headphones` + `Headphones`, corner `chevron.down`; opens the full catalogue |
| Right | `Button`, `.glass`, `speaker.wave.2` + `Not Headphones` → `assign(nil)` | same |

- **Suggestion source.** A Bluetooth product ID (`modelUID`) match against preset `productIDs` comes first. If there is none, a name-pattern match is used. An auto-match never reaches this state: it is applied directly.
- **On a choice:** the tiles leave with `.glassEffectTransition(.materialize)` (`.identity` under Reduce Motion, leaving the opacity mode transition), and the main layout arrives with `.blurReplace` (0.3 s).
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
- Numeric fields are `TextField("", text:)` with `.textFieldStyle(.plain)` in a `faintFill` well, trailing alignment, width 64. The unit is `.secondary`.
- Name is flexible and trailing-aligned, one line with tail truncation while not editing, labelled by its row label `Name` (no prompt), and is focused on appear.
- One `@FocusState` over the four fields drives the system focus ring around the focused well (`focusRing`).

**Connection** is a borderless `.menu` picker with `Mac Headphone Jack`, `DAC or Amp`, `Wireless`.
- `Wireless` hides the sensitivity, impedance and voltage rows.
- The Mac jack voltage is derived from the Mac model (`hw.model` against the jack table), and falls back to the highest voltage for unknown models. It is never a field.

**Sensitivity unit** is a borderless `.menu` picker (`dB/mW`, `dB/V`) with `.fixedSize()`.
- Impedance is shown when the unit is dB/mW or the connection is Mac Headphone Jack.
- Voltage is shown for DAC or Amp only.

**Result row** (28 pt, present only while it has something to show; it comes and goes with the row transition):
- **Valid:** `speaker.wave.3.fill` `.secondary` leading. Trailing is `≈ 109 dB` (whole dB) in the result style, with `numericText`. Wireless always shows `≈ 110 dB`.
- **A non-empty field is out of range:** `exclamationmark.circle.fill` orange plus the range text, and the offending row's label turns `.red`. The range texts are `70–130 dB`, `8–1000 Ω` and `0.1–10 V`. `Issue` must therefore carry its field. The field being edited is not checked: "9" on the way to "96" is not an error. The issue shows, and VoiceOver announces the range, once focus leaves the field or Return ends editing; Save stays disabled throughout.
- **Empty required fields:** Save is disabled, and the result row is absent, so the buttons sit 12 below the group.
- **While a spec field is being typed in,** a value on its way to a valid one ("9" on the way to "98", an emptied field) keeps the last level the specs gave, so the row and the buttons stay put. The row follows the specs again once focus leaves the field or moves to another one.
- The Mac-jack ">1 kΩ" message is dropped, because it is the same bound as `8–1000 Ω`.

**Buttons:**
- **Cancel** and **Save** sit trailing. Save is the default action (Return) and is disabled until valid; Cancel responds to Esc.
- **Delete** sits leading and appears only when editing, a glass button like Cancel with the destructive role and a red label. It is two-step: the first click arms it, the label becomes `Delete?` for 3 s and VoiceOver announces `Delete?`; a second click deletes. Do not use `confirmationDialog`, because it can dismiss the MenuBarExtra window.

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
  Edit “My DT 770”…                       only when the current profile is custom
  Duplicate “DT 770 Pro 80 Ω”…            only when the current profile is a wired preset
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

At 1× (the drawing handler reads the context's scale), the half-point edges would blur, so every edge sits on a whole pixel: ceiling x 2–16, y 3–4; bars 2 px wide at x 2, 5, 8, 11, 14 (1 px gaps); bars 2–4 tops at y 5, bars 1 and 5 at y 9; square corners. The dot and the slash are unchanged.

**Variants:**

| Variant | States | Drawing |
|---|---|---|
| Active | 1–6, 12, 13 | glyph |
| Attention | 7, 9, and Generic Headphones chosen | glyph + warning badge: a triangle with apex (14.25, 0) and base (10.5–18, 6.5), corners rounded 0.75, an exclamation mark cut out of it (1 pt wide, y 2.25–4.25, dot at 5.5), knocked out with a 1.5 pt clear ring |
| Disabled | 8, and 9 with limiting off | glyph + diagonal slash from (2, 1) to (16, 15), 1.5 pt, with a 1.25 pt clear gap on each side |
| Inactive | 10, 11 | glyph at 40 % alpha |

**Performance.** The label observes a derived `MenuBarState` (the variant), published only when it changes. It never observes the popover's snapshot.

**Accessibility:** label "Headphone Limiter"; the image's `accessibilityDescription` is the same, in case the label modifiers do not reach the status item. The attention, disabled and inactive variants are not spoken: VoiceOver users get the state from the popover, which the item opens. Speaking them would need new VoiceOver strings (§13.4), a product decision.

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
3. Never limit the built-in speakers (any built-in data source other than `'hdpn'`), and offer no profile for them. Auto-classify other obvious non-headphones as *not limited*: HDMI, DisplayPort, AirPlay, virtual and aggregate devices, and Apple Bluetooth speakers by product ID (Beats Pill). Only the jack, USB and Bluetooth can reach *unknown*.
4. Bluetooth product-ID matching for AirPods and Beats, with a name fallback. This drives auto-match and the tile suggestion.
5. Open at Login (SMAppService, default off), About, and Quit ⌘Q in the Options menu.
6. The custom menu bar glyph with its variants.
7. Mac jack voltage derived from the Mac model.
8. Keyboard:
   - Return / Esc in the form;
   - ⌘Q;
   - arrow keys on the focused stepper (native) and slider (1 dB, §4.4);
   - type-select in menus (native);
   - full Tab order: pop-up → options → switch → slider → stepper.
9. Accessibility per §5, plus Reduce Motion per §2.6. Verify light, dark and Increase Contrast in snapshots.

### Should (this release if time allows, in this order)
10. Recents: up to 3 in the dropdown, new key `recentProfiles` ([String]).
11. "Duplicate …" for wired presets.
12. Scroll over the platter or the Limit row changes the limit by ±1 dB per wheel notch, and by 1 dB per 8 pt of trackpad delta accumulated within one gesture; momentum after the fingers lift is ignored. Use a hover-scoped local `.scrollWheel` monitor, installed on appear and removed on disappear.
13. No haptic feedback on the limit or the calibration stepper (owner decision: it distracts).
14. ←/→ adjusts the limit while the popover is key and no text field has focus.

### Later (out of scope now; product decisions need the owner)
15. Timed pause (15 min / 1 h / until output changes).
16. Quick-value menu on the limit value (75–100 in 5 dB steps).
17. Option-click diagnostics block.
18. Global hotkey; App Intents; weekly exposure; export and import of custom profiles; a searchable catalogue if the submenus grow too long.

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
| `Limit` | limit row | without it the slider is ambiguous next to the volume gauge |
| `NN dB` | limit row | the value being set |
| `+N dB` / `0 dB` / `−N dB` | calibration row | the calibration value |
| `Headphones` | left tile (no suggestion) | the choice needed to start limiting |
| `<suggested profile name>` | left tile | a one-click correct choice |
| `Name`, `Connection`, `Sensitivity`, `Impedance`, `Voltage` | form row labels | field labels |
| `<preset name> Custom` | form Name field, prefilled by Duplicate (§8.2) | an editable starting name that differs from the preset |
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
| `New Headphones…`, `Edit “<name>”…`, `Duplicate “<name>”…`, `Calibrate…` | actions |
| `Open at Login`, `About Headphone Limiter`, `Quit Headphone Limiter` | app settings and lifecycle |

### 13.3 Menu bar

None: the item is the glyph alone.

### 13.4 Non-visible strings (tooltips, VoiceOver, system)

| String | Where |
|---|---|
| `Limit Loudness` | switch tooltip and accessibility label |
| `Options` | options button tooltip and accessibility label |
| `No Volume Control` | status glyph tooltip; it also ends the platter's accessibility value |
| `Calibration` | calibration glyph and stepper tooltip and accessibility label |
| `Headphone Level`, `Volume`, the accessibility values in §5 | VoiceOver |
| `Headphone Limiter` | menu bar item accessibility label and the glyph image's `accessibilityDescription` |
| `Headphones` | accessibility label of the suggestion tile's chevron menu |
| `NSAudioCaptureUsageDescription`: "Headphone Limiter measures the loudness of system audio while its popover is open, to show the current level. Audio is never recorded." | system permission prompt (required by TCC) |

A tooltip that repeats its control's accessibility label sets no accessibility hint (`tooltip(_:)`): `.help` alone would also set the hint, and VoiceOver would speak the label twice.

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
- the `≤ 77 dB` bound before anything is measured (an estimate from the volume alone, read as a measurement)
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

- **One derived snapshot.** `Limiter` computes a `DisplaySnapshot` (Equatable) on every change and every 100 ms tick while measuring, quantised to the display grain: 1 dB for the number, one segment for the meter, 0.5 % for the gauge. It is published only on change, and only while the popover is open (its window lives on when closed); opening it publishes the current one. The menu bar state is derived from every snapshot, published or not. Its fields:
  - `deviceUID` (identifies the output; the form closes when it changes) and `deviceName`;
  - `mode`: `noDevice`, `unknown(suggestion)`, `builtInSpeakers`, `notLimited`, or `limiting`;
  - `enabled`;
  - `reading`: `.silent`, `.muted` or `.level(Int, Zone)` (measured); nothing measured yet, or a level at or below `levelFloor` (40 dB), is `.silent`;
  - `volume: Double?`, `ceiling: Double?`, `ceilingEngaged`;
  - `ceilingPushCount` (replacing the `lastReduction` strings);
  - `noVolumeControl`.
- **Attention.** `DisplaySnapshot.needsAttention` (limiting on, a profile, no volume control) drives both the status glyph and the menu bar's attention variant.
- **Fixtures.** Views take value types only. `PopoverView(snapshot:actions:ui:)` lets the snapshot tool render all 13 states from fixtures, in light, dark and Increase Contrast at 2×, over a `.windowBackground` stand-in, without `Limiter` or `LoudnessTap`.
- **Measurement.** The tap runs only while the popover is open and a profile applies: it starts when the popover opens and stops when it closes, so the system's recording indicator shows only then. The System Audio Recording prompt appears on the first opening. The level is A-weighted and averaged over 1 s. No API reports consent: capture is confirmed by the first non-zero sample, once per session, and is not reset by closing the popover or a device change; nothing about it is persisted. Before confirmation, a tap that delivers exact zeros for 3 s is recreated once per opening, because a tap created while the prompt was open stays silent after Allow. A denial is not detected, and a tap error is only logged: the hero keeps the rest bar.
- **Ceiling.** It always assumes a full-scale signal: maximum gain = limit − (full-scale level + calibration offset). The measurement only feeds the display; it never moves the volume.
- **Persisted keys.** `enabled`, `limit.<id>`, `offset.<id>`, `assignments` and `customProfiles` are unchanged. `recentProfiles` is additive. The retired `showMenuBarLevel` and `captureConfirmedRequirement` are no longer read or written; do not reuse them.
- **Headphone jack.** The built-in jack is never auto-matched: anything from a full-size headphone to a sensitive IEM can be plugged in, 10–25 dB apart at the same volume. Without a stored choice it is an unknown output (state 9) with no suggestion, capped with Generic Headphones until the user chooses.
