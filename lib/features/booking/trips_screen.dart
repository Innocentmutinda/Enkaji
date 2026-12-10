import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';
import '../../shared/repositories/property_repository.dart';
import '../../shared/widgets/shimmer_placeholder.dart';
import 'booking_state.dart';
import 'stay_booking.dart';

class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key});

  @override
  ConsumerState<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends ConsumerState<TripsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 2,
    vsync: this,
  );

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<StayBooking>> bookingsAsync = ref.watch(
      bookingsProvider,
    );
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1050),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SizedBox(height: 22),
                Text(
                  'Your trips',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Reservations, plans, and the places you’ve been.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 18),
                TabBar(
                  controller: _tabController,
                  labelColor: AppColors.green,
                  unselectedLabelColor: AppColors.muted,
                  indicatorColor: AppColors.green,
                  tabs: const <Widget>[
                    Tab(text: 'Upcoming'),
                    Tab(text: 'Past & cancelled'),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: bookingsAsync.when(
                    loading: () => const Center(
                      child: CircularProgressIndicator(color: AppColors.green),
                    ),
                    error: (Object error, StackTrace stack) => _TripsError(
                      error: error,
                      onRetry: () => ref.invalidate(bookingsProvider),
                    ),
                    data: (List<StayBooking> bookings) => TabBarView(
                      controller: _tabController,
                      children: <Widget>[
                        _TripsList(
                          bookings: bookings
                              .where(
                                (StayBooking booking) => booking.isUpcoming,
                              )
                              .toList(),
                          emptyTitle: 'Nothing on the calendar yet',
                          emptyMessage: 'Find a stay you love and your confirmed trips will show up here.',
                        ),
                        _TripsList(
                          bookings: bookings
                              .where(
                                (StayBooking booking) => !booking.isUpcoming,
                              )
                              .toList(),
                          emptyTitle: 'Your trip history starts here',
                          emptyMessage: 'Completed stays and cancelled reservations will be kept here.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TripsList extends ConsumerWidget {
  const _TripsList({
    required this.bookings,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  final List<StayBooking> bookings;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (bookings.isEmpty) {
      return Center(
        child: _TripsEmpty(
          title: emptyTitle,
          message: emptyMessage,
          onBrowse: () => context.go('/listings'),
        ),
      );
    }

    final List<Property> properties =
        ref.watch(propertyCatalogProvider).value ?? const <Property>[];
    return ListView.separated(
      padding: const EdgeInsets.only(top: 10, bottom: 24),
      itemCount: bookings.length,
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: 13),
      itemBuilder: (BuildContext context, int index) {
        final StayBooking booking = bookings[index];
        final Property? property = propertyById(properties, booking.propertyId);
        return _TripCard(
          booking: booking,
          property: property,
          onOpen: () => context.push('/trips/${booking.id}'),
          onCancel: booking.isUpcoming
              ? () => _cancelBooking(context, ref, booking)
              : null,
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
          'This demo reservation will be marked as cancelled. Since no payment was collected, there is no refund to process.',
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
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reservation cancelled.')));
    } on Object catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not cancel this reservation: $error')),
      );
    }
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.booking,
    required this.property,
    required this.onOpen,
    this.onCancel,
  });

  final StayBooking booking;
  final Property? property;
  final VoidCallback onOpen;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final String status = booking.status == BookingStatus.cancelled
        ? 'Cancelled'
        : booking.isPast
        ? 'Completed'
        : 'Confirmed';
    final Color statusColor = booking.status == BookingStatus.cancelled
        ? const Color(0xFF9A4A40)
        : AppColors.green;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 108,
                  height: 118,
                  child: property == null || property!.images.isEmpty
                      ? const ColoredBox(
                          color: Color(0xFFEAF2EA),
                          child: Icon(
                            Icons.home_work_outlined,
                            color: AppColors.green,
                          ),
                        )
                      : CachedNetworkImage(
                          imageUrl: property!.images.first,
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
                                ),
                              ),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            property?.title ?? 'Stay booking',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_date(booking.checkIn)} – ${_date(booking.checkOut)} · ${booking.nights} ${booking.nights == 1 ? 'night' : 'nights'}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${booking.guestCount} ${booking.guestCount == 1 ? 'guest' : 'guests'} · ${formatPrice(booking.total)} total',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Confirmation ${booking.confirmationCode}',
                      style: const TextStyle(
                        color: AppColors.green,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (onCancel != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: onCancel,
                          child: const Text('Cancel booking'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripsEmpty extends StatelessWidget {
  const _TripsEmpty({
    required this.title,
    required this.message,
    required this.onBrowse,
  });

  final String title;
  final String message;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 430),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.luggage_outlined, size: 44, color: AppColors.green),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              height: 1.5,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onBrowse,
            icon: const Icon(Icons.search),
            label: const Text('Find a stay'),
          ),
        ],
      ),
    );
  }
}

class _TripsError extends StatelessWidget {
  const _TripsError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 34),
          const SizedBox(height: 10),
          const Text('Could not load your bookings.'),
          const SizedBox(height: 4),
          Text(
            '$error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, fontSize: 11),
          ),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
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
