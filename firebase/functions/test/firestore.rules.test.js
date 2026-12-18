const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');

const PROJECT_ID = 'commuteshare-f5297';

describe('CommuteShare Firestore Security Rules', function () {
  this.timeout(20000);
  let testEnv;

  before(async () => {
    const rules = fs.readFileSync(
      path.resolve(__dirname, '../../../firestore.rules'),
      'utf8'
    );
    testEnv = await initializeTestEnvironment({
      projectId: PROJECT_ID,
      firestore: { rules },
    });
  });

  after(async () => {
    if (testEnv) await testEnv.cleanup();
  });

  beforeEach(async () => {
    await testEnv.clearFirestore();
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      // Ride with 1 seat already booked (availableSeats < totalSeats)
      await db.collection('rides').doc('ride-1').set({
        driverId: 'driver-1',
        pricePerSeat: 450,
        totalSeats: 3,
        availableSeats: 2,
        status: 'scheduled',
      });
      // Ride with zero bookings yet
      await db.collection('rides').doc('ride-empty').set({
        driverId: 'driver-1',
        pricePerSeat: 450,
        totalSeats: 3,
        availableSeats: 3,
        status: 'scheduled',
      });
      await db.collection('bookings').doc('bkg-confirmed').set({
        bookingId: 'bkg-confirmed',
        rideId: 'ride-1',
        driverId: 'driver-1',
        passengerId: 'pax-1',
        totalPrice: 450,
        seatsBooked: 1,
        status: 'confirmed',
      });
      await db.collection('bookings').doc('bkg-boarded').set({
        bookingId: 'bkg-boarded',
        rideId: 'ride-1',
        driverId: 'driver-1',
        passengerId: 'pax-1',
        totalPrice: 450,
        seatsBooked: 1,
        status: 'in_progress',
      });
      await db.collection('bookings').doc('bkg-done').set({
        bookingId: 'bkg-done',
        rideId: 'ride-1',
        driverId: 'driver-1',
        passengerId: 'pax-1',
        totalPrice: 450,
        seatsBooked: 1,
        status: 'completed',
      });
      await db
        .collection('bookings')
        .doc('bkg-confirmed')
        .collection('private')
        .doc('boarding')
        .set({
          passengerId: 'pax-1',
          otpHmac: 'deadbeef',
          otpAttempts: 0,
        });
      await db.collection('sos_alerts').doc('sos-1').set({
        userId: 'pax-1',
        message: 'Help',
      });
      await db.collection('chats').doc('msg-1').set({
        senderId: 'pax-1',
        receiverId: 'driver-1',
        content: 'On my way',
      });
    });
  });

  it('denies client-side booking creation and non-driver ride seat decrements', async () => {
    const paxDb = testEnv.authenticatedContext('pax-1').firestore();
    const attackerDb = testEnv.authenticatedContext('stranger-1').firestore();

    await assertFails(
      paxDb.collection('bookings').doc('bkg-hack').set({
        passengerId: 'pax-1',
        driverId: 'driver-1',
        rideId: 'ride-1',
        totalPrice: 1,
        status: 'confirmed',
      })
    );

    await assertFails(
      attackerDb.collection('rides').doc('ride-1').update({ availableSeats: 0 })
    );
  });

  it('restricts driver ride updates to allowlisted fields and locks price/seats after bookings', async () => {
    const driverDb = testEnv.authenticatedContext('driver-1').firestore();

    // Driver cannot mutate driverId, totalSeats, availableSeats, or pricePerSeat after bookings
    await assertFails(
      driverDb.collection('rides').doc('ride-1').update({ driverId: 'driver-other' })
    );
    await assertFails(
      driverDb.collection('rides').doc('ride-1').update({ availableSeats: 3 })
    );
    await assertFails(
      driverDb.collection('rides').doc('ride-1').update({ totalSeats: 10 })
    );
    await assertFails(
      driverDb.collection('rides').doc('ride-1').update({ pricePerSeat: 9999 })
    );

    // Driver can update price before any seat is booked, and can update status/notes anytime
    await assertSucceeds(
      driverDb.collection('rides').doc('ride-empty').update({ pricePerSeat: 500 })
    );
    await assertSucceeds(
      driverDb.collection('rides').doc('ride-1').update({
        status: 'ongoing',
        notes: 'Leaving in 5 mins',
      })
    );
  });

  it('prevents driver from bypassing OTP or directly cancelling bookings (must use cancelBookingAtomic)', async () => {
    const driverDb = testEnv.authenticatedContext('driver-1').firestore();

    // Confirmed booking cannot jump directly to in_progress, completed, or cancelled from client
    await assertFails(
      driverDb.collection('bookings').doc('bkg-confirmed').update({ status: 'in_progress' })
    );
    await assertFails(
      driverDb.collection('bookings').doc('bkg-confirmed').update({ status: 'completed' })
    );
    await assertFails(
      driverDb.collection('bookings').doc('bkg-confirmed').update({ status: 'cancelled' })
    );

    // Driver can complete an already OTP-boarded (in_progress) trip
    await assertSucceeds(
      driverDb.collection('bookings').doc('bkg-boarded').update({ status: 'completed' })
    );
  });

  it('isolates bookings/{id}/private secrets from drivers and blocks client writes', async () => {
    const paxDb = testEnv.authenticatedContext('pax-1').firestore();
    const driverDb = testEnv.authenticatedContext('driver-1').firestore();

    await assertSucceeds(
      paxDb
        .collection('bookings')
        .doc('bkg-confirmed')
        .collection('private')
        .doc('boarding')
        .get()
    );

    await assertFails(
      driverDb
        .collection('bookings')
        .doc('bkg-confirmed')
        .collection('private')
        .doc('boarding')
        .get()
    );

    await assertFails(
      paxDb
        .collection('bookings')
        .doc('bkg-confirmed')
        .collection('private')
        .doc('boarding')
        .set({ otpAttempts: 0 })
    );
  });

  it('scopes sos_alerts and chats strictly to participants', async () => {
    const paxDb = testEnv.authenticatedContext('pax-1').firestore();
    const driverDb = testEnv.authenticatedContext('driver-1').firestore();
    const strangerDb = testEnv.authenticatedContext('stranger-1').firestore();

    await assertSucceeds(paxDb.collection('sos_alerts').doc('sos-1').get());
    await assertFails(strangerDb.collection('sos_alerts').doc('sos-1').get());

    await assertSucceeds(driverDb.collection('chats').doc('msg-1').get());
    await assertFails(strangerDb.collection('chats').doc('msg-1').get());
  });

  it('restricts passenger booking updates solely to rating completed trips', async () => {
    const paxDb = testEnv.authenticatedContext('pax-1').firestore();

    await assertFails(
      paxDb.collection('bookings').doc('bkg-confirmed').update({ totalPrice: 0 })
    );
    await assertFails(
      paxDb.collection('bookings').doc('bkg-confirmed').update({ status: 'in_progress' })
    );
    await assertFails(
      paxDb.collection('bookings').doc('bkg-confirmed').update({ status: 'cancelled' })
    );
    await assertFails(
      paxDb.collection('bookings').doc('bkg-done').update({ rating: 6 })
    );
    await assertSucceeds(
      paxDb.collection('bookings').doc('bkg-done').update({ rating: 5 })
    );
  });
});
