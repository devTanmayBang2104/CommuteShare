# CommuteShare

[![Flutter CI](https://github.com/devTanmayBang2104/CommuteShare/actions/workflows/ci.yml/badge.svg)](https://github.com/devTanmayBang2104/CommuteShare/actions/workflows/ci.yml)

A cross-platform peer-to-peer intercity carpooling and fuel-sharing application built with Flutter, engineered for Indian highway corridors (Mumbai–Pune, Pune–Nashik, Mumbai–Nashik, Pune–Latur, and regional expressways) with OpenStreetMap Nominatim geocoding, server-isolated 4-digit boarding OTP verification, and client-side resilience patterns backed by Cloud Firestore rules and Firebase Cloud Functions.

> **Architecture Note:** CommuteShare is a portfolio engineering project. Document KYC, background-check badges, and national ID masking (`TrustVerificationService`) are **simulated client-side regex/format checks** (no live government RTO, UIDAI, or police background APIs are called). Corridor telemetry feeds, FASTag/fuel estimates, and local demo fallback accounts when Firebase Auth is unconfigured also run client-side. See [docs/SYSTEM_DESIGN.md](docs/SYSTEM_DESIGN.md) for the exact client/server trust boundary.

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

### 5. Availability & Boarding Security: Token Bucket Rate Limiter & Server-Verified OTP
- **Enforced Rate Limiting:** `RideService.searchRides` enforces `searchRateLimiter.tryAcquire()`, throwing `RateLimitExceededException` when burst quota (`15` requests) is exceeded and surfacing the error in `SearchRidesScreen`.
- **Server-Authoritative Booking, Cancellation & OTP Lifecycle:**
  - Remote bookings invoke [`createBookingAtomic`](firebase/functions/index.js) Cloud Function, which computes exact fare (`pricePerSeat * seatsBooked`), decrements `availableSeats` atomically, generates the CSPRNG 4-digit OTP on the server, and stores keyed `otpHmac` (`OTP_HMAC_SECRET` via Firebase `defineSecret`) solely inside `bookings/{bookingId}/private/boarding`.
  - Remote cancellations invoke [`cancelBookingAtomic`](firebase/functions/index.js) to mark the booking cancelled and restore `availableSeats` atomically in a single transaction.
  - Drivers verify OTPs via [`verifyBoardingOtp`](firebase/functions/index.js) with server-side 3-attempt lockout and constant-time comparison; passengers can rotate locked/confirmed PINs via [`reissueBoardingOtp`](firebase/functions/index.js).
- **Tightened Firestore Security Rules:** [firestore.rules](firestore.rules) denies client-side `bookings.create` and non-driver booking cancellations (`cancelBookingAtomic` only), restricts ride `update` mutations to an explicit allowlist (locking `driverId`, `availableSeats`, `totalSeats`, and post-booking `pricePerSeat`), prevents drivers from jumping directly to `'in_progress'` or `'completed'` without Cloud Function OTP verification, isolates `bookings/{bookingId}/private/**` from drivers, scopes `chats` to sender/receiver, and uses `resource.data.userId` checks on `sos_alerts`. Both rules tests ([firestore.rules.test.js](firebase/functions/test/firestore.rules.test.js)) and Cloud Functions lifecycle/concurrency tests ([functions.emulator.test.js](firebase/functions/test/functions.emulator.test.js)) execute against the Firebase Firestore Emulator in GitHub Actions CI.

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

3. **Deploy Firebase Cloud Functions & Firestore Rules (Requires Firebase Blaze Plan):**
   ```bash
   cd firebase/functions && npm install && cd ../..
   firebase functions:secrets:set OTP_HMAC_SECRET   # required secret before deploy
   firebase deploy --only functions,firestore:rules
   ```

4. **Run static analysis, Flutter tests, & Emulator Rules/Functions tests:**
   ```bash
   flutter analyze --no-fatal-infos
   flutter test
   OTP_HMAC_SECRET=local-dev-secret npx firebase-tools emulators:exec --project commuteshare-f5297 --only firestore "cd firebase/functions && npm run test:all"
   ```
   *(To enable local demo fallback accounts when running offline without Firebase Auth, pass `--dart-define=ENABLE_DEMO_AUTH=true`.)*

---

## What I'd Do Before Production Launch

CommuteShare is scoped as a portfolio project. Before onboarding real paying commuters, the following production hardening steps would be needed:
- **Separate Staging & Production Environments:** Split Firebase projects, deploy App Check / Play Integrity, and rotate `OTP_HMAC_SECRET` via Cloud Secret Manager.
- **Payment Escrow & Refunds:** Integrate Razorpay / UPI Intent webhooks with server-side idempotency before seat confirmation.
- **Live KYC & Trust Provider:** Replace simulated format validation with Digilocker / Driving License verification APIs and store verification state server-side.
- **Monitoring, Alerting & Disputes:** Add Cloud Monitoring alerts on failed Cloud Functions transactions, structured audit logging, and a trip dispute/refund workflow.

5. **Optional E2E Selenium Smoke Suite (for built web target):**
   ```bash
   python test/selenium/test_selenium_suite.py
   ```

---

## License

Distributed under the MIT License.
