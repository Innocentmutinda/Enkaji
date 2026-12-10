import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../booking/booking_handoffs.dart';

class HostInquiriesScreen extends ConsumerWidget {
  const HostInquiriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<BookingHandoff>> inquiries = ref.watch(
      hostInquiriesProvider,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Host inquiries')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: inquiries.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.green),
            ),
            error: (Object error, StackTrace stack) => _InquiryError(
              error: error,
              onRetry: () => ref.invalidate(hostInquiriesProvider),
            ),
            data: (List<BookingHandoff> handoffs) => handoffs.isEmpty
                ? const _EmptyInquiries()
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: handoffs.length,
                    separatorBuilder: (BuildContext context, int index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (BuildContext context, int index) =>
                        _InquiryCard(handoff: handoffs[index]),
                  ),
          ),
        ),
      ),
    );
  }
}

class _InquiryCard extends ConsumerStatefulWidget {
  const _InquiryCard({required this.handoff});

  final BookingHandoff handoff;

  @override
  ConsumerState<_InquiryCard> createState() => _InquiryCardState();
}

class _InquiryCardState extends ConsumerState<_InquiryCard> {
  bool _confirming = false;

  Future<void> _confirmInquiry() async {
    setState(() => _confirming = true);
    try {
      await Supabase.instance.client.rpc(
        'confirm_host_handoff',
        params: <String, Object>{'p_handoff_id': widget.handoff.id},
      );
      ref.invalidate(hostInquiriesProvider);
      ref.invalidate(bookingHandoffsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Marked confirmed. Verify the dates and payment directly with the guest.',
          ),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not confirm this inquiry: $error')),
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final BookingHandoff handoff = widget.handoff;
    final String channel = switch (handoff.channel) {
      BookingHandoffChannel.hostWhatsApp => 'WhatsApp inquiry',
      BookingHandoffChannel.hostCall => 'Host call request',
      BookingHandoffChannel.affiliate => 'Partner checkout click',
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            handoff.propertyTitle,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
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
          if (handoff.isConfirmed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Confirmed · ${handoff.confirmationCode}',
                style: const TextStyle(
                  color: AppColors.green,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else if (handoff.channel !=
              BookingHandoffChannel.affiliate) ...<Widget>[
            const SizedBox(height: 10),
            const Text(
              'Confirm only after you have verified availability and agreed on the final terms with the guest.',
              style: TextStyle(color: AppColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: _confirming ? null : _confirmInquiry,
                icon: _confirming
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.verified_outlined),
                label: const Text('Confirm with guest'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyInquiries extends StatelessWidget {
  const _EmptyInquiries();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No guest handoffs for your listings yet.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
      ),
    );
  }
}

class _InquiryError extends StatelessWidget {
  const _InquiryError({required this.error, required this.onRetry});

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
          const Text('Could not load host inquiries.'),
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
