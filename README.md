# KiniPrint

Offline Bluetooth printing on portable thermal mini printers, with full manual
control over the image pipeline.

[Русская версия](README.ru.md) · [Releases](https://github.com/Kaktus56/KiniPrint-Flutter/releases) · [MIT](LICENSE)

![KiniPrint](docs/screenshots/main-light.png)

## What it does

Most printer apps decide everything for you. KiniPrint shows the result before
you print and lets you control every step.

- **Live preview** — every change is applied immediately, no separate "preview" button.
- **Images** — PNG, JPEG, GIF (first frame), WebP, BMP; TIFF/TGA via a fallback decoder.
- **Text mode** — multi-line text, alignment, font size, same filters as images.
- **Filters** — brightness, contrast, blur, Sobel edges, sharpen, invert,
  threshold, Floyd–Steinberg dithering.
- **Transforms** — rotation ±180°, scale 0.1–3×, X/Y offset, horizontal/vertical
  flip, four-side crop, N×M pattern with adjustable spacing.
- **Pixel brush** — black, white and eraser, adjustable size, lock switch.
  Mouse: LMB paint, `E` toggles the eraser. Touch supported.
- **Printing** — real transfer progress with cancel, paper feed, battery,
  temperature and firmware version readout.
- **Appearance** — light/dark/system theme, separate accent and background
  colors, optional exact-hex accent, custom preview background.
- **Languages** — Russian and English.

## Supported printers

| Printer | Status |
|---|---|
| MXW01 (advertised name `MXW01`, BLE service `ae30`) | **Tested**, works |
| Other models of the same family (X1/X2, MX0x, MX1x, …) | Untested — should work, reports welcome |

The app identifies printers by their **advertised BLE service**, not by name,
because the same hardware ships under dozens of brand names. If your printer
uses the `ae30` service with characteristics `ae01`/`ae02`/`ae03`, it will
probably work. Please open an issue with your model and advertised name either way.

## Privacy

KiniPrint has **no `INTERNET` permission**. Your images never leave the device —
data goes straight to the printer over Bluetooth. There is no account, no
analytics, no crash reporting, no update check.

On Android 12+ the app only asks for *Nearby devices*. Location permission is
requested on Android 11 and below, where the OS requires it for BLE scanning;
it is declared with `maxSdkVersion="30"` and `neverForLocation` on `BLUETOOTH_SCAN`.

The link in *About* opens your browser through the OS — the app itself opens no
sockets.

## Download

Prebuilt Windows and Android builds are on the
[Releases](https://github.com/Kaktus56/KiniPrint-Flutter/releases) page.

## Build from source

Requires Flutter 3.x (Dart SDK ^3.13).

```bash
flutter pub get
flutter gen-l10n
flutter run -d windows     # or: flutter run -d <android-device>
```

Release builds:

```bash
flutter build windows
flutter build apk --release
```

**Windows:** `NuGet.exe` must be on `PATH` — the Bluetooth plugin needs it during
the build.

**Android:** `minSdk` follows the Flutter SDK default (`flutter.minSdkVersion`).
No camera or storage permissions are required.

## Project layout

```
lib/
  main.dart                 entry point, two layouts (desktop / phone)
  app_state.dart            filters, transforms, preview pipeline, brush
  app_settings.dart         theme, language, colors, protocol id
  app_defaults.dart         all defaults and slider ranges — no magic numbers
  image_processor.dart      the whole pipeline, runs in an isolate
  text_processor.dart       text rendering to a raster
  brush_processor.dart      mask, strokes, screen→image coordinate math
  printer/
    printer_protocol.dart   protocol interface
    protocol_registry.dart  id → implementation map
    protocols/mxw01.dart    MXW01 frames, CRC, notification parsing
    printer_manager.dart    BLE transport, scan, connect, progress
  theme/                    semantic color tokens, theme builder
  screens/                  settings
  widgets/                  preview, filters, status bar, dialogs
  l10n/                     app_ru.arb (template), app_en.arb
```

Adding a printer model means implementing `PrinterProtocol` and adding one entry
to `protocol_registry.dart`. Protocol bytes live in the protocol; timings and
flow control live in the manager.

## Protocol notes

Verified on real hardware against the
[jeremy46231/MXW01-catprinter](https://github.com/jeremy46231/MXW01-catprinter)
reference implementation. Details worth knowing if you port this:

- Frames: `22 21 | cmd | 00 | lenLE(2) | payload | crc8 | FF`.
  CRC-8/Dallas-Maxim (poly `0x07`, init `0x00`). For `A9`/`AD` the firmware also
  accepts zero bytes in place of CRC and footer.
- Raster: 48 bytes per row (384 px), **LSB first**, black = 1.
- `A1` status on the tested firmware is a **10-byte payload**:
  `[0]` state (`0x00` standby, `0x02` printing), `[3]` battery %, `[4]` temperature °C.
  This differs from the reference `PROTOCOL.md`, which describes a longer payload
  from a different firmware. Error flags at `[12]`/`[13]` do not exist here.
- `B1` returns the firmware version as ASCII (`1.9.3.1.2` on the tested unit).
- `A2` (print intensity) is accepted but has **no effect on density** on the tested
  firmware — confirmed with the reference client at both `0x28` and `0xFF`.
  The heat slider is therefore hidden behind a protocol capability flag.

## Known limitations

- A physical print job **cannot be cancelled** after the flush command (`AD`).
  The cancel button works during raster transfer only.
- Vertical offset moves the image out of the canvas instead of revealing hidden
  parts, because the canvas height equals the image height. Horizontal offset
  behaves correctly.
- Paper feed is implemented as printing blank rows; the firmware's native motor
  command is unknown, so *retract* is not available.
- On Windows, the Bluetooth plugin can freeze its adapter state after the radio
  is power-cycled. Restarting the app is the workaround.
- macOS, iOS and Linux are not supported yet, although the code is cross-platform.

## Roadmap

- More dithering: Atkinson, Bayer 4×4/8×8, halftone
- Median edge filter
- Camera capture and a built-in sample image
- Resizable preview panel
- A9 acknowledgement instead of a fixed delay
- A second protocol and a model-alias catalog

## Credits

- [jeremy46231/MXW01-catprinter](https://github.com/jeremy46231/MXW01-catprinter) — protocol reference
- [AlexGyver/Bitmaper](https://github.com/AlexGyver/Bitmaper) — filter pipeline inspiration
- [Dejniel/TiMini-Print](https://github.com/Dejniel/TiMini-Print) — printer-family catalog insight

## License

MIT — see [LICENSE](LICENSE).
