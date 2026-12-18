/**
 * Firebase Cloud Functions for server-authoritative CommuteShare workflows:
 *  - createBookingAtomic: atomically decrements seats, computes exact fare,
 *    creates the booking without OTP hashes, and writes private OTP digest.
 *  - verifyBoardingOtp: verifies 4-digit PIN on server with 3-attempt lockout.
 *  - reissueBoardingOtp: lets the passenger unlock & rotate a fresh PIN after failures.
 *
 * Deploy with:
 *   cd firebase/functions && npm install && cd ../.. && firebase deploy --only functions,firestore:rules
 */
const crypto = require('crypto');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const admin = require('firebase-admin');

if (!admin.apps.length) {
  admin.initializeApp();
}

const MAX_OTP_ATTEMPTS = 3;

function hashOtp(bookingId, otp) {
  return crypto
    .createHash('sha256')
    .update(`${bookingId}:${otp}`, 'utf8')
    .digest('hex');
}

function hmacOtp(bookingId, otp, serverSecret) {
  if (!serverSecret) {
    return hashOtp(bookingId, otp);
  }
  return crypto
    .createHmac('sha256', serverSecret)
    .update(`${bookingId}:${otp}`, 'utf8')
    .digest('hex');
}

function constantTimeHexEquals(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length || a.length === 0) {
    return false;
  }
  return crypto.timingSafeEqual(Buffer.from(a, 'utf8'), Buffer.from(b, 'utf8'));
}

/**
 * Atomic server-side booking & seat decrement callable.
 * Computes exact fare (`pricePerSeat * seatsBooked`), decrements `availableSeats`,
 * generates the CSPRNG 4-digit OTP server-side, and stores its digest exclusively
 * in `bookings/{bookingId}/private/boarding`.
 */
exports.createBookingAtomic = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const rideId = String(request.data?.rideId || '').trim();
  const seatsBooked = Number(request.data?.seatsBooked || 1);
  if (!rideId || !Number.isInteger(seatsBooked) || seatsBooked <= 0) {
    throw new HttpsError('invalid-argument', 'Valid rideId and positive seatsBooked required.');
  }

  const db = admin.firestore();
  const rideRef = db.collection('rides').doc(rideId);
  const requestedBookingId = String(request.data?.bookingId || '').trim();
  const bookingId = requestedBookingId || db.collection('bookings').doc().id;
  const bookingRef = db.collection('bookings').doc(bookingId);
  const secretRef = bookingRef.collection('private').doc('boarding');
  const otp = String(crypto.randomInt(1000, 10000));
  const serverSecret = process.env.OTP_HMAC_SECRET || '';
  const nowIso = new Date().toISOString();

  const result = await db.runTransaction(async (tx) => {
    const existingBookingSnap = await tx.get(bookingRef);
    if (existingBookingSnap.exists) {
      const existing = existingBookingSnap.data();
      if (existing.passengerId === request.auth.uid) {
        return {
          bookingId,
          totalPrice: Number(existing.totalPrice || 0),
          status: existing.status || 'confirmed',
          idempotentReplay: true,
        };
      }
      throw new HttpsError('already-exists', 'Booking ID already exists.');
    }

    const rideSnap = await tx.get(rideRef);
    if (!rideSnap.exists) {
      throw new HttpsError('not-found', 'Ride not found.');
    }
    const ride = rideSnap.data();
    if (ride.driverId === request.auth.uid) {
      throw new HttpsError('failed-precondition', 'Drivers cannot book their own ride.');
    }
    if (ride.status !== 'scheduled' || Number(ride.availableSeats || 0) < seatsBooked) {
      throw new HttpsError('failed-precondition', 'Insufficient seats remaining on ride.');
    }

    const exactTotalPrice = Math.round(Number(ride.pricePerSeat || 0) * seatsBooked * 100) / 100;
    const nextAvailableSeats = Number(ride.availableSeats) - seatsBooked;

    tx.update(rideRef, {
      availableSeats: nextAvailableSeats,
      updatedAt: nowIso,
    });
    tx.set(bookingRef, {
      bookingId,
      rideId,
      driverId: ride.driverId,
      passengerId: request.auth.uid,
      passengerName: String(request.data?.passengerName || 'Passenger'),
      passengerPhone: String(request.data?.passengerPhone || ''),
      driverName: ride.driverName || 'Driver',
      originCity: ride.originCity || '',
      destinationCity: ride.destinationCity || '',
      departureTime: ride.departureTime || nowIso,
      seatsBooked,
      totalPrice: exactTotalPrice,
      status: 'confirmed',
      bookedAt: nowIso,
    });
    tx.set(secretRef, {
      passengerId: request.auth.uid,
      otpHmac: hmacOtp(bookingId, otp, serverSecret),
      otpHash: hashOtp(bookingId, otp),
      otpAttempts: 0,
      otpLocked: false,
      createdAt: nowIso,
    });

    return {
      bookingId,
      otp,
      totalPrice: exactTotalPrice,
      seatsRemaining: nextAvailableSeats,
      status: 'confirmed',
    };
  });

  return result;
});

/**
 * Authoritative server-side OTP verification callable.
 * Drivers cannot read `bookings/{bookingId}/private/boarding`; verification and
 * 3-attempt lockout happen atomically inside this transaction.
 */
exports.verifyBoardingOtp = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const bookingId = String(request.data?.bookingId || '').trim();
  const submittedOtp = String(request.data?.otp || '').trim();

  if (!bookingId || !/^\d{4}$/.test(submittedOtp)) {
    throw new HttpsError('invalid-argument', 'Valid bookingId and 4-digit OTP required.');
  }

  const db = admin.firestore();
  const bookingRef = db.collection('bookings').doc(bookingId);
  const secretRef = bookingRef.collection('private').doc('boarding');
  const serverSecret = process.env.OTP_HMAC_SECRET || '';

  return db.runTransaction(async (tx) => {
    const [snap, secretSnap] = await Promise.all([
      tx.get(bookingRef),
      tx.get(secretRef),
    ]);

    if (!snap.exists) {
      throw new HttpsError('not-found', 'Booking not found.');
    }

    const booking = snap.data();
    if (booking.driverId !== request.auth.uid) {
      throw new HttpsError('permission-denied', 'Only the assigned driver can verify OTP.');
    }

    if (booking.status === 'in_progress' || booking.status === 'boarded') {
      return { verified: true, alreadyBoarded: true };
    }
    if (booking.status !== 'confirmed') {
      throw new HttpsError('failed-precondition', 'Booking is not in confirmed state.');
    }

    const secretData = secretSnap.exists ? secretSnap.data() : {};
    const attempts = Number(secretData.otpAttempts ?? booking.otpAttempts ?? 0);
    if (attempts >= MAX_OTP_ATTEMPTS) {
      throw new HttpsError(
        'resource-exhausted',
        'Maximum OTP attempts reached on server. Passenger must re-issue boarding PIN.'
      );
    }

    const serverHmacHash = secretData.otpHmac || '';
    const clientScopedHash = secretData.otpHash || '';
    const submittedCheckHash = serverHmacHash
      ? hmacOtp(bookingId, submittedOtp, serverSecret)
      : hashOtp(bookingId, submittedOtp);
    const expectedHash = serverHmacHash || clientScopedHash;

    const matched = constantTimeHexEquals(expectedHash, submittedCheckHash);

    if (!matched) {
      const nextAttempts = attempts + 1;
      const locked = nextAttempts >= MAX_OTP_ATTEMPTS;
      tx.set(
        secretRef,
        {
          otpAttempts: nextAttempts,
          otpLocked: locked,
          lastOtpAttemptAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
      return {
        verified: false,
        attemptsRemaining: Math.max(0, MAX_OTP_ATTEMPTS - nextAttempts),
        locked,
      };
    }

    tx.update(bookingRef, {
      status: 'in_progress',
      otpVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    if (secretSnap.exists) {
      tx.set(
        secretRef,
        {
          otpAttempts: 0,
          otpLocked: false,
          verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
    }

    return { verified: true, status: 'in_progress' };
  });
});

/**
 * Allows the authenticated passenger of a confirmed booking to rotate/re-issue
 * a fresh 4-digit boarding PIN and clear any server-side lockout counter.
 */
exports.reissueBoardingOtp = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const bookingId = String(request.data?.bookingId || '').trim();
  if (!bookingId) {
    throw new HttpsError('invalid-argument', 'bookingId is required.');
  }

  const db = admin.firestore();
  const bookingRef = db.collection('bookings').doc(bookingId);
  const secretRef = bookingRef.collection('private').doc('boarding');
  const serverSecret = process.env.OTP_HMAC_SECRET || '';
  const newOtp = String(crypto.randomInt(1000, 10000));

  await db.runTransaction(async (tx) => {
    const snap = await tx.get(bookingRef);
    if (!snap.exists) {
      throw new HttpsError('not-found', 'Booking not found.');
    }

    const booking = snap.data();
    if (booking.passengerId !== request.auth.uid) {
      throw new HttpsError(
        'permission-denied',
        'Only the booking passenger can re-issue the boarding PIN.'
      );
    }
    if (booking.status !== 'confirmed') {
      throw new HttpsError(
        'failed-precondition',
        'Boarding PIN can only be re-issued for confirmed bookings.'
      );
    }

    tx.set(
      secretRef,
      {
        passengerId: request.auth.uid,
        otpHmac: hmacOtp(bookingId, newOtp, serverSecret),
        otpHash: hashOtp(bookingId, newOtp),
        otpAttempts: 0,
        otpLocked: false,
        reissuedAt: admin.firestore.FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  });

  return { bookingId, otp: newOtp };
});
