import os
import sys
import time
import shutil
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.common.keys import Keys
from selenium.webdriver.common.action_chains import ActionChains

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

def get_driver(height=1100):
    opts = Options()
    if chrome_path:
        opts.binary_location = chrome_path
    opts.add_argument("--headless=new")
    opts.add_argument("--no-sandbox")
    opts.add_argument("--disable-dev-shm-usage")
    opts.add_argument("--disable-gpu")
    opts.add_argument(f"--window-size=1400,{height}")
    opts.add_argument("--remote-allow-origins=*")
    return webdriver.Chrome(options=opts)

def save(driver, filename):
    local_path = os.path.join(OUTPUT_DIR, filename)
    art_path = os.path.join(ARTIFACT_DIR, filename)
    driver.save_screenshot(local_path)
    shutil.copy2(local_path, art_path)
    print(f"Captured: {filename} ({os.path.getsize(local_path)} bytes)")

# 1. Capture Full Home Screen (Height 1900 to see Radar & Elevation Profile in full)
d1 = get_driver(1900)
try:
    d1.get("http://localhost:8080/")
    time.sleep(3)
    d1.execute_script("localStorage.removeItem('cs_screen');")
    d1.get("http://localhost:8080/")
    time.sleep(5)
    save(d1, "01_home_screen_radar_and_corridors.png")
finally:
    d1.quit()

# 2. Capture Ride Detail Screen with Interactive Cabin Seat Selector (Height 2000 to see full schematic, luggage, price tally)
d2 = get_driver(2200)
try:
    d2.get("http://localhost:8080/")
    time.sleep(3)
    d2.execute_script("localStorage.setItem('cs_screen', 'ride_detail');")
    d2.get("http://localhost:8080/")
    time.sleep(5)
    save(d2, "02_ride_detail_cabin_seat_selector.png")
finally:
    d2.quit()

print("All screenshots successfully captured!")
