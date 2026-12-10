import os
import sys
import time
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.common.keys import Keys
import shutil

OUTPUT_DIR = r"c:\Users\tanma\OneDrive\Documents\CPAD\commute_share\screenshots"
ARTIFACT_DIR = r"C:\Users\tanma\.gemini\antigravity\brain\2ed55aae-61a3-41f6-a26f-a4fd02570dd2\screenshots"
os.makedirs(OUTPUT_DIR, exist_ok=True)
os.makedirs(ARTIFACT_DIR, exist_ok=True)

CHROME_BINARY_CANDIDATES = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    os.path.expandvars(r"%LOCALAPPDATA%\Google\Chrome\Application\chrome.exe"),
]

def find_chrome():
    for p in CHROME_BINARY_CANDIDATES:
        if os.path.exists(p):
            return p
    return None

chrome_path = find_chrome()
opts = Options()
if chrome_path:
    opts.binary_location = chrome_path
opts.add_argument("--headless=new")
opts.add_argument("--no-sandbox")
opts.add_argument("--disable-dev-shm-usage")
opts.add_argument("--disable-gpu")
opts.add_argument("--window-size=1440,1100")
opts.add_argument("--remote-allow-origins=*")

driver = webdriver.Chrome(options=opts)

def save_screenshot(filename):
    local_path = os.path.join(OUTPUT_DIR, filename)
    art_path = os.path.join(ARTIFACT_DIR, filename)
    driver.save_screenshot(local_path)
    shutil.copy2(local_path, art_path)
    print(f"Captured: {filename} ({os.path.getsize(local_path)} bytes)")

try:
    print("Navigating to http://localhost:8080/ ...")
    driver.get("http://localhost:8080/")
    time.sleep(4)

    # Make sure cs_screen is cleared for home screen
    driver.execute_script("localStorage.removeItem('cs_screen');")
    driver.get("http://localhost:8080/")
    time.sleep(5)

    # 1. Capture Home Screen with Highway Corridor Radar & Quick Chips
    save_screenshot("01_home_advanced_radar_and_corridors.png")

    # 2. Scroll slightly to feature the full Highway Corridor Radar in detail
    driver.execute_script("window.scrollBy(0, 320);")
    time.sleep(1)
    save_screenshot("02_highway_corridor_radar_telemetry.png")

    # 3. Now let's switch to search results or search a ride
    # We can set cs_screen to 'ride_detail' to view the luxury cabin seat selector
    driver.execute_script("localStorage.setItem('cs_screen', 'ride_detail');")
    driver.get("http://localhost:8080/")
    time.sleep(5)
    
    # Capture Ride Detail Screen with Interactive Cabin Seat Selector
    save_screenshot("03_ride_detail_cabin_seat_selector.png")

    # Scroll down to show full schematic with seats, luggage, price tally, book button
    driver.execute_script("window.scrollBy(0, 300);")
    time.sleep(1)
    save_screenshot("04_cabin_seat_selector_schematic.png")

    print("All screenshots successfully captured!")
finally:
    driver.quit()
