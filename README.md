# CommuteShare

A cross-platform peer-to-peer intercity carpooling and fuel-sharing application built with Flutter, engineered for Indian highway corridors (Mumbai–Pune, Pune–Nashik, Mumbai–Nashik, Pune–Latur, and regional expressways) with OpenStreetMap Nominatim geocoding, SHA-256 boarding OTP verification, and client-side resilience patterns backed by Cloud Firestore rules and a Cloud Functions blueprint.

> **Architecture Note:** CommuteShare is a portfolio engineering project. Several external integrations (UIDAI/RTO KYC format checks, corridor telemetry feeds, FASTag/fuel estimates, and demo fallback accounts when Firebase Auth is not configured) run as simulated client-side modules rather than live government or payment APIs. See [docs/SYSTEM_DESIGN.md](docs/SYSTEM_DESIGN.md) for the exact client/server trust boundary.

---

## Core Resilience & Concurrency Patterns

CommuteShare wires client-side resilience and concurrency primitives directly into its Flutter service layer (`lib/core/`):

### 1. Resilience: Circuit Breaker with Canary Probing & Jittered Backoff
- **Pattern:** 3-state Circuit Breaker (`CLOSED` ➔ `OPEN` ➔ `HALF-OPEN`) wrapping Cloud Firestore REST and OpenStreetMap Nominatim requests.
- **Fail-Fast & Fallback:** Trips to `OPEN` after consecutive upstream failures, using Full Jitter exponential backoff to avoid synchronized client retry spikes.

### 2. Data Integrity: Idempotency Keys & Atomic Seat Transactions
- **Pattern:** UUIDv4 `IdempotencyManager` deduplicating rapid user retries, paired with atomic seat decrements in `RideService.bookSeats`.
- **Atomic Concurrency Guard:** Uses `FirebaseFirestore.runTransaction` when the Firestore SDK is attached, and an in-process per-ride async lock plus Firestore REST `documents:commit` with `updateTime` optimistic concurrency preconditions (`409` conflict rejection) over REST.
- **Strict HTTP Error Semantics:** Both 4xx client/permission errors (`401`/`403`/`409`) and 5xx server failures throw `FirestoreHttpException` instead of silently succeeding locally; only transient 5xx/network failures are queued to the offline outbox.

### 3. Multi-Tier Cache with Cache-Aside & Targeted Invalidation
- **Pattern:** L1 in-memory LRU cache + L2 persistent local cache (`PlatformStorage` on Web / `SharedPreferences` on mobile & desktop).
- **Targeted Invalidation:** `RideService` clears search cache entries on every ride creation, seat booking, or status mutation.

### 4. Eventual Consistency: Transactional Offline Outbox (`OutboxSyncCoordinator`)
- **Pattern:** Client Write-Ahead Log (`OfflineOutboxQueue`) persisted to Web `PlatformStorage` or mobile/desktop `SharedPreferences`.
- **Active FIFO Replay:** `OutboxSyncCoordinator` starts in `main.dart`, listens to `AppLifecycleState.resumed`, and periodically drains queued `post_ride`, `update_ride_status`, `create_booking`, `cancel_booking`, and `update_booking_status` mutations in FIFO order across `RideService` and `BookingService`.

### 5. Availability & Boarding Security: Token Bucket Rate Limiter & Hashed OTP Guard
- **Enforced Rate Limiting:** `RideService.searchRides` enforces `searchRateLimiter.tryAcquire()`, throwing `RateLimitExceededException` when burst quota (`15` requests) is exceeded and surfacing the error in `SearchRidesScreen`.
- **SHA-256 OTP Verification & Brute-Force Guard:** `BookingModel` stores per-booking salted SHA-256 digests (`OtpCrypto.hashBookingOtp`), generates fallback PINs with `Random.secure()`, redacts plaintext OTPs from driver manifests (`redactedForDriver()`), and locks verification via `OtpBruteForceGuard` for 5 minutes after 3 consecutive invalid 4-digit guesses.
- **Server-Side Enforcement Blueprint:** [firestore.rules](firestore.rules) scopes bookings to `passengerId`/`driverId` and blocks drivers from modifying OTP fields, while [firebase/functions/index.js](firebase/functions/index.js) provides an authoritative Cloud Function for server-side OTP verification and lockout.

---

## Key Application Features

- **Route Search & Matching:** Intercity corridor search with origin, destination, date, seat counter, and weighted route-matching recommendations.
- **OpenStreetMap & Nominatim Geocoding:** Address and landmark autocomplete without proprietary map SDK lock-in.
- **Boarding OTP Verification:** Passengers receive a 4-digit boarding PIN at checkout; drivers verify passengers against the hashed digest.
- **Trip Lifecycle Management:** State machine progression (`scheduled` ➔ `ongoing` ➔ `completed`) with post-trip ratings and review aggregation.
- **Highway Corridor & Food Pitstops:** Verified regional expressway stops, EV charging filters, fuel-split & FASTag toll breakdown, and simulated commuter pass tiers.
- **Simulated Driver Trust Score (Demo):** Regex/format checks for Indian DL, RC, and masked Aadhaar UI paired with a deterministic Trust Score rubric (`TrustVerificationService`).

---

## Tech Stack

- **Framework:** Flutter 3.x (Web, Android, iOS, Desktop)
- **Language:** Dart 3.x (Sound null safety)
- **State Management:** Provider (`AuthProvider`, `RideProvider`, `BookingProvider`)
- **Cloud Backend:** Cloud Firestore (real-time `.snapshots()` listeners + authenticated REST with Bearer ID tokens)
- **Authentication:** Firebase Authentication (with opt-in demo accounts when Firebase is unavailable locally)
- **Configuration:** Compile-time environment overrides via `FirebaseConfig` (`--dart-define=FIREBASE_API_KEY=...`)
- **CI:** GitHub Actions (`.github/workflows/ci.yml`) running `flutter analyze` and `flutter test`

---

## Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (v3.19.0+)
- Google Chrome (for web evaluation) or Android Studio

### Installation & Run

1. **Clone and install dependencies:**
   ```bash
   git clone https://github.com/devTanmayBang2104/CommuteShare.git
   cd CommuteShare
   flutter pub get
   ```

2. **Run with optional Firebase environment overrides:**
   ```bash
   flutter run -d chrome --dart-define=FIREBASE_API_KEY=your_api_key
   ```

3. **Run static analysis and tests:**
   ```bash
   flutter analyze --no-fatal-infos
   flutter test
   ```

4. **Optional E2E Selenium Smoke Suite (for built web target):**
   ```bash
   python test/selenium/test_selenium_suite.py
   ```

---

## License

Distributed under the MIT License.
