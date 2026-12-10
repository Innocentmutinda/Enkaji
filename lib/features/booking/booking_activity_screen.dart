import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/supabase/supabase_providers.dart';
import 'booking_handoffs.dart';

class BookingActivityScreen extends ConsumerWidget {
  const BookingActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(supabaseAuthStateProvider);
    final bool signedIn = Supabase.instance.client.auth.currentUser != null;
    final AsyncValue<List<BookingHandoff>> activity = ref.watch(
      bookingHandoffsProvider,
    );
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Booking activity',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Host inquiries and partner handoffs. A request is not a confirmed stay.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 14),
                const _ActivityNotice(),
                const SizedBox(height: 14),
                Expanded(
                  child: switch (signedIn) {
                    false => _SignedOutActivity(
                      onSignIn: () => context.push('/auth'),
                    ),
                    true => activity.when(
                      loading: () => const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.green,
                        ),
                      ),
                      error: (Object error, StackTrace stack) => _ActivityError(
                        error: error,
                        onRetry: () => ref.invalidate(bookingHandoffsProvider),
                      ),
                      data: (List<BookingHandoff> handoffs) => handoffs.isEmpty
                          ? const _EmptyActivity()
                          : ListView.separated(
                              padding: const EdgeInsets.only(bottom: 24),
                              itemCount: handoffs.length,
                              separatorBuilder: (
                                BuildContext context,
                                int index,
                              ) => const SizedBox(height: 12),
                              itemBuilder: (BuildContext context, int index) =>
                                  _HandoffCard(handoff: handoffs[index]),
                            ),
                    ),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityNotice extends StatelessWidget {
  const _ActivityNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5E5),
        borderRadius: BorderRadius.circular(15),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, color: Color(0xFF795717), size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Only a host-confirmed request appears as a confirmed booking. Partner checkout clicks remain unconfirmed until a trusted partner integration reports success. Earlier demo trip records were stored only on this device.',
              style: TextStyle(
                color: Color(0xFF795717),
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HandoffCard extends StatelessWidget {
  const _HandoffCard({required this.handoff});

  final BookingHandoff handoff;

  @override
  Widget build(BuildContext context) {
    final String channel = switch (handoff.channel) {
      BookingHandoffChannel.hostWhatsApp => 'WhatsApp inquiry',
      BookingHandoffChannel.hostCall => 'Host call',
      BookingHandoffChannel.affiliate => 'Partner checkout opened',
    };
    final bool confirmed = handoff.isConfirmed;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  handoff.propertyTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: confirmed
                      ? const Color(0xFFEAF2EA)
                      : const Color(0xFFFFF5E5),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  confirmed ? 'Host confirmed' : 'Not confirmed',
                  style: TextStyle(
                    color: confirmed
                        ? AppColors.green
                        : const Color(0xFF795717),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '$channel · ${_formatDate(handoff.createdAt)}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            '${_formatDate(handoff.checkIn)} – ${_formatDate(handoff.checkOut)}'
            ' · ${handoff.nights} ${handoff.nights == 1 ? 'night' : 'nights'}'
            ' · ${handoff.guestCount} ${handoff.guestCount == 1 ? 'guest' : 'guests'}',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 5),
          Text(
            'Estimated total: ${formatPrice(handoff.estimatedTotal)} USD',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          if (handoff.confirmationCode case final String code) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Host confirmation code: $code',
              style: const TextStyle(
                color: AppColors.green,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SignedOutActivity extends StatelessWidget {
  const _SignedOutActivity({required this.onSignIn});

  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.lock_outline, color: AppColors.green, size: 42),
          const SizedBox(height: 10),
          const Text('Sign in to see your booking activity.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: onSignIn, child: const Text('Sign in')),
        ],
      ),
    );
  }
}

class _EmptyActivity extends StatelessWidget {
  const _EmptyActivity();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        'No booking handoffs yet. Choose a host or partner option from a stay to see it here.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.muted, height: 1.5),
      ),
    );
  }
}

class _ActivityError extends StatelessWidget {
  const _ActivityError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.error_outline, color: Colors.redAccent),
          const SizedBox(height: 8),
          const Text('Could not load booking activity.'),
          const SizedBox(height: 5),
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

String _formatDate(DateTime value) =>
    '${_month(value.month)} ${value.day}, ${value.year}';

String _month(int value) => const <String>[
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
][value - 1];
