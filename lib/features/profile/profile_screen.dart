import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/supabase/supabase_providers.dart';
import '../booking/booking_handoffs.dart';
import '../discovery/discovery_state.dart';
import '../host_listings/host_listing_state.dart';
import '../host_listings/host_listing_submission.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String _name = 'Alex Morgan';
  String _email = 'alex.morgan@example.com';
  String _phone = '+1 (503) 555-0148';

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
      ref.invalidate(hostListingsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('You have signed out.')));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not sign out: $error')));
    }
  }

  Future<void> _editProfile() async {
    final TextEditingController nameController = TextEditingController(
      text: _name,
    );
    final TextEditingController emailController = TextEditingController(
      text: _email,
    );
    final TextEditingController phoneController = TextEditingController(
      text: _phone,
    );
    final bool? save = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Edit profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Full name'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save == true && mounted) {
      setState(() {
        _name = nameController.text.trim().isEmpty
            ? _name
            : nameController.text.trim();
        _email = emailController.text.trim().isEmpty
            ? _email
            : emailController.text.trim();
        _phone = phoneController.text.trim().isEmpty
            ? _phone
            : phoneController.text.trim();
      });
    }
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(supabaseAuthStateProvider);
    final DiscoveryState discovery = ref.watch(discoveryProvider);
    final User? authUser = Supabase.instance.client.auth.currentUser;
    final String displayName =
        authUser?.userMetadata?['full_name'] as String? ?? _name;
    final String displayEmail = authUser?.email ?? _email;
    final List<BookingHandoff> handoffs =
        ref.watch(bookingHandoffsProvider).value ?? <BookingHandoff>[];
    final DateTime today = DateTime.now();
    final int upcomingTrips = handoffs
        .where(
          (BookingHandoff handoff) =>
              handoff.isConfirmed && !handoff.checkOut.isBefore(today),
        )
        .length;
    final List<HostListingSubmission> hostSubmissions =
        ref.watch(hostListingsProvider).value ?? <HostListingSubmission>[];
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
            children: <Widget>[
              Text(
                'Your profile',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1),
              ),
              const SizedBox(height: 5),
              const Text(
                'Your details and trip preferences, all in one place.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: const Color(0xFFEAF2EA),
                      child: Text(
                        _initials(displayName),
                        style: const TextStyle(
                          color: AppColors.green,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            displayName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            displayEmail,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _phone,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _editProfile,
                      child: const Text('Edit'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: authUser == null
                      ? () => context.push('/auth')
                      : _signOut,
                  icon: const Icon(Icons.lock_open_outlined),
                  label: Text(
                    authUser == null
                        ? 'Sign in or create an account'
                        : 'Sign out',
                  ),
                ),
              ),
              const SizedBox(height: 15),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _ProfileStat(
                      icon: Icons.favorite_border,
                      value: '${discovery.savedIds.length}',
                      label: 'Saved stays',
                      onTap: () => context.go('/saved'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ProfileStat(
                      icon: Icons.luggage_outlined,
                      value: '$upcomingTrips',
                      label: 'Upcoming trips',
                      onTap: () => context.go('/trips'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: _ProfileStat(
                      icon: Icons.verified_user_outlined,
                      value: 'Demo',
                      label: 'Account status',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 23),
              Text(
                'Host tools',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              const Text(
                'Submit your property and track its review status.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 11),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => context.push('/host/listings/new'),
                  icon: const Icon(Icons.add_home_work_outlined),
                  label: const Text('Add a listing'),
                ),
              ),
              const SizedBox(height: 8),
              _ActionCard(
                icon: Icons.fact_check_outlined,
                title: 'My listing submissions',
                subtitle:
                    '${hostSubmissions.length} submitted · approval required before publishing',
                onTap: () => context.push('/host/listings'),
              ),
              const SizedBox(height: 23),
              Text(
                'Your travel details',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 11),
              const _ProfileInfoCard(
                rows: <_ProfileRowData>[
                  _ProfileRowData(
                    icon: Icons.person_outline,
                    label: 'Guest details',
                    value: '1 traveler',
                  ),
                  _ProfileRowData(
                    icon: Icons.language,
                    label: 'Language',
                    value: 'English (Kenya)',
                  ),
                  _ProfileRowData(
                    icon: Icons.payments_outlined,
                    label: 'Currency',
                    value: 'KES — Kenyan Shilling',
                  ),
                  _ProfileRowData(
                    icon: Icons.location_on_outlined,
                    label: 'Search centered near',
                    value: 'Nairobi, Kenya',
                  ),
                ],
              ),
              const SizedBox(height: 21),
              Text(
                'Account & support',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 11),
              _ActionCard(
                icon: Icons.chat_bubble_outline,
                title: 'Messages',
                subtitle: 'Ask a host about a listing',
                onTap: () => context.go('/listings'),
              ),
              const SizedBox(height: 9),
              const _ActionCard(
                icon: Icons.shield_outlined,
                title: 'Privacy & safety',
                subtitle: 'Keep personal and payment details protected',
              ),
              const SizedBox(height: 9),
              const _ActionCard(
                icon: Icons.help_outline,
                title: 'Help center',
                subtitle: 'Get answers about stays and reservations',
              ),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3D8),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.info_outline,
                      color: Color(0xFF9A6C17),
                      size: 19,
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'This prototype keeps profile edits only in app memory. Add secure sign-in and encrypted persistence before storing real personal information.',
                        style: TextStyle(
                          color: Color(0xFF795717),
                          fontSize: 11,
                          height: 1.5,
                        ),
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

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({
    required this.icon,
    required this.value,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 19, color: AppColors.green),
              const SizedBox(height: 12),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileInfoCard extends StatelessWidget {
  const _ProfileInfoCard({required this.rows});

  final List<_ProfileRowData> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: rows.map((_ProfileRowData row) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: <Widget>[
                Icon(row.icon, size: 19, color: AppColors.green),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    row.label,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ),
                Text(
                  row.value,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ProfileRowData {
  const _ProfileRowData({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              Icon(icon, color: AppColors.green),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

String _initials(String name) {
  final List<String> parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return 'G';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}
