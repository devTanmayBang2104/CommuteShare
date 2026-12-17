import os
import sys
import time
import shutil
import socket
import subprocess
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.common.action_chains import ActionChains

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

REPO_ROOT = r"C:\Users\tanma\OneDrive\Documents\CPAD\Project - CommuteShare\commute_share"
OUTPUT_DIR = os.path.join(REPO_ROOT, "screenshots")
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

def wait_for_port(port, timeout=10.0):
    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            with socket.create_connection(("127.0.0.1", port), timeout=0.5):
                return True
        except OSError:
            time.sleep(0.2)
    raise RuntimeError(f"Port {port} did not open in time")

def get_driver(width=1400, height=1900):
    chrome_path = find_chrome()
    opts = Options()
    if chrome_path:
        opts.binary_location = chrome_path
    opts.add_argument("--headless=new")
    opts.add_argument("--no-sandbox")
    opts.add_argument("--disable-dev-shm-usage")
    opts.add_argument("--disable-gpu")
    opts.add_argument(f"--window-size={width},{height}")
    opts.add_argument("--remote-allow-origins=*")
    return webdriver.Chrome(options=opts)

def save(driver, filename):
    local_path = os.path.join(OUTPUT_DIR, filename)
    art_path = os.path.join(ARTIFACT_DIR, filename)
    driver.save_screenshot(local_path)
    shutil.copy2(local_path, art_path)
    print(f"Captured: {filename} ({os.path.getsize(local_path)} bytes)")

def enable_flutter_semantics(driver):
    driver.execute_script("""
        const ph = document.querySelector('flt-semantics-placeholder');
        if (ph) { ph.click(); }
    """)
    time.sleep(1.5)

def click_semantics_containing(driver, substring):
    res = driver.execute_script("""
        const sub = arguments[0].toLowerCase();
        const nodes = document.querySelectorAll('flt-semantics, [role="button"], [aria-label]');
        let best = null;
        for (const el of nodes) {
            const label = (el.getAttribute('aria-label') || el.textContent || '').toLowerCase();
            if (label.includes(sub)) {
                const r = el.getBoundingClientRect();
                if (r.width > 0 && r.height > 0 && r.top >= 0 && r.top < window.innerHeight) {
                    const area = r.width * r.height;
                    if (!best || area < best.area) {
                        best = {el: el, x: r.left + r.width / 2, y: r.top + r.height / 2, area: area, label: label};
                    }
                }
            }
        }
        return best;
    """, substring)
    if not res:
        print(f"Lookup '{substring}': NOT FOUND")
        return False
    print(f"Lookup '{substring}': ({res['x']:.1f}, {res['y']:.1f}) area={res['area']:.0f}")
    ActionChains(driver).move_to_element(res['el']).click().perform()
    return True

server = subprocess.Popen(
    [sys.executable, "-m", "http.server", "8080", "--directory", os.path.join(REPO_ROOT, "build", "web")],
    cwd=REPO_ROOT,
    stdout=subprocess.DEVNULL,
    stderr=subprocess.DEVNULL,
)

try:
    wait_for_port(8080)
    print("Temporary web server listening on 8080.")

    # 1. Home Screen (showing 635 Eateries button & Route Food Stops 635 Real Eateries tile)
    d1 = get_driver(1400, 1900)
    try:
        d1.get("http://localhost:8080/")
        time.sleep(3)
        d1.execute_script("localStorage.removeItem('cs_screen');")
        d1.get("http://localhost:8080/")
        time.sleep(5)
        save(d1, "05_home_635_restaurants_hub.png")
    finally:
        d1.quit()

    # 2. Explorer Modal (1400x1150) opened via Semantics click on 'Route Food Stops' or '635 Eateries'
    d2 = get_driver(1400, 1150)
    try:
        d2.get("http://localhost:8080/")
        time.sleep(3)
        d2.execute_script("localStorage.removeItem('cs_screen');")
        d2.get("http://localhost:8080/")
        time.sleep(5)
        enable_flutter_semantics(d2)
        clicked = click_semantics_containing(d2, "635 eateries")
        if not clicked:
            clicked = click_semantics_containing(d2, "route food stops")
        time.sleep(2.5)
        save(d2, "06_explorer_modal_635_all_corridors.png")

        # Click a visible Maharashtra corridor tab inside the modal (e.g., Aurangabad or All Corridors)
        enable_flutter_semantics(d2)
        filtered = click_semantics_containing(d2, "aurangabad")
        if not filtered:
            filtered = click_semantics_containing(d2, "all corridors")
        time.sleep(2)
        save(d2, "07_explorer_modal_maharashtra_filtered.png")
    finally:
        d2.quit()

    # 3. Ride Detail Screen with inline Food Stops Strip & View All 635 (1400x2200)
    d3 = get_driver(1400, 2200)
    try:
        d3.get("http://localhost:8080/")
        time.sleep(3)
        d3.execute_script("localStorage.setItem('cs_screen', 'ride_detail');")
        d3.get("http://localhost:8080/")
        time.sleep(5)
        save(d3, "08_ride_detail_635_food_stops.png")
    finally:
        d3.quit()

finally:
    server.terminate()
    try:
        server.wait(timeout=5)
    except subprocess.TimeoutExpired:
        server.kill()
    print("Temporary web server closed cleanly.")
