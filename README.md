## Part of the Win-Widgets Cooperative Suite

All widgets in this suite share the **Win32 Spatial Cooperative Stacking Engine** (`EnumWindows` + `GetWindowRect`), allowing them to run simultaneously and stack vertically in the bottom-right corner without overlapping each other or third-party desktop overlays.

| Widget | Purpose | Footprint | Repository |
| :--- | :--- | :--- | :--- |
| **Win-Resources-Widget** | Live RAM, CPU, Network Speed (`DL/UL`), Ping & Top Processes | ~15 MB RAM | [View Repo](https://github.com/OmShivamR24/win-resources-widget) |
| **Win-Stay-Awake-Widget** | One-tap Caffeine toggle (`SetThreadExecutionState`) to prevent sleep/dimming | ~12 MB RAM | [View Repo](https://github.com/OmShivamR24/stay-awake-widget) |
| **Win-Pomodoro-Widget** | Minimalist `25:00` Focus & `5m/15m` Break countdown timer pill | ~12 MB RAM | [View Repo](https://github.com/OmShivamR24/focus-widget) |

# Win-Stay-Awake-Widget

An ultra-lightweight, native **Caffeine & PowerToys Awake alternative for Windows 11 and Windows 10**. Built purely with PowerShell and native Win32 APIs (`kernel32.dll` & `user32.dll`), this zero-bloat floating pill keeps your screen on and prevents system sleep with a single tap--using **~12 MB RAM**, **0.0% idle CPU**, and **zero disk I/O**.

---

## Why Use Win-Stay-Awake-Widget?

| Feature | Win-Stay-Awake-Widget | PowerToys Awake / Third-Party Apps |
| :--- | :--- | :--- |
| **Memory Footprint** | **~12 MB RAM** | 60 - 150+ MB RAM |
| **Installation Required** | **None** (Native PowerShell) | Installer / Background Service |
| **Power Plan Modification** | **Zero** (In-memory thread flag) | Often alters Windows power profiles |
| **Screen Collision Avoidance** | **Automatic Vertical Stacking** | Overlaps other desktop widgets |

---

## Key Features

* **Native Kernel Sleep Prevention:** Calls Windows' `SetThreadExecutionState` (`kernel32.dll`) directly to keep your display awake during long downloads, builds, presentations, or remote sessions without modifying your Windows power settings.
* **Cooperative Vertical Stacking:** Uses Win32 `EnumWindows` and `GetWindowRect` spatial detection to automatically dock in the bottom-right corner and stack vertically above any existing floating widgets--never overlapping your own tools or third-party overlays.
* **True 32-Bit Per-Pixel Alpha Rendering:** Uses `UpdateLayeredWindow` (`user32.dll`) for crisp, anti-aliased vector typography with rounded corners and a 100% reliable click hit-box.
* **Two Visual Modes:**
  * **Glass Pill Mode (Default):** Translucent dark slate rounded pill (`#18181B`) with a subtle hairline border.
  * **Text-Only High-Contrast Mode:** Dissolves the background completely while rendering high-contrast **Gold-Amber** (`[*] AWAKE: ON`) and **Muted Slate** (`[zZ] AWAKE: OFF`) text framed by a dark contrast halo.
* **100% Laptop Trackpad Compliant:** All controls work via single tap (`Left-Click`) and two-finger tap (`Right-Click`).

---

## Project Structure

```text
win-stay-awake-widget/
|-- Stay_Awake_Widget.ps1    # Core Win32 Layered Window + Kernel32 Awake script
|-- Launch_Awake_Widget.vbs  # Optional silent wrapper to launch without a console flash
+-- README.md                # Documentation
```

---

## Quick Start

### 1. Run Immediately
```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Stay_Awake_Widget.ps1
```

### 2. Silent Launch (No Console Window Flash)
Create a 2-line `Launch_Awake_Widget.vbs` file in the same folder:
```vbscript
Set WshShell = CreateObject("WScript.Shell")
WshShell.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -File ""Stay_Awake_Widget.ps1""", 0, False
```
Double-click the `.vbs` file anytime to launch the widget silently. *(To run at boot, place a shortcut to the `.vbs` file inside `Win + R` -> `shell:startup`).*

---

## Controls

| Action | Laptop Trackpad / Mouse Trigger |
| :--- | :--- |
| **Toggle Awake ON / OFF** | `Left-Click` (single tap) anywhere on the pill |
| **Switch to Frameless Text-Only** | `Right-Click` (two-finger tap) -> **`Text-Only (No Background)`** |
| **Exit & Restore Normal Sleep** | `Right-Click` -> **`Close Widget`** *(automatically clears execution flags)* |

---

## Contributing

Contributions, issues, and feature suggestions are welcome! Feel free to open a pull request or submit an issue if you have ideas for additional lightweight Win32 micro-widgets.

---

## Suggested GitHub Topics

`windows-11` `powershell` `caffeine` `stay-awake` `keep-awake` `desktop-widget` `win32-api` `lightweight` `zero-bloat` `productivity-tools`
