import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../../shared/repositories/property_repository.dart';
import 'host_listing_submission.dart';

final AsyncNotifierProvider<HostListingController, List<HostListingSubmission>>
hostListingsProvider =
    AsyncNotifierProvider<HostListingController, List<HostListingSubmission>>(
      HostListingController.new,
    );

final FutureProvider<List<HostListingSubmission>>
hostListingsWithPhotosProvider = FutureProvider<List<HostListingSubmission>>((
  Ref ref,
) async {
  final List<HostListingSubmission> submissions = await ref.watch(
    hostListingsProvider.future,
  );
  return Future.wait(
    submissions.map((HostListingSubmission submission) async {
      final String? path = submission.photoPath;
      if (path == null) return submission;
      return submission.withPhotoUrl(await resolveListingPhoto(path));
    }),
  );
});

class HostListingController extends AsyncNotifier<List<HostListingSubmission>> {
  @override
  Future<List<HostListingSubmission>> build() async {
    ref.watch(supabaseAuthStateProvider);
    final SupabaseClient client = Supabase.instance.client;
    final User? user = client.auth.currentUser;
    if (user == null) {
      return <HostListingSubmission>[];
    }
    final List<Map<String, dynamic>> rows = await client
        .from('properties')
        .select()
        .eq('owner_id', user.id)
        .order('created_at', ascending: false);
    return rows.map(HostListingSubmission.fromJson).toList(growable: false);
  }

  Future<void> submit(HostListingSubmission submission) async {
    final SupabaseClient client = Supabase.instance.client;
    final User? user = client.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before submitting a listing.');
    }
    final Map<String, Object?> payload = submission.toSupabaseInsert()
      ..['owner_id'] = user.id;
    await client.from('properties').insert(payload);
    ref.invalidateSelf();
    await future;
  }

  Future<void> updatePending(HostListingSubmission submission) async {
    final SupabaseClient client = Supabase.instance.client;
    final User? user = client.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before editing a listing.');
    }
    final List<Map<String, dynamic>> updated = await client
        .from('properties')
        .update(submission.toSupabaseUpdate())
        .eq('id', submission.id)
        .eq('owner_id', user.id)
        .select('id');
    if (updated.isEmpty) {
      throw StateError(
        'This listing is no longer editable. Only your pending listings can be changed.',
      );
    }
    ref.invalidateSelf();
    await future;
  }
}
