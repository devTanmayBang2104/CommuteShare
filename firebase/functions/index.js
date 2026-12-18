/**
 * Firebase Cloud Functions for server-authoritative CommuteShare workflows:
 *  - createBookingAtomic: atomically decrements seats, computes exact fare,
 *    creates booking, and writes keyed HMAC OTP digest into private subcollection.
 *  - cancelBookingAtomic: atomically cancels booking and restores ride seats.
 *  - verifyBoardingOtp: verifies 4-digit PIN on server with 3-attempt lockout.
 *  - reissueBoardingOtp: lets the passenger unlock & rotate a fresh PIN after failures.
 *
 * Requires secret configuration before deployment:
 *   firebase functions:secrets:set OTP_HMAC_SECRET
 *   firebase deploy --only functions,firestore:rules
 */
const crypto = require('crypto');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const admin = require('firebase-admin');

if (!admin.apps.length) {
  admin.initializeApp();
}

const otpHmacSecret = defineSecret('OTP_HMAC_SECRET');
const MAX_OTP_ATTEMPTS = 3;

function requireOtpHmacSecret() {
  let value = '';
  try {
    value = otpHmacSecret.value() || '';
  } catch (_) {}
  value = value || process.env.OTP_HMAC_SECRET || '';
  if (!value) {
    throw new HttpsError(
      'failed-precondition',
      'Server OTP_HMAC_SECRET is not configured. Refusing insecure OTP digest.'
    );
  }
  return value;
}

function hmacOtp(bookingId, otp, serverSecret) {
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
 * generates the CSPRNG 4-digit OTP server-side, and stores keyed `otpHmac`
 * exclusively in `bookings/{bookingId}/private/boarding`.
 */
exports.createBookingAtomic = onCall(
  { secrets: [otpHmacSecret] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Authentication required.');
    }

    const serverSecret = requireOtpHmacSecret();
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
    const nowIso = new Date().toISOString();

    return db.runTransaction(async (tx) => {
      const existingBookingSnap = await tx.get(bookingRef);
      if (existingBookingSnap.exists) {
        const existing = existingBookingSnap.data();
        if (existing.passengerId === request.auth.uid) {
          // Plaintext OTP is never stored in Firestore; if the caller lost the
          // initial response, they can rotate a fresh PIN via reissueBoardingOtp.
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
  }
);

/**
 * Atomic booking cancellation & seat restoration callable.
 * Allows either the passenger or assigned driver to cancel a confirmed booking
 * while returning `seatsBooked` back to `rides/{rideId}.availableSeats` in one transaction.
 */
exports.cancelBookingAtomic = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const bookingId = String(request.data?.bookingId || '').trim();
  if (!bookingId) {
    throw new HttpsError('invalid-argument', 'bookingId is required.');
  }

  const db = admin.firestore();
  const bookingRef = db.collection('bookings').doc(bookingId);
  const nowIso = new Date().toISOString();

  return db.runTransaction(async (tx) => {
    const snap = await tx.get(bookingRef);
    if (!snap.exists) {
      throw new HttpsError('not-found', 'Booking not found.');
    }

    const booking = snap.data();
    const isParticipant =
      booking.passengerId === request.auth.uid || booking.driverId === request.auth.uid;
    if (!isParticipant) {
      throw new HttpsError('permission-denied', 'Only booking participants may cancel.');
    }

    if (booking.status === 'cancelled') {
      return { bookingId, status: 'cancelled', idempotentReplay: true, seatsRestored: 0 };
    }
    if (booking.status !== 'confirmed') {
      throw new HttpsError(
        'failed-precondition',
        'Only confirmed bookings can be cancelled.'
      );
    }

    const rideRef = db.collection('rides').doc(String(booking.rideId));
    const rideSnap = await tx.get(rideRef);
    const seatsToRestore = Number(booking.seatsBooked || 1);
    let nextAvailableSeats = null;

    tx.update(bookingRef, {
      status: 'cancelled',
      cancelledBy: request.auth.uid,
      updatedAt: nowIso,
    });

    if (rideSnap.exists) {
      const ride = rideSnap.data();
      const totalSeats = Number(ride.totalSeats || seatsToRestore);
      nextAvailableSeats = Math.min(
        totalSeats,
        Number(ride.availableSeats || 0) + seatsToRestore
      );
      tx.update(rideRef, {
        availableSeats: nextAvailableSeats,
        updatedAt: nowIso,
      });
    }

    return {
      bookingId,
      status: 'cancelled',
      seatsRestored: seatsToRestore,
      availableSeats: nextAvailableSeats,
    };
  });
});

/**
 * Authoritative server-side OTP verification callable.
 * Drivers cannot read `bookings/{bookingId}/private/boarding`; verification and
 * 3-attempt lockout happen atomically inside this transaction.
 */
exports.verifyBoardingOtp = onCall(
  { secrets: [otpHmacSecret] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Authentication required.');
    }

    const serverSecret = requireOtpHmacSecret();
    const bookingId = String(request.data?.bookingId || '').trim();
    const submittedOtp = String(request.data?.otp || '').trim();

    if (!bookingId || !/^\d{4}$/.test(submittedOtp)) {
      throw new HttpsError('invalid-argument', 'Valid bookingId and 4-digit OTP required.');
    }

    const db = admin.firestore();
    const bookingRef = db.collection('bookings').doc(bookingId);
    const secretRef = bookingRef.collection('private').doc('boarding');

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
      const attempts = Number(secretData.otpAttempts ?? 0);
      if (attempts >= MAX_OTP_ATTEMPTS) {
        throw new HttpsError(
          'resource-exhausted',
          'Maximum OTP attempts reached on server. Passenger must re-issue boarding PIN.'
        );
      }

      const expectedHmac = secretData.otpHmac || '';
      const submittedHmac = hmacOtp(bookingId, submittedOtp, serverSecret);
      const matched = constantTimeHexEquals(expectedHmac, submittedHmac);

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
      tx.set(
        secretRef,
        {
          otpAttempts: 0,
          otpLocked: false,
          verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      return { verified: true, status: 'in_progress' };
    });
  }
);

/**
 * Allows the authenticated passenger of a confirmed booking to rotate/re-issue
 * a fresh 4-digit boarding PIN and clear any server-side lockout counter.
 */
exports.reissueBoardingOtp = onCall(
  { secrets: [otpHmacSecret] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Authentication required.');
    }

    const serverSecret = requireOtpHmacSecret();
    const bookingId = String(request.data?.bookingId || '').trim();
    if (!bookingId) {
      throw new HttpsError('invalid-argument', 'bookingId is required.');
    }

    const db = admin.firestore();
    const bookingRef = db.collection('bookings').doc(bookingId);
    const secretRef = bookingRef.collection('private').doc('boarding');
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
          otpAttempts: 0,
          otpLocked: false,
          reissuedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
    });

    return { bookingId, otp: newOtp };
  }
);
