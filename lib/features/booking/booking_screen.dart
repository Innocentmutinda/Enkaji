import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';
import '../../shared/repositories/property_repository.dart';

class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({required this.propertyId, super.key});

  final String propertyId;

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  late DateTimeRange _dateRange;
  int _guestCount = 1;
  bool _acceptedPolicies = false;

  @override
  void initState() {
    super.initState();
    final DateTime firstNight = DateTime.now().add(const Duration(days: 7));
    _dateRange = DateTimeRange(
      start: DateTime(firstNight.year, firstNight.month, firstNight.day),
      end: DateTime(firstNight.year, firstNight.month, firstNight.day + 2),
    );
  }

  Future<void> _selectDates() async {
    final DateTime now = DateTime.now();
    final DateTimeRange? selectedRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _dateRange,
      helpText: 'Choose your stay dates',
      builder: (BuildContext context, Widget? child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme
              .copyWith(primary: AppColors.green, surface: Colors.white),
        ),
        child: child!,
      ),
    );
    if (selectedRange != null && mounted) {
      setState(() => _dateRange = selectedRange);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Property>> propertyCatalog = ref.watch(
      propertyCatalogProvider,
    );
    final Property? property = _propertyFromList(
      propertyCatalog.value ?? const <Property>[],
      widget.propertyId,
    );
    if (property == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Booking')),
        body: Center(
          child: propertyCatalog.isLoading
              ? const CircularProgressIndicator(color: AppColors.green)
              : Text(
                  propertyCatalog.hasError
                      ? 'Could not load this stay: ${propertyCatalog.error}'
                      : 'This stay is no longer available.',
                  textAlign: TextAlign.center,
                ),
        ),
      );
    }

    final int nights = _dateRange.duration.inDays;
    final double base = property.nightlyRate * nights;
    final double taxes = (base + property.cleaningFee) * property.taxRate;
    final double total = base + property.cleaningFee + taxes;
    return Scaffold(
      appBar: AppBar(title: const Text('Your booking')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
            children: <Widget>[
              Text(
                'Plan your stay',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1),
              ),
              const SizedBox(height: 6),
              const Text(
                'Choose your dates, then continue with the host or booking partner.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF2EA),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.home_work_outlined,
                        color: AppColors.green,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            property.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${property.neighborhood} · ${property.type}',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              const Icon(
                                Icons.star,
                                size: 14,
                                color: Color(0xFFE6A92C),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                property.rating.toStringAsFixed(2),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _BookingSection(
                title: 'Your dates',
                subtitle:
                    '${_formatDate(_dateRange.start)} – ${_formatDate(_dateRange.end)} · $nights ${nights == 1 ? 'night' : 'nights'}',
                icon: Icons.calendar_month_outlined,
                trailing: TextButton(
                  onPressed: _selectDates,
                  child: const Text('Edit'),
                ),
              ),
              const SizedBox(height: 12),
              _BookingSection(
                title: 'Guests',
                subtitle:
                    '$_guestCount ${_guestCount == 1 ? 'guest' : 'guests'}',
                icon: Icons.person_outline,
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.muted,
                ),
                onTap: _selectGuestCount,
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Price details',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 18),
                    _BookingPriceRow(
                      label:
                          '${formatPrice(property.nightlyRate)} × $nights ${nights == 1 ? 'night' : 'nights'}',
                      value: base,
                    ),
                    const SizedBox(height: 11),
                    _BookingPriceRow(
                      label: 'Cleaning fee',
                      value: property.cleaningFee,
                    ),
                    const SizedBox(height: 11),
                    _BookingPriceRow(label: 'Taxes', value: taxes),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(color: AppColors.line),
                    ),
                    _BookingPriceRow(
                      label: 'Estimate (KES)',
                      value: total,
                      bold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Row(
                  children: <Widget>[
                    Icon(Icons.credit_card_outlined, color: AppColors.green),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Booking payment',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Payment is handled by the host or partner',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.info_outline, color: AppColors.muted, size: 19),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                value: _acceptedPolicies,
                onChanged: (bool? value) =>
                    setState(() => _acceptedPolicies = value ?? false),
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.green,
                title: const Text(
                  'I understand I must confirm availability and final terms with the host or partner.',
                  style: TextStyle(fontSize: 12),
                ),
                subtitle: const Text(
                  'Availability, final price, payment, and cancellation are confirmed externally.',
                  style: TextStyle(fontSize: 11),
                ),
              ),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2EA),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.shield_outlined,
                      color: AppColors.green,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This is an estimate only. Enkaji does not collect payment or confirm availability; complete your booking directly with the host or partner.',
                        style: TextStyle(
                          color: AppColors.green,
                          fontSize: 12,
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
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Est. ${formatPrice(total)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '$nights ${nights == 1 ? 'night' : 'nights'} total',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: FilledButton(
                      onPressed: () => _openBookingOptions(context, property),
                      child: const Text('Choose booking option'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _selectGuestCount() async {
    int selectedGuests = _guestCount;
    final int? count = await showDialog<int>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) =>
            AlertDialog(
              title: const Text('How many guests?'),
              content: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Text('Guests'),
                  Row(
                    children: <Widget>[
                      IconButton(
                        onPressed: selectedGuests <= 1
                            ? null
                            : () => setDialogState(() => selectedGuests--),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text('$selectedGuests'),
                      IconButton(
                        onPressed: selectedGuests >= 6
                            ? null
                            : () => setDialogState(() => selectedGuests++),
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(selectedGuests),
                  child: const Text('Done'),
                ),
              ],
            ),
      ),
    );
    if (count != null && mounted) setState(() => _guestCount = count);
  }

  Future<void> _openBookingOptions(
    BuildContext context,
    Property property,
  ) async {
    if (!_acceptedPolicies) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please acknowledge the external booking terms.'),
        ),
      );
      return;
    }

    final _BookingChannel? channel =
        await showModalBottomSheet<_BookingChannel>(
          context: context,
          showDragHandle: true,
          builder: (BuildContext context) => _BookingOptionsSheet(
            property: property,
            hasHostContact: _usableHostPhone(property) != null,
            hasAffiliateLink: _usableAffiliateUri(property) != null,
          ),
        );
    if (channel == null || !mounted) return;

    final Uri? target = switch (channel) {
      _BookingChannel.whatsapp => _whatsAppUri(property),
      _BookingChannel.call => _phoneUri(property),
      _BookingChannel.affiliate => _usableAffiliateUri(property),
    };
    if (target == null) return;
    try {
      final bool opened = await launchUrl(
        target,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the booking option.')),
        );
      }
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open the booking option: $error')),
      );
    }
  }

  String? _usableHostPhone(Property property) {
    final String? phone = property.hostPhoneE164?.trim();
    if (phone == null || !RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phone)) {
      return null;
    }
    return phone;
  }

  Uri? _usableAffiliateUri(Property property) {
    final String? rawUrl = property.affiliateBookingUrl;
    if (rawUrl == null) return null;
    final String stayUrl = rawUrl
        .replaceAll('{checkin}', _dateForUrl(_dateRange.start))
        .replaceAll('{checkout}', _dateForUrl(_dateRange.end))
        .replaceAll('{guests}', '$_guestCount')
        .replaceAll('{nights}', '${_dateRange.duration.inDays}');
    final Uri? uri = Uri.tryParse(stayUrl);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  Uri? _whatsAppUri(Property property) {
    final String? phone = _usableHostPhone(property);
    if (phone == null) return null;
    final int nights = _dateRange.duration.inDays;
    final double base = property.nightlyRate * nights;
    final double total =
        base +
        property.cleaningFee +
        (base + property.cleaningFee) * property.taxRate;
    final String message =
        'Hi ${property.hostName}, I found ${property.title} on Enkaji. '
        'Is it available from ${_formatDate(_dateRange.start)} to '
        '${_formatDate(_dateRange.end)} for $_guestCount '
        '${_guestCount == 1 ? 'guest' : 'guests'}? The displayed estimate is '
        '${formatPrice(total)} KES. Please confirm availability and the final '
        'price. I have not booked yet.';
    return Uri.https(
      'wa.me',
      '/${phone.replaceFirst('+', '')}',
      <String, String>{'text': message},
    );
  }

  Uri? _phoneUri(Property property) {
    final String? phone = _usableHostPhone(property);
    return phone == null ? null : Uri(scheme: 'tel', path: phone);
  }
}

String _dateForUrl(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

enum _BookingChannel { whatsapp, call, affiliate }

class _BookingOptionsSheet extends StatelessWidget {
  const _BookingOptionsSheet({
    required this.property,
    required this.hasHostContact,
    required this.hasAffiliateLink,
  });

  final Property property;
  final bool hasHostContact;
  final bool hasAffiliateLink;

  @override
  Widget build(BuildContext context) {
    final bool hasOptions = hasHostContact || hasAffiliateLink;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Choose how to book',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              property.title,
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            if (hasHostContact) ...<Widget>[
              _BookingChannelTile(
                icon: Icons.chat_outlined,
                title: 'WhatsApp ${property.hostName}',
                subtitle: 'Ask about availability with your dates and guests',
                onTap: () => Navigator.pop(context, _BookingChannel.whatsapp),
              ),
              const SizedBox(height: 8),
              _BookingChannelTile(
                icon: Icons.call_outlined,
                title: 'Call the host',
                subtitle: 'Confirm availability and the final price directly',
                onTap: () => Navigator.pop(context, _BookingChannel.call),
              ),
              const SizedBox(height: 8),
            ],
            if (hasAffiliateLink)
              _BookingChannelTile(
                icon: Icons.open_in_new,
                title: 'Continue to booking partner',
                subtitle: 'Complete booking and payment on the partner site',
                onTap: () => Navigator.pop(context, _BookingChannel.affiliate),
              ),
            if (!hasOptions)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF5E5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'This listing has no verified host contact or partner checkout configured yet. Add the host’s international phone number or a partner deep link to enable booking.',
                  style: TextStyle(fontSize: 13, height: 1.45),
                ),
              ),
            const SizedBox(height: 14),
            const Text(
              'Enkaji does not confirm availability or take payment. Check the final price, terms, and legitimacy with the host or partner before paying.',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingChannelTile extends StatelessWidget {
  const _BookingChannelTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF6F8F3),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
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

class _BookingSection extends StatelessWidget {
  const _BookingSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.trailing,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: <Widget>[
              Icon(icon, color: AppColors.green, size: 21),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingPriceRow extends StatelessWidget {
  const _BookingPriceRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final double value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: bold ? AppColors.ink : AppColors.muted,
              fontWeight: bold ? FontWeight.w800 : FontWeight.normal,
            ),
          ),
        ),
        Text(
          formatPrice(value),
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

String _formatDate(DateTime date) {
  const List<String> months = <String>[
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
  ];
  return '${months[date.month - 1]} ${date.day}';
}

Property? _propertyFromList(List<Property> properties, String id) {
  for (final Property property in properties) {
    if (property.id == id) return property;
  }
  return null;
}
