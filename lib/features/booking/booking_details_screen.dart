import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';
import '../../shared/repositories/property_repository.dart';
import '../../shared/widgets/directions_button.dart';
import '../../shared/widgets/shimmer_placeholder.dart';
import 'booking_state.dart';
import 'stay_booking.dart';

class BookingSuccessScreen extends ConsumerWidget {
  const BookingSuccessScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<StayBooking>> bookings = ref.watch(bookingsProvider);
    final List<Property> properties =
        ref.watch(propertyCatalogProvider).value ?? const <Property>[];
    return bookings.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.green)),
      ),
      error: (Object error, StackTrace stack) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Could not load reservation: $error')),
      ),
      data: (List<StayBooking> items) {
        final StayBooking? booking = _bookingById(items, bookingId);
        if (booking == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Reservation not found.')),
          );
        }
        final Property? property = propertyById(properties, booking.propertyId);
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Container(
                    padding: const EdgeInsets.all(26),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 76,
                          height: 76,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEAF2EA),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: AppColors.green,
                            size: 42,
                          ),
                        ),
                        const SizedBox(height: 17),
                        Text(
                          'You’re all set!',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Your demo reservation is confirmed and saved to your trips.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.muted, height: 1.5),
                        ),
                        if (property != null) ...<Widget>[
                          const SizedBox(height: 22),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(17),
                            child: SizedBox(
                              width: double.infinity,
                              height: 180,
                              child: CachedNetworkImage(
                                imageUrl: property.images.first,
                                fit: BoxFit.cover,
                                placeholder: (
                                  BuildContext context,
                                  String url,
                                ) => const ShimmerPlaceholder(),
                                errorWidget:
                                    (
                                      BuildContext context,
                                      String url,
                                      Object error,
                                    ) => const ColoredBox(
                                      color: Color(0xFFEAF2EA),
                                      child: Icon(
                                        Icons.home_work_outlined,
                                        color: AppColors.green,
                                        size: 40,
                                      ),
                                    ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            property.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        _ConfirmationCode(code: booking.confirmationCode),
                        const SizedBox(height: 13),
                        Text(
                          '${_date(booking.checkIn)} – ${_date(booking.checkOut)} · ${booking.nights} ${booking.nights == 1 ? 'night' : 'nights'} · ${booking.guestCount} ${booking.guestCount == 1 ? 'guest' : 'guests'}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${formatPrice(booking.total)} KES · No payment was collected',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 23),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => context.go('/trips/${booking.id}'),
                            child: const Text('View booking details'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () => context.go('/trips'),
                            child: const Text('Go to my trips'),
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/discover'),
                          child: const Text('Back to discover'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class BookingDetailsScreen extends ConsumerWidget {
  const BookingDetailsScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<StayBooking>> bookings = ref.watch(bookingsProvider);
    final List<Property> properties =
        ref.watch(propertyCatalogProvider).value ?? const <Property>[];
    return bookings.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.green)),
      ),
      error: (Object error, StackTrace stack) => Scaffold(
        appBar: AppBar(title: const Text('Booking details')),
        body: Center(child: Text('Could not load booking: $error')),
      ),
      data: (List<StayBooking> items) {
        final StayBooking? booking = _bookingById(items, bookingId);
        if (booking == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Booking details')),
            body: const Center(child: Text('This reservation was not found.')),
          );
        }
        final Property? property = propertyById(properties, booking.propertyId);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Booking details'),
            actions: <Widget>[
              IconButton(
                tooltip: 'Message host',
                onPressed: property == null
                    ? null
                    : () => context.push('/conversation/${property.id}'),
                icon: const Icon(Icons.chat_bubble_outline),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: <Widget>[
                  if (property != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(
                        height: 220,
                        child: CachedNetworkImage(
                          imageUrl: property.images.first,
                          fit: BoxFit.cover,
                          placeholder: (BuildContext context, String url) =>
                              const ShimmerPlaceholder(),
                          errorWidget:
                              (
                                BuildContext context,
                                String url,
                                Object error,
                              ) => const ColoredBox(
                                color: Color(0xFFEAF2EA),
                                child: Icon(
                                  Icons.home_work_outlined,
                                  color: AppColors.green,
                                  size: 42,
                                ),
                              ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  Text(
                    property?.title ?? 'Your stay',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  if (property != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      '${property.neighborhood} · ${property.type}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 12),
                    DirectionsButton(property: property),
                  ],
                  const SizedBox(height: 16),
                  _ConfirmationCode(code: booking.confirmationCode),
                  const SizedBox(height: 16),
                  _BookingInfoCard(booking: booking),
                  const SizedBox(height: 14),
                  _CostBreakdown(booking: booking),
                  const SizedBox(height: 14),
                  _GuestInfoCard(booking: booking),
                  const SizedBox(height: 14),
                  const _DemoPaymentNotice(),
                  if (booking.isUpcoming) ...<Widget>[
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: () => _cancelBooking(context, ref, booking),
                      icon: const Icon(Icons.event_busy_outlined),
                      label: const Text('Cancel reservation'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF9A4A40),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _cancelBooking(
    BuildContext context,
    WidgetRef ref,
    StayBooking booking,
  ) async {
    final bool? cancel = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Cancel this reservation?'),
        content: const Text(
          'This demo reservation will be marked cancelled in your trip history.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel reservation'),
          ),
        ],
      ),
    );
    if (cancel != true || !context.mounted) return;
    try {
      await ref.read(bookingsProvider.notifier).cancelBooking(booking.id);
      if (context.mounted) context.go('/trips/${booking.id}');
    } on Object catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not cancel this reservation: $error')),
      );
    }
  }
}

class _ConfirmationCode extends StatelessWidget {
  const _ConfirmationCode({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2EA),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.confirmation_number_outlined,
            color: AppColors.green,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Confirmation code',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
          Text(
            code,
            style: const TextStyle(
              color: AppColors.green,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingInfoCard extends StatelessWidget {
  const _BookingInfoCard({required this.booking});

  final StayBooking booking;

  @override
  Widget build(BuildContext context) {
    final String status = booking.status == BookingStatus.cancelled
        ? 'Cancelled'
        : booking.isPast
        ? 'Completed'
        : 'Confirmed';
    return _DetailCard(
      title: 'Stay details',
      children: <Widget>[
        _InfoRow(
          label: 'Check-in',
          value: '${_date(booking.checkIn)} · After 3:00 pm',
        ),
        _InfoRow(
          label: 'Check-out',
          value: '${_date(booking.checkOut)} · Before 11:00 am',
        ),
        _InfoRow(
          label: 'Guests',
          value:
              '${booking.guestCount} ${booking.guestCount == 1 ? 'guest' : 'guests'}',
        ),
        _InfoRow(label: 'Status', value: status),
      ],
    );
  }
}

class _CostBreakdown extends StatelessWidget {
  const _CostBreakdown({required this.booking});

  final StayBooking booking;

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      title: 'Price details',
      children: <Widget>[
        _InfoRow(
          label:
              '${formatPrice(booking.nightlyRate)} × ${booking.nights} ${booking.nights == 1 ? 'night' : 'nights'}',
          value: formatPrice(booking.nightlyRate * booking.nights),
        ),
        _InfoRow(
          label: 'Cleaning fee',
          value: formatPrice(booking.cleaningFee),
        ),
        _InfoRow(label: 'Taxes', value: formatPrice(booking.taxes)),
        _InfoRow(
          label: 'Total paid',
          value: formatPrice(booking.total),
          bold: true,
        ),
        const SizedBox(height: 3),
        const Text(
          'The total is a demo estimate. No payment was collected.',
          style: TextStyle(color: AppColors.muted, fontSize: 11),
        ),
      ],
    );
  }
}

class _GuestInfoCard extends StatelessWidget {
  const _GuestInfoCard({required this.booking});

  final StayBooking booking;

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      title: 'Lead guest',
      children: <Widget>[
        _InfoRow(label: 'Name', value: booking.guestName),
        _InfoRow(label: 'Email', value: booking.guestEmail),
      ],
    );
  }
}

class _DemoPaymentNotice extends StatelessWidget {
  const _DemoPaymentNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D8),
        borderRadius: BorderRadius.circular(15),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, color: Color(0xFF9A6C17), size: 19),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              'This is a local demo reservation, not a confirmed booking with a real host. Payment, availability checks, and host notifications require a backend integration.',
              style: TextStyle(
                color: Color(0xFF795717),
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 13),
          ...children.map(
            (Widget child) => Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

StayBooking? _bookingById(List<StayBooking> bookings, String id) {
  for (final StayBooking booking in bookings) {
    if (booking.id == id) return booking;
  }
  return null;
}

String _date(DateTime value) =>
    '${_month(value.month)} ${value.day}, ${value.year}';

String _month(int month) => const <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
][month - 1];
