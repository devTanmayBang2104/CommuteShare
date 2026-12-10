import os
import sys
import time
import shutil
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.chrome.options import Options

OUTPUT_DIR = r"c:\Users\tanma\OneDrive\Documents\CPAD\commute_share\screenshots"
ARTIFACT_DIR = r"C:\Users\tanma\.gemini\antigravity\brain\2ed55aae-61a3-41f6-a26f-a4fd02570dd2\screenshots"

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
opts.add_argument("--window-size=1400,1600")
opts.add_argument("--remote-allow-origins=*")

driver = webdriver.Chrome(options=opts)

try:
    driver.get("http://localhost:8080/")
    time.sleep(3)
    driver.execute_script("localStorage.removeItem('cs_screen');")
    driver.get("http://localhost:8080/")
    time.sleep(5)

    # Click Browse All Available Carpools or Search Carpools button
    # In Flutter Web CanvasKit, we can click using coordinates or find the button by sematics/text or coordinates
    # The 'Browse All Available Carpools' is around center x ~ 700, y ~ 640
    # Let's use action chains to click
    from selenium.webdriver.common.action_chains import ActionChains
    actions = ActionChains(driver)
    actions.move_by_offset(700, 642).click().perform()
    time.sleep(4)

    local_path = os.path.join(OUTPUT_DIR, "03_search_results_with_eco_badges.png")
    art_path = os.path.join(ARTIFACT_DIR, "03_search_results_with_eco_badges.png")
    driver.save_screenshot(local_path)
    shutil.copy2(local_path, art_path)
    print("Captured search results screenshot!")
finally:
    driver.quit()
