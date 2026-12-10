import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/models/chat_message_model.dart';
import 'package:commute_share/models/safety_models.dart';
import 'package:commute_share/models/ride_model.dart';
import 'package:commute_share/models/booking_model.dart';
import 'package:commute_share/services/chat_service.dart';
import 'package:commute_share/services/fare_split_service.dart';
import 'package:commute_share/services/sos_service.dart';
import 'package:commute_share/services/analytics_service.dart';
import 'package:commute_share/services/route_matching_service.dart';

void main() {
  group('1. Feature 1: In-App Chat Messaging Subsystem Tests', () {
    test('ChatMessageModel serialization and deserialization integrity', () {
      final now = DateTime.now();
      final msg = ChatMessageModel(
        messageId: 'msg_001',
        chatRoomId: 'room_mumbai_pune',
        senderId: 'driver_01',
        senderName: 'Tanmay Bange',
        receiverId: 'passenger_01',
        receiverName: 'Rahul Sharma',
        content: 'I will be at Dadar TT circle in 5 minutes.',
        messageType: 'text',
        sentAt: now,
        isRead: false,
      );

      final map = msg.toMap();
      expect(map['messageId'], 'msg_001');
      expect(map['chatRoomId'], 'room_mumbai_pune');
      expect(map['senderName'], 'Tanmay Bange');
      expect(map['isRead'], false);

      final reconstructed = ChatMessageModel.fromMap(map);
      expect(reconstructed.messageId, msg.messageId);
      expect(reconstructed.content, msg.content);
      expect(reconstructed.senderId, msg.senderId);
      expect(reconstructed.receiverId, msg.receiverId);
    });

    test('ChatService generates deterministic sorted room IDs for any user pair', () {
      final chatService = ChatService();
      final room1 = chatService.generateChatRoomId('ride_101', 'user_A', 'user_B');
      final room2 = chatService.generateChatRoomId('ride_101', 'user_B', 'user_A');
      expect(room1, room2);
      expect(room1, 'ride_101_user_A_user_B');
    });

    test('ChatService send, cache retrieval, unread count and read receipts', () async {
      final chatService = ChatService();
      final roomId = 'room_test_${DateTime.now().millisecondsSinceEpoch}';

      final msg1 = await chatService.sendMessage(
        chatRoomId: roomId,
        senderId: 'p1',
        senderName: 'Passenger 1',
        receiverId: 'd1',
        receiverName: 'Driver 1',
        content: 'Hello driver!',
      );

      expect(msg1.content, 'Hello driver!');
      expect(chatService.getUnreadCount(roomId, 'd1'), 1);
      expect(chatService.getUnreadCount(roomId, 'p1'), 0);

      chatService.markAsRead(roomId, 'd1');
      expect(chatService.getUnreadCount(roomId, 'd1'), 0);
    });
  });

  group('2. Feature 2: Smart Fare Splitting & Payment Ledger Tests', () {
    test('FareSplitModel serialization and status mutations', () {
      final split = FareSplitModel(
        splitId: 'split_001',
        rideId: 'ride_100',
        payerId: 'p1',
        payerName: 'Rahul Sharma',
        receiverId: 'd1',
        receiverName: 'Tanmay Bange',
        amount: 250.0,
        baseFare: 200.0,
        distanceSurcharge: 25.0,
        peakHourMultiplier: 1.25,
        seatsBooked: 1,
        createdAt: DateTime.now(),
      );

      final map = split.toMap();
      expect(map['splitId'], 'split_001');
      expect(map['amount'], 250.0);
      expect(map['status'], 'pending');

      final settled = split.copyWith(status: 'settled', settledAt: DateTime.now());
      expect(settled.status, 'settled');
      expect(settled.settledAt, isNotNull);
    });

    test('FareSplitService.calculateSmartFare calculates accurate distance, surge, and CO2 offset', () {
      final ride = RideModel(
        rideId: 'ride_calc_test',
        driverId: 'd1',
        driverName: 'Tanmay Bange',
        driverPhone: '+91 9876543210',
        carModel: 'Honda City',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        pickupPoint: 'Dadar TT Circle, Mumbai',
        dropPoint: 'Wakad Bridge, Pune',
        pickupLat: 19.0178,
        pickupLon: 72.8478,
        dropLat: 18.5987,
        dropLon: 73.7634,
        departureTime: DateTime(2026, 11, 23, 8, 30), // Monday 8:30 AM (Peak Hour)
        totalSeats: 4,
        availableSeats: 3,
        pricePerSeat: 250.0,
        createdAt: DateTime.now(),
      );

      final breakdown = FareSplitService.calculateSmartFare(ride: ride, seatsRequested: 2);
      expect(breakdown.distanceKm, greaterThan(100.0));
      expect(breakdown.peakHourMultiplier, 1.25); // Peak hour surge
      expect(breakdown.co2SavedGrams, greaterThan(5000.0)); // >5 kg CO2 avoided
      expect(breakdown.moneySavedVsSolo, greaterThan(0));
    });

    test('FareSplitService records split and computes net ledger balances correctly', () async {
      final fareService = FareSplitService();
      final booking = BookingModel(
        bookingId: 'b_ledger_test',
        rideId: 'r_ledger_test',
        driverId: 'drv_test',
        passengerId: 'psg_test',
        passengerName: 'Passenger X',
        passengerPhone: '+91 9999999999',
        driverName: 'Driver Y',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now().add(const Duration(hours: 3)),
        seatsBooked: 2,
        totalPrice: 500.0,
        bookedAt: DateTime.now(),
      );

      final breakdown = FareBreakdown(
        distanceKm: 120.0,
        baseFare: 400.0,
        distanceSurcharge: 20.0,
        peakHourMultiplier: 1.0,
        perSeatFare: 250.0,
        totalFare: 500.0,
        seatsBooked: 2,
        co2SavedGrams: 9000.0,
        moneySavedVsSolo: 400.0,
        driverSetPrice: 500.0,
      );

      final split = fareService.createFareSplit(
        rideId: 'r_ledger_test',
        booking: booking,
        breakdown: breakdown,
      );

      expect(split.amount, 500.0);
      final ledgerPassenger = fareService.getLedgerForUser('psg_test');
      expect(ledgerPassenger.totalOwed, 500.0);

      await fareService.settleFareSplit(split.splitId);
      final updatedLedger = fareService.getLedgerForUser('psg_test');
      expect(updatedLedger.totalSettled, 500.0);
      expect(updatedLedger.totalOwed, 0.0);
    });
  });

  group('3. Feature 3: SOS Emergency Safety System Tests', () {
    test('EmergencyContactModel serialization and contact operations', () async {
      final sos = SosService();
      final contact = await sos.addEmergencyContact(
        userId: 'user_guardian_test',
        name: 'Parent Guardian',
        phone: '+91 9876543210',
        relationship: 'Parent',
      );

      expect(contact.name, 'Parent Guardian');
      expect(contact.relationship, 'Parent');

      final contacts = sos.getContactsForUser('user_guardian_test');
      expect(contacts.any((c) => c.contactId == contact.contactId), isTrue);

      sos.removeEmergencyContact(contact.contactId);
      final remaining = sos.getContactsForUser('user_guardian_test');
      expect(remaining.any((c) => c.contactId == contact.contactId), isFalse);
    });

    test('SosService triggers alert with live coordinates and resolves cleanly', () async {
      final sos = SosService();
      final alert = await sos.triggerSos(
        userId: 'victim_user',
        userName: 'Rahul Sharma',
        rideId: 'ride_sos_99',
        latitude: 18.7500,
        longitude: 73.4000,
        alertType: 'sos',
        description: 'Highway breakdown on Expressway',
      );

      expect(alert.status, 'active');
      expect(sos.activeAlert, isNotNull);
      expect(sos.activeAlert?.alertId, alert.alertId);
      expect(sos.activeAlert?.latitude, 18.7500);

      await sos.resolveSos(alert.alertId);
      expect(sos.activeAlert, isNull);
    });
  });

  group('4. Feature 4: Ride & Carbon Analytics Dashboard Tests', () {
    test('AnalyticsService computes driver earnings and passenger savings accurately', () {
      final testRide = RideModel(
        rideId: 'ride_analytics_1',
        driverId: 'drv_analytics',
        driverName: 'Tanmay Bange',
        driverPhone: '+91 9876543210',
        carModel: 'Honda City',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        pickupPoint: 'Dadar, Mumbai',
        dropPoint: 'Wakad, Pune',
        pickupLat: 19.0178,
        pickupLon: 72.8478,
        dropLat: 18.5987,
        dropLon: 73.7634,
        departureTime: DateTime.now().subtract(const Duration(days: 2)),
        totalSeats: 4,
        availableSeats: 1, // 3 passengers served
        pricePerSeat: 250.0,
        status: 'completed',
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
      );

      final driverAnalytics = AnalyticsService.calculateAnalytics(
        rides: [testRide],
        bookings: [],
        userId: 'drv_analytics',
        isDriver: true,
      );

      expect(driverAnalytics.completedTrips, 1);
      expect(driverAnalytics.totalPassengersServed, 3);
      expect(driverAnalytics.totalEarnings, 750.0); // 3 * 250
      expect(driverAnalytics.totalCo2SavedKg, greaterThan(5.0));
      expect(driverAnalytics.treesEquivalent, greaterThan(0));

      final testBooking = BookingModel(
        bookingId: 'b_analytics_1',
        rideId: 'ride_analytics_1',
        driverId: 'drv_analytics',
        passengerId: 'psg_analytics',
        passengerName: 'Rahul Sharma',
        passengerPhone: '+91 9123456780',
        driverName: 'Tanmay Bange',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now().subtract(const Duration(days: 2)),
        seatsBooked: 1,
        totalPrice: 250.0,
        status: 'completed',
        bookedAt: DateTime.now().subtract(const Duration(days: 3)),
      );

      final passengerAnalytics = AnalyticsService.calculateAnalytics(
        rides: [testRide],
        bookings: [testBooking],
        userId: 'psg_analytics',
        isDriver: false,
      );

      expect(passengerAnalytics.completedTrips, 1);
      expect(passengerAnalytics.totalMoneySaved, greaterThan(100.0));
      expect(passengerAnalytics.totalCo2SavedKg, greaterThan(3.0));
    });
  });

  group('5. Feature 5: Smart Route Matching & AI Recommendations Tests', () {
    test('RouteMatchingService scores matching corridors and detects recurring patterns', () {
      final ride1 = RideModel(
        rideId: 'rec_ride_1',
        driverId: 'drv_1',
        driverName: 'Driver One',
        driverPhone: '+91 9876543210',
        carModel: 'Swift',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        pickupPoint: 'Dadar, Mumbai',
        dropPoint: 'Wakad, Pune',
        pickupLat: 19.0178,
        pickupLon: 72.8478,
        dropLat: 18.5987,
        dropLon: 73.7634,
        departureTime: DateTime.now().add(const Duration(hours: 4)),
        totalSeats: 3,
        availableSeats: 2,
        pricePerSeat: 200.0,
        createdAt: DateTime.now(),
      );

      final ride2 = RideModel(
        rideId: 'rec_ride_2',
        driverId: 'drv_2',
        driverName: 'Driver Two',
        driverPhone: '+91 9876543210',
        carModel: 'Ertiga',
        originCity: 'Nagpur',
        destinationCity: 'Amravati',
        pickupPoint: 'Sitabuldi, Nagpur',
        dropPoint: 'Rajkamal Chowk, Amravati',
        pickupLat: 21.1458,
        pickupLon: 79.0882,
        dropLat: 20.9374,
        dropLon: 77.7796,
        departureTime: DateTime.now().add(const Duration(hours: 6)),
        totalSeats: 4,
        availableSeats: 3,
        pricePerSeat: 300.0,
        createdAt: DateTime.now(),
      );

      // User has 2 past bookings on Mumbai → Pune
      final pastBookings = [
        BookingModel(
          bookingId: 'b_past_1',
          rideId: 'past_r1',
          driverId: 'd_old',
          passengerId: 'p_commuter',
          passengerName: 'Daily Commuter',
          passengerPhone: '+91 9123456780',
          driverName: 'Driver Old',
          originCity: 'Mumbai',
          destinationCity: 'Pune',
          departureTime: DateTime.now().subtract(const Duration(days: 4)),
          seatsBooked: 1,
          totalPrice: 200.0,
          status: 'completed',
          bookedAt: DateTime.now().subtract(const Duration(days: 5)),
        ),
        BookingModel(
          bookingId: 'b_past_2',
          rideId: 'past_r2',
          driverId: 'd_old',
          passengerId: 'p_commuter',
          passengerName: 'Daily Commuter',
          passengerPhone: '+91 9123456780',
          driverName: 'Driver Old',
          originCity: 'Mumbai',
          destinationCity: 'Pune',
          departureTime: DateTime.now().subtract(const Duration(days: 2)),
          seatsBooked: 1,
          totalPrice: 200.0,
          status: 'completed',
          bookedAt: DateTime.now().subtract(const Duration(days: 3)),
        ),
      ];

      final recommendations = RouteMatchingService.getRecommendations(
        availableRides: [ride1, ride2],
        userBookings: pastBookings,
        userId: 'p_commuter',
      );

      expect(recommendations, isNotEmpty);
      expect(recommendations.first.ride.rideId, 'rec_ride_1');
      expect(recommendations.first.isRecurringRoute, isTrue);
      expect(recommendations.first.relevanceScore, greaterThan(50.0));

      final patterns = RouteMatchingService.detectRecurringPatterns(pastBookings);
      expect(patterns.length, 1);
      expect(patterns.first.route, 'Mumbai→Pune');
      expect(patterns.first.frequency, 2);
    });
  });
}
