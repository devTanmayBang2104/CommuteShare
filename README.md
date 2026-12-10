# CommuteShare 🚗⚡

An enterprise-grade, cross-platform peer-to-peer carpooling and fuel-sharing platform built with Flutter. Engineered for regional intercity corridors (such as Mumbai–Pune, Pune–Latur, and Mumbai–Nashik) with OpenStreetMap geocoding, zero-knowledge OTP ride verification, and production-grade distributed system architectures.

---

## 🏛️ Top 5 Production-Grade System Design Concepts

CommuteShare incorporates five core enterprise distributed system patterns to ensure high availability, financial/booking consistency, sub-millisecond query performance, and offline fault tolerance:

### 1. 🛡️ Resilience: Circuit Breaker with Canary Probing & Jittered Backoff
- **Pattern:** 3-state Circuit Breaker (`CLOSED` ➔ `OPEN` ➔ `HALF-OPEN`) protecting upstream Cloud Firestore REST and OpenStreetMap Nominatim endpoints.
- **Fail-Fast & Fallback:** Trips to `OPEN` after threshold failures, immediately returning local fallback data without waiting for network timeouts.
- **Full Jitter Exponential Backoff:** Randomizes retry intervals ($\text{Delay} = \text{UniformRandom}(0, \min(\text{MaxDelay}, \text{BaseDelay} \times 2^{\text{attempt}}))$) to prevent client retry thundering herds.

### 2. 🔐 Data Integrity: Idempotency Key Management & Anti-Double-Booking
- **Pattern:** Distributed Idempotency Manager utilizing UUIDv4 transaction keys.
- **Atomic Concurrency Defense:** Prevents duplicate seat decrements, double charges, or concurrent booking race conditions when users retry requests on unstable mobile networks.
- **Replay Cache:** Idempotent requests within the TTL window return the cached confirmation without triggering duplicate database side effects.

### 3. ⚡ High-Throughput Performance: Multi-Tier Cache with Cache-Aside
- **Pattern:** Tiered cache hierarchy combining **L1 In-Memory LRU Cache** (sub-millisecond access) and **L2 Durable Persistent Cache** (`PlatformStorage` / IndexedDB).
- **Cache-Aside Strategy:** Read L1 $\rightarrow$ Read L2 $\rightarrow$ Database Fetch $\rightarrow$ Write-through to L1 & L2.
- **Targeted Cache Invalidation:** Real-time eviction of affected route keys upon ride publishing, seat reservations, or status changes to maintain cache coherence.

### 4. 📦 Eventual Consistency: Transactional Offline Outbox Queue (WAL)
- **Pattern:** Write-Ahead Log (WAL) client outbox pattern for highway cellular dead zones (e.g., Western Ghats expressway tunnels).
- **Guaranteed Delivery:** Local mutations (seat bookings, status updates, OTP verifications) are stored in durable persistent storage before network dispatch.
- **FIFO Replay:** When connectivity resumes, a background dispatcher processes queued mutations in strict chronological sequence with retry backoff.

### 5. 🚦 Security & Availability: Token Bucket Rate Limiting & OTP Brute-Force Guard
- **Pattern:** Token Bucket algorithm with fractional replenishment over time, defending search APIs against automated scraping while accommodating natural user bursts.
- **Anti-Brute-Force Security:** Tracks failed boarding OTP verification attempts. Enforces an exponential 5-minute lockout after 3 consecutive failures, completely eliminating 4-digit PIN enumeration attacks.

---

## 🌟 Key Application Features

- **BlaBlaCar-Style Search UI:** Clean, distraction-free search interface with origin, destination, date, and seat counter.
- **OpenStreetMap & Nominatim Geocoding:** Live address and landmark autocompletion without proprietary mapping API costs.
- **Zero-Knowledge Boarding OTP:** Passengers receive a secure 4-digit physical presence verification code upon booking confirmation.
- **Trip Lifecycle Management:** State progression machine (`scheduled` ➔ `ongoing` ➔ `completed`) with post-trip driver ratings and feedback.
- **Responsive Navigation:** Universal desktop top-navigation bar with 1-tap role switcher pill (`[ 👤 Passenger | 🚗 Driver ]`) and mobile bottom navigation bar.

---

## 🏗️ Tech Stack

- **Framework:** Flutter 3.x (Web, Android, iOS, Desktop)
- **Language:** Dart 3.x (Sound null safety)
- **State Management:** Provider
- **Cloud Backend:** Google Cloud Firestore (REST API & Real-time SDK)
- **Authentication:** Firebase Authentication
- **Geocoding:** OpenStreetMap Nominatim API
- **Design System:** Material 3 with Plus Jakarta Sans typography

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (v3.19.0+)
- Google Chrome (for web evaluation) or Android Studio

### Installation & Run

1. **Clone the repository:**
   ```bash
   git clone https://github.com/devTanmayBang2104/CommuteShare.git
   cd CommuteShare
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Run on Web:**
   ```bash
   flutter run -d chrome
   ```

4. **Run on Android / Physical Device:**
   ```bash
   flutter run
   ```

---

## ⚡ 5 Ultra-Advanced Enterprise Features (v2.0)

In addition to the core carpooling features, CommuteShare features 5 enterprise subsystems with automated Selenium W3C test checks:

### 1. 🛰️ Live Corridor Geofencing & Telemetry Tracking with Deviation Engine
- Real-time vehicle GPS ping tracking, speed monitoring, and dynamic ETA progression across major regional corridors (e.g., Mumbai–Pune Expressway).
- Automated Haversine distance geofence engine flagging route corridor deviations (>3.5 km) and expressway overspeeding (>110 km/h).

### 2. 🛡️ Driver KYC Verification & Trust/Safety Compliance Subsystem
- Real-time format validation for Indian Driving Licenses (RTO), Vehicle Registration Certificates (RC), and UIDAI Masked Aadhaar.
- Automated weighted scoring algorithm computing a 0–100 **Trust Score** and multi-tier verification badges (`Platinum`, `Gold`, `Silver`).

### 3. ⚡ Dynamic Surge Pricing & FASTag Electronic Toll-Sharing Optimizer
- Dynamic time-of-day rush and monsoon weather surge pricing multipliers (1.0x to 1.6x).
- Automated FASTag electronic toll splitting across vehicle occupants (e.g. Khalapur + Talegaon toll ₹320 split equally per passenger).
- Multi-powertrain fuel economics breakdown (EV, Petrol, Diesel, CNG) with verified CO2 offset tracking.

### 4. 🎟️ Recurring Commuter Pass & Scheduled Carpool Pools
- Daily office commuter subscriptions (Weekly 15% discount, Monthly 25% discount, Quarterly 35% discount).
- Boarding check-in trip deduction and vacation blackout date management with automated validity extensions.
- Scheduled corporate carpool pools (e.g., Thane ➔ Hinjewadi IT Park).

### 5. 🧪 End-to-End Selenium Testing Suite & QA Health Automation Center
- In-app interactive QA Health Dashboard running 8 automated system diagnostics with real-time logging.
- Python 3 / Selenium 4.x Headless Chrome automated test runner (`test/selenium/test_selenium_suite.py`) validating W3C WebDriver semantic selectors, accessibility trees, and end-to-end user workflows.

---

## 🧪 Comprehensive Test Suite & Selenium QA Checks

### 1. Flutter Unit & Integration Tests (116 Tests)
```bash
flutter test
```
**Results:**
```
00:24 +116: All tests passed!
```

### 2. Selenium E2E Headless Test Suite
```bash
python test/selenium/test_selenium_suite.py
```
*Or on Windows: run `test\selenium\run_selenium.bat`*

**Results:**
```
Ran 7 tests in 6.356s
OK (100% Passed)
```

---

## ⚖️ License

Distributed under the MIT License.
