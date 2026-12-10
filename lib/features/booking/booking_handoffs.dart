import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../../shared/models/property.dart';

enum BookingHandoffChannel {
  hostWhatsApp,
  hostCall,
  affiliate;

  String get databaseValue => switch (this) {
    BookingHandoffChannel.hostWhatsApp => 'host_whatsapp',
    BookingHandoffChannel.hostCall => 'host_call',
    BookingHandoffChannel.affiliate => 'affiliate',
  };
}

class BookingHandoff {
  const BookingHandoff({
    required this.id,
    required this.propertyId,
    required this.propertyTitle,
    required this.channel,
    required this.checkIn,
    required this.checkOut,
    required this.guestCount,
    required this.estimatedTotal,
    required this.createdAt,
    this.confirmationCode,
    this.confirmedAt,
  });

  final String id;
  final String propertyId;
  final String propertyTitle;
  final BookingHandoffChannel channel;
  final DateTime checkIn;
  final DateTime checkOut;
  final int guestCount;
  final double estimatedTotal;
  final DateTime createdAt;
  final String? confirmationCode;
  final DateTime? confirmedAt;

  int get nights => checkOut.difference(checkIn).inDays;
  bool get isConfirmed => confirmationCode != null;

  factory BookingHandoff.fromJson(Map<String, dynamic> row) {
    final Map<String, dynamic> property =
        row['properties'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final Object? rawConfirmation = row['host_confirmed_bookings'];
    final Map<String, dynamic>? confirmation = switch (rawConfirmation) {
      final Map<String, dynamic> value => value,
      final List<dynamic> values when values.isNotEmpty =>
        values.first as Map<String, dynamic>,
      _ => null,
    };
    final String channel = row['channel'] as String;
    return BookingHandoff(
      id: row['id'] as String,
      propertyId: row['property_id'] as String,
      propertyTitle: property['title'] as String? ?? 'Stay listing',
      channel: switch (channel) {
        'host_whatsapp' => BookingHandoffChannel.hostWhatsApp,
        'host_call' => BookingHandoffChannel.hostCall,
        'affiliate' => BookingHandoffChannel.affiliate,
        _ => throw FormatException('Unknown booking handoff channel: $channel'),
      },
      checkIn: DateTime.parse(row['check_in'] as String),
      checkOut: DateTime.parse(row['check_out'] as String),
      guestCount: row['guest_count'] as int,
      estimatedTotal: (row['estimated_total'] as num).toDouble(),
      createdAt: DateTime.parse(row['created_at'] as String),
      confirmationCode: confirmation?['confirmation_code'] as String?,
      confirmedAt: confirmation == null
          ? null
          : DateTime.parse(confirmation['confirmed_at'] as String),
    );
  }
}

final FutureProvider<List<BookingHandoff>> bookingHandoffsProvider =
    FutureProvider<List<BookingHandoff>>((Ref ref) async {
      ref.watch(supabaseAuthStateProvider);
      final SupabaseClient client = Supabase.instance.client;
      final User? user = client.auth.currentUser;
      if (user == null) return <BookingHandoff>[];
      final List<Map<String, dynamic>> rows = await client
          .from('booking_handoffs')
          .select(
            '*, properties(title), '
            'host_confirmed_bookings(confirmation_code, confirmed_at)',
          )
          .eq('guest_id', user.id)
          .order('created_at', ascending: false);
      return rows.map(BookingHandoff.fromJson).toList(growable: false);
    });

final FutureProvider<List<BookingHandoff>> hostInquiriesProvider =
    FutureProvider<List<BookingHandoff>>((Ref ref) async {
      ref.watch(supabaseAuthStateProvider);
      final SupabaseClient client = Supabase.instance.client;
      final User? user = client.auth.currentUser;
      if (user == null) return <BookingHandoff>[];

      final List<Map<String, dynamic>> listings = await client
          .from('properties')
          .select('id')
          .eq('owner_id', user.id);
      final List<String> propertyIds = listings
          .map((Map<String, dynamic> row) => row['id'] as String)
          .toList(growable: false);
      if (propertyIds.isEmpty) return <BookingHandoff>[];

      final List<Map<String, dynamic>> rows = await client
          .from('booking_handoffs')
          .select(
            '*, properties(title), '
            'host_confirmed_bookings(confirmation_code, confirmed_at)',
          )
          .inFilter('property_id', propertyIds)
          .order('created_at', ascending: false);
      return rows.map(BookingHandoff.fromJson).toList(growable: false);
    });

final FutureProvider<bool> listingModeratorProvider = FutureProvider<bool>((
  Ref ref,
) async {
  ref.watch(supabaseAuthStateProvider);
  final SupabaseClient client = Supabase.instance.client;
  if (client.auth.currentUser == null) return false;
  final bool? isModerator = await client.rpc('is_listing_moderator') as bool?;
  return isModerator ?? false;
});

Future<void> recordBookingHandoff({
  required Property property,
  required BookingHandoffChannel channel,
  required DateTime checkIn,
  required DateTime checkOut,
  required int guestCount,
}) async {
  final SupabaseClient client = Supabase.instance.client;
  final User? user = client.auth.currentUser;
  if (user == null) {
    throw StateError('Sign in to save this booking handoff to your activity.');
  }
  await client.rpc(
    'create_booking_handoff',
    params: <String, Object>{
      'p_property_id': property.id,
      'p_channel': channel.databaseValue,
      'p_check_in': _dateOnly(checkIn),
      'p_check_out': _dateOnly(checkOut),
      'p_guest_count': guestCount,
    },
  );
}

String _dateOnly(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';
