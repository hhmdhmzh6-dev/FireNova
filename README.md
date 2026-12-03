# 🔥 FireNova: Smart Fire Protection System

**FireNova** is an Arduino-based home fire detection and suppression prototype with a companion Android app. It detects smoke and flame, sounds a local alarm, switches on a water pump with a sprinkler automatically, and shows live status in a mobile app over Bluetooth.

> **Status:** Working prototype, built at the Faculty of Engineering, Innovation University.
> **Target market:** Residential buildings (homes, apartments, compounds).
> **Disclaimer:** This is a student prototype, not a certified fire-safety product. Do not rely on it as your only protection, and keep water away from mains electricity.

---

## 📋 Table of Contents
- [Overview](#-overview)
- [Key Features](#-key-features)
- [Hardware (BOM)](#-hardware-bom)
- [Circuit Wiring](#-circuit-wiring)
- [Firmware](#-firmware)
- [Mobile App](#-mobile-app)
- [Project Structure](#-project-structure)
- [Roadmap](#-roadmap)
- [Team](#-team)

---

## 💡 Overview
Fires in Egypt are rising: CAPMAS reported **51,029 fire incidents in 2025** (+8.7% vs. 2024). Residential buildings account for 36.4% of them, and electrical short circuits for 17.9%. Most homes still rely on basic smoke alarms that only make noise.

FireNova closes that gap with automatic detection, automatic suppression, and a companion app.

---

## ✨ Key Features
- **Detection:** MQ-2 smoke/gas sensor and an IR flame sensor.
- **Automatic suppression:** a relay switches a 12V pump and sprinkler when fire is detected, and a buzzer sounds. It keeps running until the fire has been clear for 10 seconds.
- **Works on its own:** the firmware reacts without a phone connected.
- **Mobile app (Android, Flutter):** live smoke/flame/pump/alarm status over Bluetooth, a smoke trend chart, manual control of the sprinklers and alarm, an in-app fire alert with sound and vibration, an event log, and English/Arabic UI.
- **Package by area:** the app maps the home area to a package (Basic, Standard, Large, Commercial), matching the business model.

---

## 🛠️ Hardware (BOM)

| Component | Model / Specification | Qty | Function |
| :--- | :--- | :---: | :--- |
| Microcontroller | Arduino Uno | 1 | Main control unit |
| Smoke / gas sensor | MQ-2 | 1 | Smoke and combustible gas |
| Flame sensor | IR flame sensor module | 1 | Flame detection |
| Relay | 1-channel relay module | 1 | Switches the pump |
| Pump | 12V water pump + sprinkler nozzle | 1 | Fire suppression |
| Bluetooth | HC-06 module | 1 | Link to the app |
| Alarm | Active buzzer | 1 | Local warning |
| Power | 12V lithium battery | 1 | Pump and system power |
| Wiring | Jumper wires (M-M, M-F, F-F), breadboard | – | Connections |

---

## 🔌 Circuit Wiring
Schematics and photos go in the [`/hardware/wiring`](./hardware/wiring) folder.

| Part | Arduino pin |
| :--- | :--- |
| MQ-2 AO | `A0` (VCC to 5V, GND to GND) |
| Flame sensor DO | `D2` |
| Relay IN | `D7` (relay VCC to 5V) |
| Buzzer | `D8` |
| HC-06 TXD | `D10` (SoftwareSerial RX) |
| HC-06 RXD | `D11` (SoftwareSerial TX, through a voltage divider) |

**Notes**
- The pump runs from the 12V battery **through the relay contacts (COM and NO)**, never from an Arduino pin. Add a flyback diode (for example 1N4007) across the pump terminals.
- Connect the battery negative and the Arduino GND together (common ground).
- HC-06 RXD is a 3.3V input, so put a divider on the Arduino TX line (for example 1 kΩ in series, 2 kΩ to GND).
- The MQ-2 heater needs about 20 seconds to warm up. The firmware ignores smoke readings during that time.

---

## 🧠 Firmware
Sketch: [`hardware/FireNova/FireNova.ino`](./hardware/FireNova/FireNova.ino). Upload it with the Arduino IDE (board: Arduino Uno). It only needs the built-in `SoftwareSerial` library.

Settings at the top of the sketch: `SMOKE_THRESHOLD` (calibrate in clean air first), `RELAY_ACTIVE_LOW`, `FLAME_ACTIVE_LOW`.

**Bluetooth protocol** (9600 baud, text lines ending with a newline)

| Direction | Message | Meaning |
| :--- | :--- | :--- |
| Arduino → app (every 1 s) | `S,smoke,flame,fire,pump,alarm,warmup` | smoke 0 to 1023, the rest 0 or 1 |
| App → Arduino | `P1` / `P0` | pump on / off |
| App → Arduino | `B1` / `B0` | buzzer on / off |

Tip: test the firmware first with any "Bluetooth serial terminal" app before using the FireNova app.

---

## 📱 Mobile App
Flutter app in [`/app`](./app) (source in [`app/lib`](./app/lib)). Bluetooth works on **Android only**, because the HC-06 uses Bluetooth Classic (SPP).

### Setup
1. Install Flutter (3.27 or newer). Create a Flutter project, then copy the files from `app/lib` into its `lib` folder.
2. Add the packages:
   ```bash
   flutter pub add flutter_bluetooth_serial permission_handler shared_preferences crypto
   ```
3. Add these permissions to `android/app/src/main/AndroidManifest.xml`, inside `<manifest>` and above `<application>`:
   ```xml
   <uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>
   <uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30"/>
   <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30"/>
   <uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
   <uses-permission android:name="android.permission.BLUETOOTH_SCAN"/>
   ```
4. Set the app name: `android:label="FireNova"` in the same file.
5. Pair the HC-06 in your phone's Bluetooth settings (default PIN `1234`), then run:
   ```bash
   flutter run
   ```
6. In the app: **Settings → Device connection → Connect**.

**Known issue:** `flutter_bluetooth_serial` is an older package. If the Android build fails with a missing `namespace` error, open the package's `android/build.gradle` in the pub cache and add `namespace 'io.github.edufolly.flutterbluetoothserial'` inside the `android { }` block.

### Prototype limits (honest list)
- Accounts are stored **on the phone only** (salted, hashed passwords). Password reset by email and Google sign-in are not implemented yet.
- Alerts appear while the app is open. Push notifications when the app is closed need the Cloud phase.
- The event log is kept in memory and clears when the app restarts.
- The smoke value is a relative percentage (0 to 100 % of the ADC range), not calibrated ppm.

UI design: [Figma prototype](https://www.figma.com/design/OloJHT8AruFbRG4oVcxleP/SFPS?node-id=0-1&m=dev&t=na3OoDWv2MPcTAeN-1)

---

## 🗂️ Project Structure
```
FireNova/
├── hardware/
│   ├── FireNova/FireNova.ino        # Arduino sketch
│   └── wiring/                      # schematics and photos
├── app/
│   └── lib/
│       ├── main.dart                # app entry, login, shell, fire alert
│       ├── core.dart                # palette, settings, local auth, widgets
│       ├── tabs.dart                # Home, Monitoring, History, Settings
│       └── bluetooth_link.dart      # HC-06 connection and protocol parser
└── README.md
```

---

## 🗺️ Roadmap
- [x] Arduino prototype: MQ-2, flame sensor, relay, pump, buzzer
- [x] Bluetooth link and Android app (Flutter)
- [x] App UI design (Figma)
- [ ] Cloud + IoT (WiFi module) for alerts from anywhere
- [ ] Push notifications and automatic call to Civil Protection (180)
- [ ] CO₂ suppression for electrical zones (with solenoid valves)
- [ ] Cloud incident history and real user accounts

---

## 👥 Team
**Faculty of Engineering, Innovation University**

| Name | Role |
| :--- | :--- |
| Hussein Mohamed Elsayed | Team Lead, Coding |
| Hossam Ahmed Hossa | UI/UX Design, Hardware |
| Menna Allah Amr Hassan | Hardware |

**Supervisor:** Eng. Eman Ahmed
