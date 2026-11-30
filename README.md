<!--
File path: README_EN.md
Purpose:   Project Overview, System Requirements & Quick Start (GitHub Release)
Version:   1.6.0
Date:      2026-11-30 12:15:00
Author:    Frank Kuempel (FK)
-->

[Deutsch](README.md) | **English**

# Ulanzi D100H REAPER OSC Bridge (`v1.6.0`)

Bidirectional integration of the **Ulanzi D100H hardware controller** (endless rotary encoder with push function + 7 LCD keys) into **Cockos REAPER** via Open Sound Control (OSC).

This project combines a graphical **ReaImGui configuration manager** inside REAPER with a local **Python OSC bridge** to map all **26 hardware inputs** (5 dial actions plus Single, Double, and Triple Press across all 7 keys) to REAPER with zero lag, dynamic rotary acceleration, and full suppression of operating system alert sounds.

---

## Key Features

* **26 Customizable Hardware Inputs:**
  * **Rotary Dial (5 Actions):** Rotate Left/Right, Click (Press), and Press + Rotate Left/Right (Shift mode).
  * **7 Hardware Keys (21 Actions):** Independent mappings for **Single Press (1×)**, **Double Press (2×)**, and **Triple Press (3×)**.
* **Dynamic Rotary Acceleration:** Multi-stage velocity curve (Slow / Medium / Fast) for precise timeline scrubbing, zooming, horizontal scrolling, volume, and pan adjustments.
* **4 Workflow Presets:**
  1. *Tracking & Recording*
  2. *Editing & Arrangement*
  3. *Mixing & Automation*
  4. *Navigation, Markers & Zoom*
* **Ergonomic Left-/Right-Handed Layout:** Key 4 acts as a central tactile anchor; a 1-click toggle mirrors the outer keys (`1↔7`, `2↔6`, `3↔5`).
* **Bilingual User Interface (DE / EN):** Instant language switching between German and English directly inside the REAPER manager GUI.
* **Automated Process Lifecycle:** Launches the Python bridge automatically when REAPER starts (`__startup.lua`) and terminates it cleanly upon closing REAPER, including automatic PID file cleanup.
* **ReaPack Integration:** Direct installation and updates via GitHub.

---

## System Requirements & Platform Support

### General Prerequisites
* **DAW:** Cockos REAPER (v6.80 or newer recommended)
* **REAPER Extensions:** [ReaPack](https://reapack.com/) and **ReaImGui** (`ReaImGui: Dear ImGui for Cockos REAPER`)
* **Python:** Python 3.10 or newer (including `python-osc` and `pynput`)
* **Hardware & Required Software:** **Ulanzi D100H** and the **Ulanzi Studio** background application

> **Important Note on Ulanzi Studio:** The Ulanzi D100H does not store key mappings, LCD icons, or multi-press timing (Single/Double/Triple Press) permanently on the device itself. **Ulanzi Studio** must run actively in the background to translate physical inputs into the configured `F13–F24` hotkey combinations.

### Supported Operating Systems

| Platform | Status | Notes |
| :--- | :--- | :--- |
| **Windows 10 / 11** | **Fully Supported** | Uses the native Windows Low-Level Keyboard Hook (`WH_KEYBOARD_LL`) for low-latency hotkey interception, focus detection, and system beep suppression. Runs windowless via `pythonw.exe`. |
| **macOS** | **Fully Supported** | Uses `python3` with macOS process monitoring (`REAPER`) and frontmost window detection. Ulanzi Studio uses `Cmd (⌘)` instead of `Win` as a modifier. Requires Accessibility permission under *System Settings → Privacy & Security → Accessibility*. |

---

## Quick Start Installation via ReaPack (GitHub)

1. In REAPER, open **Extensions → ReaPack → Import repositories...**
2. Paste the following repository URL and click **OK**:
   ```text
   https://raw.githubusercontent.com/MakeMeBetterInProgramming/ULANZI_D100H_REAPER_BRIDGE/main/index.xml
   ```
3. Open **Extensions → ReaPack → Browse packages**, search for `Ulanzi D100H`, select the package (**Install**), and click **Apply**.
4. Install the required Python dependencies once via Terminal / Command Prompt:
   ```bash
   pip install python-osc pynput
   ```
5. Open REAPER's Action List (`?`) and run **`Script: FK_UlanziD100H_OSC_Manager.lua`**.

For detailed instructions on configuring REAPER OSC and Ulanzi Studio, see the [User Manual (`MANUAL_EN.md`)](MANUAL_EN.md).

---

## Repository Structure

```text
ULANZI_D100H_REAPER_BRIDGE/
├── index.xml                                      # ReaPack package index for GitHub
├── LICENSE                                        # MIT License
├── README.md                                      # Project overview (German)
├── README_EN.md                                   # Project overview (English)
├── MANUAL.md                                      # Full user manual (German)
├── MANUAL_EN.md                                   # Full user manual (English)
├── bridge/
│   ├── bridge.py                                  # Python OSC bridge (Windows & macOS)
│   ├── config.json                                # Synchronized bridge configuration
│   └── requirements.txt                           # Python dependencies (python-osc, pynput)
└── reapack/
    ├── build_local_index.py                       # Generator for the ReaPack index.xml
    ├── OSC/
    │   └── UlanziD100H.ReaperOSC                  # REAPER OSC pattern definition
    └── Scripts/
        ├── FK_UlanziD100H_OSC_Manager.lua         # ReaImGui configuration manager (DE/EN)
        ├── FK_UlanziD100H_ConfigSync.lua          # Synchronization with reaper.ini & config.json
        └── FK_UlanziD100H_Bridge_AutoLifecycle.lua # Startup lifecycle script for __startup.lua
```

---

## License & Author

* **Author:** Frank Kuempel (FK)
* **License:** [MIT License](LICENSE)
