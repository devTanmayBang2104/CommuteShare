# CommuteShare

[![Flutter CI](https://github.com/devTanmayBang2104/CommuteShare/actions/workflows/ci.yml/badge.svg)](https://github.com/devTanmayBang2104/CommuteShare/actions/workflows/ci.yml)

A peer-to-peer intercity carpooling and fuel-sharing app built with Flutter and Firebase for regional Indian highway corridors (Mumbai–Pune, Pune–Nashik, Mumbai–Nashik, Pune–Latur).

> **Scope Note:** Driver KYC, background checks (`TrustVerificationService`), and corridor telemetry/FASTag estimates run as simulated client-side modules using local format validation rather than live government or payment APIs.

---

## Features

- **Intercity Ride Search & Route Matching:** Search rides by origin, destination, date, and seat count with weighted route recommendations.
- **OpenStreetMap Geocoding:** Address and landmark autocomplete powered by Nominatim/Photon.
- **Atomic Bookings & Cancellations:** Server-side Firestore transactions reserve seats with exact fare calculation (`createBookingAtomic`) and restore seats on cancellation (`cancelBookingAtomic`).
- **4-Digit Boarding OTP Verification:** Server-issued boarding PINs verified via Cloud Functions with a 3-attempt server lockout and passenger PIN rotation (`reissueBoardingOtp`).
- **Trip Lifecycle & Ratings:** Structured trip flow (`scheduled` -> `ongoing` -> `completed`), live ride status tracking, in-app chat, SOS contacts, and post-trip driver ratings.
- **Highway Stops & Fuel Sharing:** Route-matched food pitstops, EV charging filters, fuel-cost split calculators, and commuter pass tiers.

---

## Architecture Highlights

See [docs/SYSTEM_DESIGN.md](docs/SYSTEM_DESIGN.md) for the full design breakdown.

- **Server-Authoritative Writes (`firebase/functions/index.js`):** Remote bookings, cancellations, and OTP verification execute inside Cloud Functions (`onCall`) transactions. Client writes to `bookings` creation, non-driver `rides` fields, and `bookings/{id}/private/**` OTP secrets are blocked by [`firestore.rules`](firestore.rules).
- **Isolated Boarding OTP Security:** Plaintext OTPs are never written to Firestore. Keyed HMAC digests (`OTP_HMAC_SECRET` via Firebase Secrets) live in `bookings/{id}/private/boarding`, unreadable by drivers, and verification runs exclusively on the server.
- **Offline Outbox Replay (`lib/core/sync/`):** Transient network or 5xx errors queue into `OfflineOutboxQueue` (Web storage / `SharedPreferences`) and replay FIFO via `OutboxSyncCoordinator` on startup, app resume, and every 30s. Client 4xx errors fail immediately via `FirestoreHttpException`.
- **Resilience & Rate Limiting (`lib/core/`):** Token bucket rate limiting on ride searches (`TokenBucketRateLimiter`), 3-state circuit breaker with exponential jitter backoff (`CircuitBreaker`), UUIDv4 client idempotency keys (`IdempotencyManager`), and two-tier L1 LRU + L2 disk caching (`TieredCacheManager`).

---

## Tech Stack

- **Frontend:** Flutter (Dart 3), Material 3, Provider
- **Backend:** Firebase Auth, Cloud Firestore (`.snapshots()` listeners + rules), Cloud Functions v2 (Node 20)
- **Maps & Geocoding:** OpenStreetMap Nominatim / Photon
- **CI:** GitHub Actions (`.github/workflows/ci.yml`) running `flutter analyze`, `flutter test`, and Firebase Emulator rules/functions suites

---

## Getting Started

### Prerequisites
- Flutter SDK (`3.19+`)
- Node.js `20+` and Firebase CLI (for Cloud Functions deployment and emulator tests)

### 1. Run the Flutter App
```bash
git clone https://github.com/devTanmayBang2104/CommuteShare.git
cd CommuteShare
flutter pub get
flutter run -d chrome
```

Optional compile-time flags (`--dart-define`):
- `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_APP_ID` — override Firebase project configuration
- `ENABLE_DEMO_AUTH=true` — enable offline demo accounts when running without live Firebase Auth

### 2. Deploy Rules & Cloud Functions (Blaze Plan)
```bash
cd firebase/functions && npm install && cd ../..
firebase functions:secrets:set OTP_HMAC_SECRET
firebase deploy --only functions,firestore:rules
```

### 3. Run Tests
```bash
# Static analysis & Flutter unit/widget/wiring tests
flutter analyze --no-fatal-infos
flutter test

# Firestore security rules & Cloud Functions emulator tests
OTP_HMAC_SECRET=local-dev-secret npx firebase-tools emulators:exec --project commuteshare-f5297 --only firestore "cd firebase/functions && npm run test:all"
```

---

## License

MIT License
