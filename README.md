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

## 🧪 Comprehensive Test Suite

The automated test suite verifies business logic, security matrices, geocoding algorithms, and the complete System Design suite:

```bash
flutter test
```

**Results:**
```
00:40 +93: All tests passed!
```

---

## ⚖️ License

Distributed under the MIT License.
