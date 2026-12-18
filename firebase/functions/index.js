/**
 * Firebase Cloud Functions for server-side authoritative boarding OTP
 * verification and atomic seat booking.
 *
 * Reads private OTP digests from `bookings/{bookingId}/private/boarding`
 * (never readable by drivers), enforces server-side 3-attempt lockout,
 * and uses constant-time digest comparison.
 *
 * Deploy with:
 *   cd firebase/functions && npm install && firebase deploy --only functions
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
 * Authoritative server-side OTP verification callable.
 * Neither plaintext OTP nor otpHash is readable by drivers in Firestore;
 * only this Cloud Function inspects `bookings/{bookingId}/private/boarding`.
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

    const secretData = secretSnap.exists ? secretSnap.data() : {};
    const attempts = Number(secretData.otpAttempts ?? booking.otpAttempts ?? 0);
    if (attempts >= MAX_OTP_ATTEMPTS) {
      throw new HttpsError(
        'resource-exhausted',
        'Maximum OTP attempts reached on server. Re-issue boarding PIN.'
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
 * Atomic server-side booking & seat decrement callable.
 * Generates the CSPRNG 4-digit OTP + server-salted HMAC digest inside the transaction
 * so only the passenger receives the OTP and the driver never sees OTP hashes.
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
  const bookingId = db.collection('bookings').doc().id;
  const bookingRef = db.collection('bookings').doc(bookingId);
  const secretRef = bookingRef.collection('private').doc('boarding');
  const otp = String(crypto.randomInt(1000, 10000));
  const serverSecret = process.env.OTP_HMAC_SECRET || '';
  const nowIso = new Date().toISOString();

  await db.runTransaction(async (tx) => {
    const rideSnap = await tx.get(rideRef);
    if (!rideSnap.exists) {
      throw new HttpsError('not-found', 'Ride not found.');
    }
    const ride = rideSnap.data();
    if (ride.status !== 'scheduled' || Number(ride.availableSeats || 0) < seatsBooked) {
      throw new HttpsError('failed-precondition', 'Insufficient seats remaining on ride.');
    }

    const totalPrice = Number(ride.pricePerSeat || 0) * seatsBooked;
    tx.update(rideRef, {
      availableSeats: ride.availableSeats - seatsBooked,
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
      totalPrice,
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
  });

  return { bookingId, otp };
});
