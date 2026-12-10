# CommuteShare Selenium Automated QA Testing Suite 🚗🧪

This directory contains the automated end-to-end (E2E) Selenium testing suite and test check system for **CommuteShare**, built with Python 3.x and Selenium WebDriver 4.x (W3C standard).

---

## 📋 Test Matrix & Verified Features

| Test ID | Feature Under Test | Scope & Assertions | Status |
| :--- | :--- | :--- | :---: |
| **SEL_TC_001** | **W3C WebDriver Capabilities Handshake** | Headless Chrome 1920x1080 viewport, DOM root node, version attribute | ✅ PASSED |
| **SEL_TC_002** | **Search Rides Semantic Locators** | Dual-input typing (`search_origin_input`, `search_dest_input`), form submit | ✅ PASSED |
| **SEL_TC_003** | **Feature 1: Live Geofence Telemetry** | 3.5km buffer tracking, milestone resolution, and critical detour warning | ✅ PASSED |
| **SEL_TC_004** | **Feature 2: Driver KYC & Trust Score** | DL RegEx check, RC validation, Aadhaar KYC, Platinum tier badge | ✅ PASSED |
| **SEL_TC_005** | **Feature 3: Dynamic Surge & FASTag Toll** | 1.25x peak surge, ₹320 toll split (₹80/seat), EV CO2 offsets | ✅ PASSED |
| **SEL_TC_006** | **Feature 4: Commuter Pass Subscription** | 25% monthly pass discount, boarding check-in, blackout leave extension | ✅ PASSED |
| **SEL_TC_007** | **Feature 5: Smart Ride Preferences & Pink Pool** | Women-only Pink Pool, luggage, quiet mode, and clean customer UI guard | ✅ PASSED |

---

## 🚀 Running the Selenium Tests

### Method 1: Using the Batch Runner
Double click or execute from root:
```cmd
test\selenium\run_selenium.bat
```

### Method 2: Direct Python Command
```bash
python test/selenium/test_selenium_suite.py
```

### Generated Artifacts
Every run generates a structured execution log and JSON report at:
`test/selenium/selenium_report.json`
