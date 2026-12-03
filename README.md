# 🔥 FireNova: Smart Fire Protection System

**FireNova** is an Arduino-based fire detection and suppression prototype. It detects early signs of fire, triggers a local alarm, and activates a water pump with a sprinkler automatically, while sending status and alerts to a mobile app over Bluetooth.

> **Status:** Working prototype (Faculty of Engineering, Innovation University).
> **Target market:** Residential buildings (homes, apartments, compounds).

---

## 📋 Table of Contents
- [Overview](#-overview)
- [Key Features](#-key-features)
- [Hardware (BOM)](#-hardware-bom)
- [Circuit Wiring](#-circuit-wiring)
- [Getting Started](#-getting-started)
- [App Prototype](#-app-prototype)
- [Roadmap](#-roadmap)
- [Team](#-team)

---

## 💡 Overview
Fires in Egypt are rising: CAPMAS reported **51,029 fire incidents in 2025** (+8.7% vs. 2024), with residential buildings accounting for 36.4% of them and electrical short circuits for 17.9%. Most homes still rely on basic smoke alarms that only make noise.

FireNova closes that gap by combining sensor monitoring, automatic suppression, and a companion mobile app.

---

## ✨ Key Features
- **Early detection:** continuous monitoring with a smoke/gas sensor (MQ-2) and a flame sensor.
- **Automatic suppression:** a relay switches on a 12V water pump and sprinkler when a threshold is exceeded.
- **Local alarm:** buzzer alert at the device.
- **Mobile app (Bluetooth):** live sensor status, alerts, and manual sprinkler control over an HC-06 link.
- **Low-cost, modular build** made from widely available components.

---

## 🛠️ Hardware (BOM)

| Component | Model / Specification | Qty | Function |
| :--- | :--- | :---: | :--- |
| Microcontroller | Arduino Uno | 1 | Main processing and control unit |
| Smoke / gas sensor | MQ-2 | 1 | Detects smoke and combustible gases |
| Flame sensor | IR flame sensor module | 1 | Detects flame / infrared radiation |
| Relay | 1-channel relay module | 1 | Switches the pump |
| Pump | 12V water pump + sprinkler nozzle | 1 | Fire suppression |
| Bluetooth | HC-06 module | 1 | Communication with the mobile app |
| Alarm | Active buzzer | 1 | Local audible warning |
| Power | 12V lithium battery | 1 | Powers the pump and the system |
| Wiring | Jumper wires (M-M, M-F, F-F) + breadboard | – | Connections |

---

## 🔌 Circuit Wiring
Schematics and photos are in the [`/Hardware_and_Wiring`](./Hardware_and_Wiring) folder.

| Part | Arduino pin |
| :--- | :--- |
| MQ-2 (AO) | `A0` |
| Flame sensor (DO) | `D2` |
| Relay (IN) | `D7` |
| Buzzer | `D8` |
| HC-06 TX → Arduino | `D10` (SoftwareSerial RX) |
| HC-06 RX ← Arduino | `D11` (SoftwareSerial TX, through a voltage divider) |

**Notes**
- The pump is powered from the 12V battery **through the relay contacts (COM/NO)**, never directly from an Arduino pin.
- The HC-06 RX pin works at 3.3V, so use a voltage divider (for example 1 kΩ + 2 kΩ) on the Arduino TX line.

---

## 🚀 Getting Started

### Prerequisites
- [Arduino IDE](https://www.arduino.cc/en/software), or [Visual Studio Code](https://code.visualstudio.com/) with the Arduino / PlatformIO extension
- Built-in library: `SoftwareSerial.h`

### Installation
1. Clone this repository:
   ```bash
   git clone https://github.com/YOUR_USERNAME/FireNova.git
   ```
2. Open the sketch in the `/Firmware` folder.
3. Select **Arduino Uno** as the board and the correct COM port.
4. Upload the sketch.
5. Pair your phone with the HC-06 module over Bluetooth, then open the app.

---

## 📱 App Prototype
The mobile app UI was designed in Figma: [View the prototype](https://www.figma.com/design/OloJHT8AruFbRG4oVcxleP/SFPS?node-id=0-1&m=dev&t=na3OoDWv2MPcTAeN-1)

Screens: Login, Home dashboard (sensor readings and safety status), Alert and sprinkler control, Incident log, Settings.

---

## 🗺️ Roadmap
- [x] Arduino prototype with MQ-2, flame sensor, relay, and pump
- [x] Bluetooth link with the app (HC-06)
- [x] App UI design (Figma)
- [ ] Cloud + IoT (WiFi module) for alerts from anywhere
- [ ] Automatic call to Civil Protection (180)
- [ ] CO₂ suppression for electrical zones (with solenoid valves)
- [ ] Incident log and history in the cloud

---

## 👥 Team
**Faculty of Engineering, Innovation University**

| Name | Role |
| :--- | :--- |
| Hussein Mohamed Elsayed | Team Lead, Coding |
| Hossam Ahmed Hossa | UI/UX Design, Hardware |
| Menna Allah Amr Hassan | Hardware |

**Supervisor:** Eng. Eman Ahmed
