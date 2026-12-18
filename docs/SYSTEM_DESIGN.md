# Client-Side Resilience & Backend Architecture: CommuteShare

CommuteShare applies resilience, concurrency, and caching patterns inside the Flutter service layer (`lib/core/` and `lib/services/`), paired with Cloud Firestore security rules and a Cloud Functions blueprint for server-authoritative verification.

---

## System Architecture Overview

```
                        +---------------------------------------+
                        |       Client Presentation Layer       |
                        |   (Flutter Web, Android, iOS Native)  |
                        +-------------------+-------------------+
                                            |
                      +---------------------v---------------------+
                      |       Core State & Provider Mesh          |
                      | (AuthProvider, RideProvider, BookingProv) |
                      +---------------------+---------------------+
                                            |
           +--------------------------------v--------------------------------+
           |                  CLIENT SYSTEM DESIGN LAYER                     |
           |                                                                 |
           |  [1] Token Bucket Rate Limiter   [2] Idempotency Key Manager    |
           |  [3] Multi-Tier Cache-Aside      [4] OutboxSyncCoordinator      |
           |  [5] Circuit Breaker + Jitter    [6] OtpCrypto & Brute Guard    |
           +--------------------------------+--------------------------------+
                                            |
              +-----------------------------+-----------------------------+
              |                             |                             |
+-------------v--------------+   +----------v-----------+   +-------------v--------------+
| Cloud Firestore SDK/REST   |   | firebase/functions/  |   | OpenStreetMap Nominatim    |
| (Snapshots, Transactions,  |   | verifyBoardingOtp    |   | (Geocoding & Autocomplete) |
|  firestore.rules, Bearer)  |   | (Server OTP Check)   |   +----------------------------+
+----------------------------+   +----------------------+
```

---

## Implemented Patterns & Trust Boundaries

### 1. Resilience: Circuit Breaker with Canary Probing & Jittered Backoff
- **Implementation:** `CircuitBreaker` (`CLOSED` -> `OPEN` -> `HALF-OPEN`) and `RetryWithBackoff` (Full Jitter) protect Cloud Firestore REST and Nominatim HTTP calls.
- **Strict Failure Semantics:** 4xx client/authorization errors throw `FirestoreHttpException` immediately without retrying or masquerading as successes. Transient 5xx/network outages open the circuit and enqueue offline mutations cleanly.

### 2. Data Integrity: Idempotency Keys & Atomic Seat Transactions
- **Implementation:**
  - `IdempotencyManager` prevents accidental duplicate booking submissions from the same client within a 10-minute window.
  - `RideService.bookSeats` executes an atomic `FirebaseFirestore.runTransaction` when the Firestore SDK is attached, and uses an in-process per-ride async lock plus Firestore REST `documents:commit` with `updateTime` preconditions (`409` conflict guard) on REST paths.
  - Multi-seat or last-seat concurrent races cannot overshoot `availableSeats` below `0`.

### 3. Performance: Multi-Tier Caching & Snapshot Listeners
- **Cache Hierarchy:** L1 in-memory LRU cache (`searchCache`, 3-minute TTL) + L2 durable persistence (`PlatformStorage` on Web and `SharedPreferences` on Android/iOS/Desktop). Every write (`postRide`, `bookSeats`, `updateRideStatus`) clears affected cache entries.
- **Real-Time Sync:** `RideService.ridesStream` and `BookingService.watchBookingsForUser` subscribe to Firestore `.snapshots()` listeners whenever a `FirebaseFirestore` instance is attached, avoiding unnecessary 3-4s collection polling.

### 4. Eventual Consistency: Transactional Offline Outbox (`OutboxSyncCoordinator`)
- **Implementation:** `OfflineOutboxQueue` persists pending writes (`post_ride`, `update_ride_status`, `create_booking`, `cancel_booking`, `update_booking_status`) to Web storage or `SharedPreferences`.
- **Wired Replay:** `OutboxSyncCoordinator` starts during app bootstrap (`lib/main.dart`), hooks `AppLifecycleState.resumed`, and periodically drains the queue in FIFO order by delegating to `RideService.replayMutation` and `BookingService.replayMutation`.

### 5. Security, Access Control & Simulated Modules
- **Rate Limiting:** `RideService.searchRides` enforces `searchRateLimiter.tryAcquire()`, throwing `RateLimitExceededException` when burst tokens (`15`) are exhausted.
- **Scoped Queries & Bearer Auth:** `FirebaseConfig.authHeaders` attaches Firebase ID tokens on REST requests. `BookingService` queries by `passengerId`, `driverId`, or `rideId` rather than pulling all bookings globally, and strips OTP data on driver manifests (`redactedForDriver()`).
- **Server-Isolated OTP Verification:** Shared `bookings/{bookingId}` Firestore documents store neither plaintext `otp` nor `otpHash` so malicious drivers cannot brute-force 4-digit codes offline. `OtpCrypto` (`Random.secure()` + `package:crypto` SHA-256) isolates the digest inside `bookings/{bookingId}/private/boarding` (passenger-only read under `firestore.rules`), while `BookingService.verifyBookingOtpRemote` invokes the [`verifyBoardingOtp`](../firebase/functions/index.js) Cloud Function enforcing server-side 3-attempt lockout and constant-time comparison (`createBookingAtomic` also provides server-authoritative atomic booking creation).
- **Granular Firestore Rules:** `firestore.rules` enforces `resource.data.userId` checks on `sos_alerts` reads, `senderId`/`receiverId` scoping on `chats`, ride-referenced price/`driverId`/seat-bounds validation on booking creation, monotonic seat decrements on `rides`, and field-level state transition limits on booking updates.
- **Simulated Subsystems:** Document KYC, Aadhaar masking, and background check statuses (`TrustVerificationService`), route telemetry simulations, and offline demo fallback accounts run purely as client-side demo modules without government RTO, UIDAI, or police background APIs.

---

## Automated Verification

Verification is automated via GitHub Actions (`.github/workflows/ci.yml`), running `flutter analyze` and `flutter test` across unit, integration, widget, and system-wiring suites (`test/system_wiring_test.dart`, `test/widget_test.dart`).
