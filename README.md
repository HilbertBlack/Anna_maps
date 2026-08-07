# Anna Maps

An offline campus navigation application developed using **Flutter**. The application uses **MBTiles** for offline maps and **GPS** for real-time location tracking.

---

# Prerequisites

Before running the project, install the following software:

- Flutter SDK (3.44 or later)
- Dart SDK (included with Flutter)
- Visual Studio Code
- Flutter Extension for VS Code
- Android Studio (SDK only is sufficient)
- Android SDK
- Android SDK Platform Tools
- Android SDK Command-line Tools
- Git

---

# Flutter Installation

NOTE : PLEASE PUT EVERYTHING THE APP AND FILES IN A PATH THAT
HAS NO SPACE IN IN IT 'LIKE C:\manikandan J L\project', WHERE
IN THIS PATH THERE IS SPACE IN THE PATH. MAKE SURE THERE IS 
NO SPACE IN THE DESINATION FOLDERS.

## Step 1: Download Flutter

Download the latest Flutter SDK from the official website.

https://docs.flutter.dev/get-started/install/windows

Extract Flutter to a directory without spaces.

Example:

```
C:\Development\flutter
```

---

## Step 2: Add Flutter to PATH

Add the following directory to the Windows PATH environment variable.

```
C:\Development\flutter\bin
```

Restart VS Code or PowerShell.

---

## Step 3: Verify Installation

Open a terminal and run

```bash
flutter doctor
```

Resolve any issues reported by Flutter Doctor.

---

# Android SDK Setup

Open Android Studio.

Go to

```
File
    Settings
        Android SDK
            SDK Tools
```

Install the following:

- Android SDK Platform
- Android SDK Platform Tools
- Android SDK Command-line Tools (Latest)
- Android SDK Build Tools

Accept all Android licenses.

```bash
flutter doctor --android-licenses
```

---

# Verify Flutter

Run

```bash
flutter doctor
```

Expected output:

```
✓ Flutter
✓ Android Toolchain
✓ Chrome
✓ Connected Device
```

---

# Clone the Repository

Clone the repository from GitHub.

```bash
git clone https://github.com/<username>/anna_maps.git
```

Go to the project directory.

```bash
cd anna_maps
```

---

# Open the Project

Open the project using Visual Studio Code.

```bash
code .
```

or

```
File
    Open Folder
```

Select the project folder.

---

# Install Dependencies

Run

```bash
flutter pub get
```

This downloads all required packages.

---

# Connect Android Device

Enable Developer Options on the phone.

Enable

- USB Debugging

Connect the phone using a USB cable.

Verify the device.

```bash
flutter devices
```

Example:

```
Found 1 connected device

22101316I (mobile)
```

---

# Run the Application

Run the application.

```bash
flutter run
```

or

```bash
flutter run -d <device_id>
```

Example

```bash
flutter run -d 22101316I
```

---

# Hot Reload

After making changes to the Dart code,

Save the file.

Press

```
r
```

inside the running Flutter terminal

or

Click **Hot Reload** in VS Code.

---

# Hot Restart

Press

```
R
```

to restart the Dart application without rebuilding the APK.

---

# Clean the Project

If you encounter build issues,

```bash
flutter clean
flutter pub get
```

---

# Build Release APK

Generate a release APK.

```bash
flutter build apk --release
```

APK location

```
build/app/outputs/flutter-apk/app-release.apk
```

---

# Build Smaller APKs

```bash
flutter build apk --release --split-per-abi
```

Generated APKs

```
app-arm64-v8a-release.apk
app-armeabi-v7a-release.apk
app-x86_64-release.apk
```

---

# Project Structure

```
anna_maps/

├── android/
├── assets/
│   └── anna_map_0.mbtiles
├── lib/
├── pubspec.yaml
├── README.md
└── ...
```

---

# Required Asset

Ensure the offline map is listed in `pubspec.yaml`.

```yaml
flutter:
  assets:
    - assets/anna_map_0_animate.mbtiles
    - assets/anna_map_1_highways.geojson
    - assets/anna_map_0_buildings.geojson
```

---

# Common Flutter Commands

```bash
flutter doctor
flutter devices
flutter clean
flutter pub get
flutter run
flutter build apk --release
flutter build apk --release --split-per-abi
```

---

# Troubleshooting

### Device Not Detected

```bash
flutter devices
```

Check that

- USB Debugging is enabled.
- The USB cable supports data transfer.
- The device is authorized.

---

### Asset Not Found

Verify

```
assets/anna_map_0.mbtiles
```

exists and is correctly listed in `pubspec.yaml`.

Then run

```bash
flutter clean
flutter pub get
```

---



# Technologies Used

- Flutter
- Dart
- flutter_map
- flutter_map_mbtiles
- Geolocator
- MBTiles
- SQLite

---
