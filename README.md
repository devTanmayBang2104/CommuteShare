# CommuteShare 🚗💨

A cross-platform carpooling and fuel-sharing application built with Flutter. Designed for intercity and daily regional commuting with OpenStreetMap geocoding, zero-knowledge OTP ride verification, and real-time Firestore synchronization.

---

## 🌟 Features

- **Search & Route Matching:** Query carpools by origin, destination, landmark, and date. Includes quick-select for high-traffic commuter routes.
- **OpenStreetMap & Nominatim Geocoding:** Live landmark and address autocompletion without proprietary API lock-in.
- **Zero-Knowledge OTP Verification:** Passengers receive a secure 4-digit boarding OTP upon booking. Drivers verify passenger presence upon physical meetup before starting the trip.
- **Real-Time Data Sync:** Instant updates across driver manifests and passenger seat availability using Google Cloud Firestore REST and polling.
- **Trip Lifecycle Management:** Complete state progression from `scheduled` ➔ `ongoing` ➔ `completed`, with post-trip rating and review support.

---

## 🏗️ Architecture & Tech Stack

- **Framework:** Flutter (Web & Android)
- **State Management:** Provider
- **Backend / Database:** Google Cloud Firestore (REST API & Realtime SDK)
- **Authentication:** Firebase Auth
- **Geocoding:** OpenStreetMap Nominatim API

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (v3.19.0+)
- Google Chrome (for web) or Android Studio

### Installation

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

## 🧪 Testing

Run the automated test suite:
```bash
flutter test
```
