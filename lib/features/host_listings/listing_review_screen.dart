import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';
import '../../shared/repositories/property_repository.dart';
import '../../shared/widgets/shimmer_placeholder.dart';
import '../booking/booking_handoffs.dart';
import 'host_listing_state.dart';

final FutureProvider<List<Property>> pendingListingsProvider =
    FutureProvider<List<Property>>((Ref ref) async {
      final List<Map<String, dynamic>> rows = await Supabase.instance.client
          .from('properties')
          .select()
          .eq('status', 'pending_review')
          .order('created_at', ascending: true);
      final List<Property> pending = rows
          .map(Property.fromSupabase)
          .toList(growable: false);
      return Future.wait(
        pending.map(
          (Property property) async => property.copyWith(
            images: (await Future.wait(
              property.images.map(resolveListingPhoto),
            )).where((String image) => image.isNotEmpty).toList(),
          ),
        ),
      );
    });

class ListingReviewScreen extends ConsumerWidget {
  const ListingReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<bool> moderator = ref.watch(listingModeratorProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Listing review')),
      body: moderator.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.green),
        ),
        error: (Object error, StackTrace stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not verify reviewer access: $error',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (bool isModerator) => isModerator
            ? const _PendingListingQueue()
            : const Center(
                child: Text(
                  'Only authorized listing reviewers can access this queue.',
                ),
              ),
      ),
    );
  }
}

class _PendingListingQueue extends ConsumerWidget {
  const _PendingListingQueue();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Property>> pending = ref.watch(
      pendingListingsProvider,
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 850),
        child: pending.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.green),
          ),
          error: (Object error, StackTrace stack) => _QueueError(
            error: error,
            onRetry: () => ref.invalidate(pendingListingsProvider),
          ),
          data: (List<Property> properties) => properties.isEmpty
              ? const Center(child: Text('No listings are waiting for review.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: properties.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (BuildContext context, int index) =>
                      _ReviewCard(property: properties[index]),
                ),
        ),
      ),
    );
  }
}

class _ReviewCard extends ConsumerStatefulWidget {
  const _ReviewCard({required this.property});

  final Property property;

  @override
  ConsumerState<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends ConsumerState<_ReviewCard> {
  bool _reviewing = false;

  Future<void> _review(String decision) async {
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(
          decision == 'approved' ? 'Approve listing?' : 'Reject listing?',
        ),
        content: Text(
          decision == 'approved'
              ? 'This stay will become visible to guests.'
              : 'This stay will remain hidden from guests.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(decision == 'approved' ? 'Approve' : 'Reject'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;

    setState(() => _reviewing = true);
    try {
      await Supabase.instance.client.rpc(
        'review_listing',
        params: <String, Object>{
          'p_listing_id': widget.property.id,
          'p_decision': decision,
        },
      );
      ref.invalidate(pendingListingsProvider);
      ref.invalidate(propertyCatalogProvider);
      ref.invalidate(hostListingsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decision == 'approved' ? 'Listing approved.' : 'Listing rejected.',
          ),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not review this listing: $error')),
      );
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Property property = widget.property;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (property.images.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: double.infinity,
                height: 190,
                child: CachedNetworkImage(
                  imageUrl: property.images.first,
                  fit: BoxFit.cover,
                  placeholder: (BuildContext context, String url) =>
                      const ShimmerPlaceholder(),
                  errorWidget:
                      (BuildContext context, String url, Object error) =>
                          const ColoredBox(
                            color: Color(0xFFEAF2EA),
                            child: Icon(Icons.image_not_supported_outlined),
                          ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Text(
            property.title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          const SizedBox(height: 4),
          Text(
            '${property.neighborhood} · ${property.type} · '
            '${formatPrice(property.nightlyRate)} / night',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            'Host: ${property.hostName} · ${property.hostPhoneE164 ?? 'No phone provided'}',
            style: const TextStyle(fontSize: 12),
          ),
          Text(
            'Owner account: ${property.ownerId ?? 'Unavailable'}',
            style: const TextStyle(color: AppColors.muted, fontSize: 11),
          ),
          if (property.affiliateBookingUrl case final String partnerUrl)
            Text(
              'Partner link: $partnerUrl',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          const SizedBox(height: 8),
          Text(
            property.description,
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 12),
          if (_reviewing)
            const LinearProgressIndicator(color: AppColors.green)
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                OutlinedButton(
                  onPressed: () => _review('rejected'),
                  child: const Text('Reject'),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: property.images.isEmpty
                      ? null
                      : () => _review('approved'),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Approve'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _QueueError extends StatelessWidget {
  const _QueueError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text('Could not load pending listings.'),
          const SizedBox(height: 5),
          Text('$error', textAlign: TextAlign.center),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
