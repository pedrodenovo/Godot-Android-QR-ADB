# Android QR ADB Connect (Godot 4)

A lightweight Godot 4 editor plugin that adds an **ADB QR** button to the top toolbar, allowing you to pair and connect Android 11+ devices over Wi-Fi using a QR code — no cables, no typing IP addresses or pairing codes.

Built in **100% pure GDScript** with a built-in QR code encoder and zero external dependencies.

<!-- Substitua pelo print da janela 4:3 do plugin -->
<!-- ![Preview](screenshots/preview.png) -->

## Features

- **One-click toolbar button** right next to Remote Deploy.
- **Built-in QR Code generator** (pure GDScript, no Python or external libraries).
- **Automatic mDNS discovery** via `adb mdns services` in a background thread (never freezes the editor).
- **Auto-pair & auto-connect**: scans, pairs, connects, prints the connected address to the Output panel, and closes automatically.
- **Zero configuration**: reads your ADB path directly from Godot's Editor Settings (falls back to system `PATH`).

## Requirements

- **Godot 4.x**
- **Android 11+** device with **Wireless debugging** enabled
- **ADB** (Android SDK Platform-Tools) configured in `Editor Settings > Export > Android > Adb` (or available in your system `PATH`)
- PC and Android device connected to the **same Wi-Fi network**

## Installation

### Via Godot Asset Library
1. Open the **AssetLib** tab in Godot.
2. Search for **Android QR ADB Connect**.
3. Download and install the plugin.
4. Go to **Project > Project Settings > Plugins** and enable **Android QR ADB Connect**.

### Manual
1. Download or clone this repository.
2. Copy the `addons/android_qr_adb` folder into your project's `res://addons/` directory.
3. Enable **Android QR ADB Connect** in **Project > Project Settings > Plugins**.

## Usage

1. Click the **ADB QR** button in the top-right toolbar of the Godot Editor.
2. On your Android device, go to **Developer Options > Wireless debugging > Pair device with QR code**.
3. Scan the QR code shown in Godot.
4. Wait a few seconds — the dialog will close automatically once connected, and your device will appear under **Remote Deploy**.

## License

MIT License — see [LICENSE](LICENSE) for details.
