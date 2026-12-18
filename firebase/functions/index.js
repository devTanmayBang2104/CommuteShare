/**
 * Firebase Cloud Functions blueprint for server-side authoritative boarding OTP
 * verification and atomic seat booking.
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

function constantTimeHexEquals(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) {
    return false;
  }
  return crypto.timingSafeEqual(Buffer.from(a, 'utf8'), Buffer.from(b, 'utf8'));
}

/**
 * Server-side OTP verification callable.
 * Enforces driver authorization, 3-attempt server-side lockout, and
 * constant-time SHA-256 verification without exposing plaintext OTPs to clients.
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

  return db.runTransaction(async (tx) => {
    const snap = await tx.get(bookingRef);
    if (!snap.exists) {
      throw new HttpsError('not-found', 'Booking not found.');
    }

    const booking = snap.data();
    if (booking.driverId !== request.auth.uid) {
      throw new HttpsError('permission-denied', 'Only the assigned driver can verify OTP.');
    }

    if (booking.status === 'boarded') {
      return { verified: true, alreadyBoarded: true };
    }

    const attempts = Number(booking.otpAttempts || 0);
    if (attempts >= MAX_OTP_ATTEMPTS) {
      throw new HttpsError(
        'resource-exhausted',
        'Maximum OTP attempts reached on server. Re-issue boarding PIN.'
      );
    }

    const expectedHash = booking.otpHash || hashOtp(bookingId, String(booking.boardingOtp || ''));
    const submittedHash = hashOtp(bookingId, submittedOtp);
    const matched = constantTimeHexEquals(expectedHash, submittedHash);

    if (!matched) {
      const nextAttempts = attempts + 1;
      tx.update(bookingRef, {
        otpAttempts: nextAttempts,
        otpLocked: nextAttempts >= MAX_OTP_ATTEMPTS,
        lastOtpAttemptAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return {
        verified: false,
        attemptsRemaining: Math.max(0, MAX_OTP_ATTEMPTS - nextAttempts),
        locked: nextAttempts >= MAX_OTP_ATTEMPTS,
      };
    }

    tx.update(bookingRef, {
      status: 'boarded',
      otpVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
      otpAttempts: 0,
      otpLocked: false,
    });

    return { verified: true, status: 'boarded' };
  });
});
