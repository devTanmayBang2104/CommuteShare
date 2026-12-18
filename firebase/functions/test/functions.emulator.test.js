const assert = require('assert');
const admin = require('firebase-admin');

// Ensure FIRESTORE_EMULATOR_HOST is set (via `firebase emulators:exec --only firestore`).
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error(
    'FIRESTORE_EMULATOR_HOST is not set. Run via: firebase emulators:exec --only firestore "npm run test:functions"'
  );
}
process.env.OTP_HMAC_SECRET =
  process.env.OTP_HMAC_SECRET || 'emulator-test-hmac-secret-key';

const {
  createBookingAtomic,
  cancelBookingAtomic,
  verifyBoardingOtp,
  reissueBoardingOtp,
} = require('../index');

const db = admin.firestore();

describe('CommuteShare Cloud Functions End-to-End (Firestore Emulator)', function () {
  this.timeout(25000);

  beforeEach(async () => {
    // Clear rides and bookings collections in the emulator
    for (const col of ['rides', 'bookings']) {
      const snap = await db.collection(col).get();
      for (const doc of snap.docs) {
        if (col === 'bookings') {
          const priv = await doc.ref.collection('private').get();
          for (const p of priv.docs) await p.ref.delete();
        }
        await doc.ref.delete();
      }
    }
  });

  it('executes full lifecycle: book -> cancel & restore seats -> re-book -> 3-fail lock -> reissue -> verify', async () => {
    await db.collection('rides').doc('ride-life').set({
      driverId: 'driver-1',
      driverName: 'Tanmay Bange',
      originCity: 'Mumbai',
      destinationCity: 'Pune',
      departureTime: new Date(Date.now() + 3600 * 1000).toISOString(),
      pricePerSeat: 450,
      totalSeats: 3,
      availableSeats: 2,
      status: 'scheduled',
    });

    // 1. Atomic booking creates booking, computes exact fare, & decrements seats
    const booked = await createBookingAtomic.run({
      data: {
        rideId: 'ride-life',
        seatsBooked: 1,
        passengerName: 'Rahul Sharma',
        passengerPhone: '+91 9123456780',
      },
      auth: { uid: 'pax-1' },
    });

    assert.strictEqual(booked.status, 'confirmed');
    assert.strictEqual(booked.totalPrice, 450);
    assert.strictEqual(booked.seatsRemaining, 1);
    assert.ok(/^\d{4}$/.test(booked.otp));

    // Shared doc must NOT expose plaintext OTP or hashes
    const sharedSnap = await db.collection('bookings').doc(booked.bookingId).get();
    assert.strictEqual(sharedSnap.data().otp, undefined);
    assert.strictEqual(sharedSnap.data().otpHash, undefined);
    assert.strictEqual(sharedSnap.data().otpHmac, undefined);

    const rideAfterBook = await db.collection('rides').doc('ride-life').get();
    assert.strictEqual(rideAfterBook.data().availableSeats, 1);

    // 2. Atomic cancellation marks cancelled & restores seat back to 2
    const cancelled = await cancelBookingAtomic.run({
      data: { bookingId: booked.bookingId },
      auth: { uid: 'pax-1' },
    });
    assert.strictEqual(cancelled.status, 'cancelled');
    assert.strictEqual(cancelled.seatsRestored, 1);
    assert.strictEqual(cancelled.availableSeats, 2);

    const rideAfterCancel = await db.collection('rides').doc('ride-life').get();
    assert.strictEqual(rideAfterCancel.data().availableSeats, 2);

    // 3. Re-book for OTP verification & lockout flow
    const rebooked = await createBookingAtomic.run({
      data: { rideId: 'ride-life', seatsBooked: 1, passengerName: 'Rahul Sharma' },
      auth: { uid: 'pax-1' },
    });
    assert.strictEqual(rebooked.seatsRemaining, 1);

    // 4. Three wrong guesses by driver trigger server-side lockout
    const wrongOtp = rebooked.otp === '1111' ? '2222' : '1111';
    for (let i = 1; i <= 3; i++) {
      const res = await verifyBoardingOtp.run({
        data: { bookingId: rebooked.bookingId, otp: wrongOtp },
        auth: { uid: 'driver-1' },
      });
      assert.strictEqual(res.verified, false);
      assert.strictEqual(res.locked, i === 3);
    }

    await assert.rejects(
      () =>
        verifyBoardingOtp.run({
          data: { bookingId: rebooked.bookingId, otp: rebooked.otp },
          auth: { uid: 'driver-1' },
        }),
      (err) => err && err.code === 'resource-exhausted'
    );

    // 5. Passenger re-issues PIN -> clears server lockout -> driver verifies & boards
    const reissued = await reissueBoardingOtp.run({
      data: { bookingId: rebooked.bookingId },
      auth: { uid: 'pax-1' },
    });
    assert.ok(/^\d{4}$/.test(reissued.otp));

    const verified = await verifyBoardingOtp.run({
      data: { bookingId: rebooked.bookingId, otp: reissued.otp },
      auth: { uid: 'driver-1' },
    });
    assert.strictEqual(verified.verified, true);
    assert.strictEqual(verified.status, 'in_progress');
  });

  it('prevents double-booking on concurrent last-seat requests in Firestore transactions', async () => {
    await db.collection('rides').doc('ride-last-seat').set({
      driverId: 'driver-1',
      driverName: 'Tanmay Bange',
      originCity: 'Pune',
      destinationCity: 'Nashik',
      departureTime: new Date(Date.now() + 7200 * 1000).toISOString(),
      pricePerSeat: 550,
      totalSeats: 2,
      availableSeats: 1,
      status: 'scheduled',
    });

    const results = await Promise.allSettled([
      createBookingAtomic.run({
        data: { rideId: 'ride-last-seat', seatsBooked: 1, passengerName: 'Pax A' },
        auth: { uid: 'pax-a' },
      }),
      createBookingAtomic.run({
        data: { rideId: 'ride-last-seat', seatsBooked: 1, passengerName: 'Pax B' },
        auth: { uid: 'pax-b' },
      }),
    ]);

    const fulfilled = results.filter((r) => r.status === 'fulfilled');
    const rejected = results.filter((r) => r.status === 'rejected');

    assert.strictEqual(fulfilled.length, 1);
    assert.strictEqual(rejected.length, 1);
    assert.strictEqual(rejected[0].reason.code, 'failed-precondition');

    const rideAfter = await db.collection('rides').doc('ride-last-seat').get();
    assert.strictEqual(rideAfter.data().availableSeats, 0);
  });
});
