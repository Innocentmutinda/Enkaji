import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/models/property.dart';
import 'stay_booking.dart';

const String _bookingsStorageKey = 'staywise_bookings_v1';

final AsyncNotifierProvider<BookingController, List<StayBooking>>
    bookingsProvider =
    AsyncNotifierProvider<BookingController, List<StayBooking>>(
  BookingController.new,
);

class BookingController extends AsyncNotifier<List<StayBooking>> {
  @override
  Future<List<StayBooking>> build() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final String? encoded = preferences.getString(_bookingsStorageKey);
    if (encoded == null || encoded.isEmpty) return <StayBooking>[];

    final Object? decoded = jsonDecode(encoded);
    if (decoded is! List<Object?>) {
      throw const FormatException('Saved booking history has an invalid format.');
    }

    return decoded.map((Object? item) {
      if (item is! Map<String, Object?>) {
        throw const FormatException('A saved booking has an invalid format.');
      }
      return StayBooking.fromJson(item);
    }).toList()
      ..sort(
        (StayBooking a, StayBooking b) => b.createdAt.compareTo(a.createdAt),
      );
  }

  Future<StayBooking> createBooking({
    required Property property,
    required DateTime checkIn,
    required DateTime checkOut,
    required int guestCount,
    required String guestName,
    required String guestEmail,
  }) async {
    final DateTime now = DateTime.now();
    final int nights = checkOut.difference(checkIn).inDays;
    if (nights < 1) {
      throw ArgumentError.value(checkOut, 'checkOut', 'Must be after check-in.');
    }
    if (guestCount < 1) {
      throw ArgumentError.value(guestCount, 'guestCount', 'Must be at least one.');
    }

    final double base = property.nightlyRate * nights;
    final double taxes = (base + property.cleaningFee) * property.taxRate;
    final String id = now.microsecondsSinceEpoch.toRadixString(36);
    final StayBooking booking = StayBooking(
      id: id,
      propertyId: property.id,
      confirmationCode: 'SW-${id.toUpperCase()}',
      checkIn: checkIn,
      checkOut: checkOut,
      guestCount: guestCount,
      guestName: guestName.trim(),
      guestEmail: guestEmail.trim(),
      nightlyRate: property.nightlyRate,
      cleaningFee: property.cleaningFee,
      taxes: taxes,
      total: base + property.cleaningFee + taxes,
      createdAt: now,
    );

    final List<StayBooking> updated = <StayBooking>[
      booking,
      ...await _currentBookings(),
    ];
    await _save(updated);
    state = AsyncData<List<StayBooking>>(updated);
    return booking;
  }

  Future<void> cancelBooking(String id) async {
    final List<StayBooking> existing = await _currentBookings();
    final int bookingIndex =
        existing.indexWhere((StayBooking booking) => booking.id == id);
    if (bookingIndex == -1) {
      throw StateError('This booking could not be found.');
    }
    final StayBooking booking = existing[bookingIndex];
    if (!booking.isUpcoming) {
      throw StateError('Only upcoming bookings can be cancelled.');
    }

    final List<StayBooking> updated = List<StayBooking>.of(existing);
    updated[bookingIndex] = booking.copyWith(status: BookingStatus.cancelled);
    await _save(updated);
    state = AsyncData<List<StayBooking>>(updated);
  }

  Future<List<StayBooking>> _currentBookings() async {
    final List<StayBooking>? current = state.value;
    if (current != null) return current;
    return future;
  }

  Future<void> _save(List<StayBooking> bookings) async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(
      bookings.map((StayBooking booking) => booking.toJson()).toList(),
    );
    final bool saved = await preferences.setString(_bookingsStorageKey, encoded);
    if (!saved) {
      throw StateError('Booking history could not be saved on this device.');
    }
  }
}
