import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../booking/booking_handoffs.dart';
import 'host_listing_state.dart';
import 'host_listing_submission.dart';

class HostListingsScreen extends ConsumerWidget {
  const HostListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool canReview = ref.watch(listingModeratorProvider).value ?? false;
    final AsyncValue<List<HostListingSubmission>> submissionsAsync = ref.watch(
      hostListingsWithPhotosProvider,
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('My listings'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Guest inquiries',
            onPressed: () => context.push('/host/inquiries'),
            icon: const Icon(Icons.mark_email_unread_outlined),
          ),
          if (canReview)
            IconButton(
              tooltip: 'Review pending listings',
              onPressed: () => context.push('/review/listings'),
              icon: const Icon(Icons.fact_check_outlined),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: submissionsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.green),
            ),
            error: (Object error, StackTrace stack) => _HostListingsError(
              error: error,
              onRetry: () => ref.invalidate(hostListingsProvider),
            ),
            data: (List<HostListingSubmission> submissions) =>
                submissions.isEmpty
                ? _EmptyHostListings(
                    onAdd: () => context.push('/host/listings/new'),
                  )
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: <Widget>[
                      const _ApprovalNotice(),
                      const SizedBox(height: 16),
                      for (final HostListingSubmission submission
                          in submissions) ...<Widget>[
                        _SubmissionCard(submission: submission),
                        if (submission.status ==
                            HostListingStatus.pendingReview)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => context.push(
                                '/host/listings/${submission.id}/edit',
                              ),
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Edit pending listing'),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/host/listings/new'),
                        icon: const Icon(Icons.add_home_outlined),
                        label: const Text('Add another listing'),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class HostListingFormScreen extends ConsumerStatefulWidget {
  const HostListingFormScreen({this.listingId, super.key});

  final String? listingId;

  @override
  ConsumerState<HostListingFormScreen> createState() =>
      _HostListingFormScreenState();
}

class _HostListingFormScreenState extends ConsumerState<HostListingFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _title = TextEditingController();
  final TextEditingController _neighborhood = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _nightlyRate = TextEditingController();
  final TextEditingController _cleaningFee = TextEditingController(text: '0');
  final TextEditingController _taxRate = TextEditingController(text: '12');
  final TextEditingController _latitude = TextEditingController();
  final TextEditingController _longitude = TextEditingController();
  final TextEditingController _photoUrl = TextEditingController();
  final TextEditingController _amenities = TextEditingController();
  final TextEditingController _houseRules = TextEditingController();
  final TextEditingController _hostName = TextEditingController();
  final TextEditingController _hostPhone = TextEditingController();
  final TextEditingController _affiliateBookingUrl = TextEditingController();
  String _propertyType = 'Studio';
  bool _confirmOwnership = false;
  bool _submitting = false;
  bool _loadingListing = false;
  XFile? _pickedPhoto;
  String? _existingPhotoPath;

  @override
  void initState() {
    super.initState();
    if (widget.listingId != null) {
      _loadPendingListing();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _neighborhood.dispose();
    _description.dispose();
    _nightlyRate.dispose();
    _cleaningFee.dispose();
    _taxRate.dispose();
    _latitude.dispose();
    _longitude.dispose();
    _photoUrl.dispose();
    _amenities.dispose();
    _houseRules.dispose();
    _hostName.dispose();
    _hostPhone.dispose();
    _affiliateBookingUrl.dispose();
    super.dispose();
  }

  String? _requiredText(
    String? value,
    String label, {
    int minLength = 1,
    int maxLength = 100,
  }) {
    final String text = value?.trim() ?? '';
    if (text.length < minLength || text.length > maxLength) {
      return 'Enter $label using $minLength to $maxLength characters.';
    }
    return null;
  }

  String? _validNumber(
    String? value,
    String label, {
    double? min,
    double? max,
  }) {
    final double? number = double.tryParse(value?.trim() ?? '');
    if (number == null ||
        !number.isFinite ||
        (min != null && number < min) ||
        (min == null && number < 0)) {
      return 'Enter a valid $label.';
    }
    if (max != null && number > max) return '$label must be at most $max.';
    return null;
  }

  String? _validPhotoUrl(String? value) {
    if (_pickedPhoto != null || _existingPhotoPath != null) return null;
    final Uri? uri = Uri.tryParse(value?.trim() ?? '');
    if (uri == null ||
        !uri.hasScheme ||
        uri.scheme != 'https' ||
        uri.host.isEmpty) {
      return 'Enter a valid HTTPS photo URL.';
    }
    return null;
  }

  Future<void> _loadPendingListing() async {
    setState(() => _loadingListing = true);
    try {
      final Map<String, dynamic>? row = await Supabase.instance.client
          .from('properties')
          .select()
          .eq('id', widget.listingId!)
          .maybeSingle();
      if (row == null || row['status'] != 'pending_review') {
        throw StateError('Only your pending listings can be edited.');
      }
      if (!mounted) return;
      final List<dynamic> images = row['images'] as List<dynamic>? ?? [];
      final List<String> storedImages = images.whereType<String>().toList();
      final String storedImage = storedImages.isEmpty ? '' : storedImages.first;
      setState(() {
        _title.text = row['title'] as String;
        _neighborhood.text = row['neighborhood'] as String;
        _description.text = row['description'] as String;
        _nightlyRate.text = (row['nightly_rate'] as num).toString();
        _cleaningFee.text = (row['cleaning_fee'] as num).toString();
        _taxRate.text = ((row['tax_rate'] as num) * 100).toString();
        _latitude.text = (row['latitude'] as num).toString();
        _longitude.text = (row['longitude'] as num).toString();
        _existingPhotoPath = storedImage.startsWith('https://')
            ? null
            : storedImage;
        _photoUrl.text = storedImage.startsWith('https://') ? storedImage : '';
        _amenities.text = (row['amenities'] as List<dynamic>? ?? []).join(', ');
        _houseRules.text = (row['house_rules'] as List<dynamic>? ?? []).join(
          ', ',
        );
        _hostName.text = row['host_name'] as String;
        _hostPhone.text = row['host_phone_e164'] as String? ?? '';
        _affiliateBookingUrl.text =
            row['affiliate_booking_url'] as String? ?? '';
        _propertyType = row['property_type'] as String;
      });
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load this listing: $error')),
      );
      context.go('/host/listings');
    } finally {
      if (mounted) setState(() => _loadingListing = false);
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final XFile? photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
        imageQuality: 88,
      );
      if (photo != null && mounted) {
        setState(() => _pickedPhoto = photo);
      }
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not select a photo: $error')),
      );
    }
  }

  String? _validDescription(String? value) {
    final String description = value?.trim() ?? '';
    if (description.length < 20 || description.length > 4000) {
      return 'Description must be between 20 and 4000 characters.';
    }
    return null;
  }

  (String, String) _photoType(XFile photo) {
    final String extension = photo.name.split('.').last.toLowerCase();
    return switch (extension) {
      'jpg' || 'jpeg' => ('image/jpeg', 'jpg'),
      'png' => ('image/png', 'png'),
      'webp' => ('image/webp', 'webp'),
      _ => throw const FormatException('Choose a JPEG, PNG, or WebP image.'),
    };
  }

  String _newPropertyId() {
    final Random random = Random.secure();
    final List<int> bytes = List<int>.generate(
      16,
      (int index) => random.nextInt(256),
    );
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final String hex = bytes
        .map((int value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  String _photoStoragePath(String userId, String listingId, XFile photo) {
    final String extension = _photoType(photo).$2;
    final String timestamp = DateTime.now().microsecondsSinceEpoch.toString();
    return '$userId/$listingId/$timestamp.$extension';
  }

  Future<void> _uploadPrivatePhoto(String path, XFile photo) async {
    final String contentType = _photoType(photo).$1;
    final String extension = _photoType(photo).$2;
    if (!path.endsWith('.$extension')) {
      throw StateError('The selected photo type changed before upload.');
    }
    await Supabase.instance.client.storage
        .from('staywise-property-photos')
        .uploadBinary(
          path,
          await photo.readAsBytes(),
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (Supabase.instance.client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in before submitting a listing.')),
      );
      context.go('/auth');
      return;
    }
    if (!_confirmOwnership) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Confirm that you are authorized to list this stay.'),
        ),
      );
      return;
    }

    final DateTime now = DateTime.now();
    final String submissionId = widget.listingId ?? _newPropertyId();
    setState(() => _submitting = true);
    try {
      final XFile? selectedPhoto = _pickedPhoto;
      final String? uploadedPhotoPath = selectedPhoto == null
          ? null
          : _photoStoragePath(
              Supabase.instance.client.auth.currentUser!.id,
              submissionId,
              selectedPhoto,
            );
      final String? photoPath = uploadedPhotoPath ?? _existingPhotoPath;
      final String photoUrl = photoPath ?? _photoUrl.text.trim();
      final HostListingSubmission submission = HostListingSubmission(
        id: submissionId,
        title: _title.text.trim(),
        neighborhood: _neighborhood.text.trim(),
        propertyType: _propertyType,
        description: _description.text.trim(),
        nightlyRate: double.parse(_nightlyRate.text.trim()),
        cleaningFee: double.parse(_cleaningFee.text.trim()),
        taxRate: double.parse(_taxRate.text.trim()) / 100,
        latitude: double.parse(_latitude.text.trim()),
        longitude: double.parse(_longitude.text.trim()),
        photoUrl: photoUrl,
        photoPath: photoPath,
        amenities: _splitItems(_amenities.text),
        houseRules: _splitItems(_houseRules.text),
        hostName: _hostName.text.trim(),
        hostPhoneE164: _hostPhone.text.trim(),
        affiliateBookingUrl: _affiliateBookingUrl.text.trim(),
        submittedAt: now,
      );
      if (widget.listingId == null) {
        await ref.read(hostListingsProvider.notifier).submit(submission);
        if (uploadedPhotoPath != null && selectedPhoto != null) {
          try {
            await _uploadPrivatePhoto(uploadedPhotoPath, selectedPhoto);
          } on Object catch (photoError) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Listing saved for review, but its photo upload failed: $photoError. Edit the pending listing to retry.',
                ),
              ),
            );
            context.go('/host/listings');
            return;
          }
          ref.invalidate(hostListingsProvider);
        }
      } else {
        if (uploadedPhotoPath != null && selectedPhoto != null) {
          await _uploadPrivatePhoto(uploadedPhotoPath, selectedPhoto);
        }
        await ref.read(hostListingsProvider.notifier).updatePending(submission);
      }
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            widget.listingId == null
                ? 'Submitted. Your listing is pending review.'
                : 'Listing updated. It remains pending review.',
          ),
        ),
      );
      context.go('/host/listings');
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not submit listing: $error')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.listingId == null ? 'Add a listing' : 'Edit listing',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: _loadingListing
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.green),
                )
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
                    children: <Widget>[
                      Text(
                        'Share your stay',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Add the essentials. Your listing stays private until it passes review.',
                        style: TextStyle(color: AppColors.muted),
                      ),
                      const SizedBox(height: 18),
                      const _ApprovalNotice(),
                      const SizedBox(height: 18),
                      _field(
                        controller: _title,
                        label: 'Listing title',
                        validator: (String? value) => _requiredText(
                          value,
                          'a listing title',
                          minLength: 4,
                        ),
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const SizedBox(height: 12),
                      _field(
                        controller: _neighborhood,
                        label: 'Neighborhood / area',
                        validator: (String? value) => _requiredText(
                          value,
                          'the neighborhood',
                          minLength: 2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _propertyType,
                        decoration: const InputDecoration(
                          labelText: 'Stay type',
                        ),
                        items:
                            const <String>[
                              'Studio',
                              'Private room',
                              'Apartment',
                              'Loft',
                              'Guesthouse',
                              'Cabin',
                              'Other',
                            ].map((String type) {
                              return DropdownMenuItem<String>(
                                value: type,
                                child: Text(type),
                              );
                            }).toList(),
                        onChanged: (String? value) {
                          if (value != null) {
                            setState(() => _propertyType = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      _field(
                        controller: _description,
                        label: 'Description',
                        validator: _validDescription,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _field(
                              controller: _nightlyRate,
                              label: 'Nightly price (USD)',
                              validator: (String? value) => _validNumber(
                                value,
                                'nightly price',
                                min: 0.01,
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _field(
                              controller: _cleaningFee,
                              label: 'Cleaning fee (USD)',
                              validator: (String? value) =>
                                  _validNumber(value, 'cleaning fee'),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _field(
                        controller: _taxRate,
                        label: 'Estimated tax rate (%)',
                        validator: (String? value) =>
                            _validNumber(value, 'tax rate', max: 100),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Property location coordinates',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Use the actual property coordinates; they will be used for distance and directions.',
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _field(
                              controller: _latitude,
                              label: 'Latitude',
                              validator: (String? value) => _validNumber(
                                value,
                                'latitude',
                                min: -90,
                                max: 90,
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _field(
                              controller: _longitude,
                              label: 'Longitude',
                              validator: (String? value) => _validNumber(
                                value,
                                'longitude',
                                min: -180,
                                max: 180,
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _field(
                        controller: _photoUrl,
                        label: 'Main photo URL (HTTPS, optional if uploaded)',
                        validator: _validPhotoUrl,
                        keyboardType: TextInputType.url,
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _submitting ? null : _pickPhoto,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(
                          _pickedPhoto?.name ?? 'Upload photo to Staywise',
                        ),
                      ),
                      const SizedBox(height: 12),
                      _field(
                        controller: _amenities,
                        label: 'Amenities (comma separated)',
                        hint: 'Wi-Fi, Kitchen, Self check-in',
                      ),
                      const SizedBox(height: 12),
                      _field(
                        controller: _houseRules,
                        label: 'House rules (comma separated)',
                        hint: 'No smoking, Quiet hours after 10 pm',
                      ),
                      const SizedBox(height: 12),
                      _field(
                        controller: _hostName,
                        label: 'Host / caretaker name',
                        validator: (String? value) => _requiredText(
                          value,
                          'a contact name',
                          minLength: 2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _field(
                        controller: _hostPhone,
                        label: 'Host phone (international, optional)',
                        hint: '+2547...',
                        keyboardType: TextInputType.phone,
                        validator: (String? value) {
                          if (value == null || value.trim().isEmpty) {
                            return null;
                          }
                          return RegExp(r'^\+[1-9]\d{7,14}$')
                                  .hasMatch(value.trim())
                              ? null
                              : 'Use E.164 format, e.g. +254712345678.';
                        },
                      ),
                      const SizedBox(height: 12),
                      _field(
                        controller: _affiliateBookingUrl,
                        label: 'Partner checkout URL (optional)',
                        hint: 'Use your partner’s tagged link',
                        keyboardType: TextInputType.url,
                        validator: (String? value) {
                          if (value == null || value.trim().isEmpty) {
                            return null;
                          }
                          final Uri? uri = Uri.tryParse(value.trim());
                          return uri != null &&
                                  uri.hasScheme &&
                                  uri.scheme == 'https' &&
                                  uri.host.isNotEmpty
                              ? null
                              : 'Enter a valid HTTPS partner URL.';
                        },
                      ),
                      const SizedBox(height: 10),
                      CheckboxListTile(
                        value: _confirmOwnership,
                        onChanged: (bool? value) =>
                            setState(() => _confirmOwnership = value ?? false),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: const Text(
                          'I am authorized to publish this property and its photos.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: _submitting ? null : _submit,
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_outlined),
                        label: Text(
                          _submitting
                              ? 'Saving…'
                              : widget.listingId == null
                              ? 'Submit for approval'
                              : 'Save pending changes',
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Uploaded photos are stored in Staywise Storage. Your listing remains hidden from guests until an authorized reviewer approves it.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label, hintText: hint),
      validator: validator,
      keyboardType: keyboardType,
      maxLines: maxLines,
      textCapitalization: textCapitalization,
    );
  }
}

class _ApprovalNotice extends StatelessWidget {
  const _ApprovalNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5E5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.pending_outlined, color: Color(0xFF9A6C17)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Every host submission starts as Pending review and is excluded from public listings until an authorized reviewer approves it.',
              style: TextStyle(
                color: Color(0xFF795717),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHostListings extends StatelessWidget {
  const _EmptyHostListings({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.add_home_work_outlined,
              size: 48,
              color: AppColors.green,
            ),
            const SizedBox(height: 14),
            Text(
              'List your place on Staywise',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 7),
            const Text(
              'Add your stay and track its review status here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add your first listing'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubmissionCard extends StatelessWidget {
  const _SubmissionCard({required this.submission});

  final HostListingSubmission submission;

  @override
  Widget build(BuildContext context) {
    final String statusLabel = switch (submission.status) {
      HostListingStatus.pendingReview => 'Pending review',
      HostListingStatus.approved => 'Approved',
      HostListingStatus.rejected => 'Rejected',
      HostListingStatus.suspended => 'Suspended',
    };
    final Color statusColor = switch (submission.status) {
      HostListingStatus.pendingReview => const Color(0xFF795717),
      HostListingStatus.approved => AppColors.green,
      HostListingStatus.rejected => const Color(0xFF9A4A40),
      HostListingStatus.suspended => const Color(0xFF6B7280),
    };
    final Color statusBackground = switch (submission.status) {
      HostListingStatus.pendingReview => const Color(0xFFFFF5E5),
      HostListingStatus.approved => const Color(0xFFEAF2EA),
      HostListingStatus.rejected => const Color(0xFFFBEAE8),
      HostListingStatus.suspended => const Color(0xFFF1F2F4),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              submission.photoUrl,
              width: 72,
              height: 72,
              fit: BoxFit.cover,
              errorBuilder:
                  (
                    BuildContext context,
                    Object error,
                    StackTrace? stackTrace,
                  ) => const SizedBox(
                    width: 72,
                    height: 72,
                    child: ColoredBox(
                      color: Color(0xFFEAF2EA),
                      child: Icon(
                        Icons.home_work_outlined,
                        color: AppColors.green,
                      ),
                    ),
                  ),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  submission.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  '${submission.neighborhood} · ${submission.propertyType}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 7),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: statusBackground,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HostListingsError extends StatelessWidget {
  const _HostListingsError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.error_outline, color: Colors.redAccent),
            const SizedBox(height: 8),
            const Text('Could not load your submitted listings.'),
            const SizedBox(height: 4),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
            TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

List<String> _splitItems(String rawValue) => rawValue
    .split(',')
    .map((String value) => value.trim())
    .where((String value) => value.isNotEmpty)
    .toList();
