const assert = require('assert');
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
      await db.collection('rides').doc('ride-1').set({
        driverId: 'driver-1',
        pricePerSeat: 450,
        totalSeats: 3,
        availableSeats: 2,
        status: 'scheduled',
      });
      await db.collection('bookings').doc('bkg-1').set({
        bookingId: 'bkg-1',
        rideId: 'ride-1',
        driverId: 'driver-1',
        passengerId: 'pax-1',
        totalPrice: 450,
        seatsBooked: 1,
        status: 'confirmed',
      });
      await db
        .collection('bookings')
        .doc('bkg-1')
        .collection('private')
        .doc('boarding')
        .set({
          passengerId: 'pax-1',
          otpHash: 'deadbeef',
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

  it('isolates bookings/{id}/private secrets from drivers and strangers', async () => {
    const paxDb = testEnv.authenticatedContext('pax-1').firestore();
    const driverDb = testEnv.authenticatedContext('driver-1').firestore();

    await assertSucceeds(
      paxDb
        .collection('bookings')
        .doc('bkg-1')
        .collection('private')
        .doc('boarding')
        .get()
    );

    await assertFails(
      driverDb
        .collection('bookings')
        .doc('bkg-1')
        .collection('private')
        .doc('boarding')
        .get()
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

  it('restricts passenger booking updates to confirmed->cancelled only', async () => {
    const paxDb = testEnv.authenticatedContext('pax-1').firestore();

    await assertFails(
      paxDb.collection('bookings').doc('bkg-1').update({ totalPrice: 0 })
    );
    await assertFails(
      paxDb.collection('bookings').doc('bkg-1').update({ status: 'in_progress' })
    );
    await assertSucceeds(
      paxDb.collection('bookings').doc('bkg-1').update({ status: 'cancelled' })
    );
  });
});
