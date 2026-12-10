import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';
import '../../shared/repositories/property_repository.dart';
import 'booking_handoffs.dart';

class BookingHandoffScreen extends ConsumerStatefulWidget {
  const BookingHandoffScreen({required this.propertyId, super.key});

  final String propertyId;

  @override
  ConsumerState<BookingHandoffScreen> createState() =>
      _BookingHandoffScreenState();
}

class _BookingHandoffScreenState extends ConsumerState<BookingHandoffScreen> {
  late DateTimeRange _dateRange;
  int _guestCount = 1;
  bool _understandsHandoff = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final DateTime start = DateTime.now().add(const Duration(days: 7));
    final DateTime checkIn = DateTime(start.year, start.month, start.day);
    _dateRange = DateTimeRange(
      start: checkIn,
      end: checkIn.add(const Duration(days: 2)),
    );
  }

  Future<void> _selectDates() async {
    final DateTime today = DateTime.now();
    final DateTimeRange? range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 2),
      initialDateRange: _dateRange,
      helpText: 'Choose your requested dates',
    );
    if (range != null && mounted) setState(() => _dateRange = range);
  }

  Future<void> _selectGuests() async {
    final int? count = await showDialog<int>(
      context: context,
      builder: (BuildContext context) => _GuestPicker(initial: _guestCount),
    );
    if (count != null && mounted) setState(() => _guestCount = count);
  }

  Future<void> _chooseHandoff(Property property) async {
    if (!_understandsHandoff) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please acknowledge that this is not a confirmed booking.',
          ),
        ),
      );
      return;
    }

    final List<BookingHandoffChannel> channels = <BookingHandoffChannel>[
      if (property.hostPhoneE164?.isNotEmpty ?? false)
        BookingHandoffChannel.hostWhatsApp,
      if (property.hostPhoneE164?.isNotEmpty ?? false)
        BookingHandoffChannel.hostCall,
      if (property.affiliateBookingUrl?.isNotEmpty ?? false)
        BookingHandoffChannel.affiliate,
    ];
    if (channels.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No verified host contact or partner link is configured.',
          ),
        ),
      );
      return;
    }

    final BookingHandoffChannel? channel =
        await showModalBottomSheet<BookingHandoffChannel>(
          context: context,
          showDragHandle: true,
          builder: (BuildContext context) =>
              _HandoffOptions(channels: channels, property: property),
        );
    if (channel == null || !mounted) return;

    if (Supabase.instance.client.auth.currentUser == null) {
      final bool? signIn = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('Sign in to save this activity'),
          content: const Text(
            'Sign in before contacting the host or opening partner checkout so this handoff is saved to your account.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sign in'),
            ),
          ],
        ),
      );
      if (signIn == true && mounted) context.push('/auth');
      return;
    }

    setState(() => _sending = true);
    try {
      await recordBookingHandoff(
        property: property,
        channel: channel,
        checkIn: _dateRange.start,
        checkOut: _dateRange.end,
        guestCount: _guestCount,
      );
      final Uri destination = _destination(property, channel);
      final bool opened = await launchUrl(
        destination,
        mode: LaunchMode.externalApplication,
      );
      ref.invalidate(bookingHandoffsProvider);
      if (!mounted) return;
      if (opened) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Handoff saved. Confirm availability and terms directly before paying.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'The handoff was saved, but this device could not open the selected app.',
            ),
          ),
        );
      }
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save or open this handoff: $error')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Uri _destination(Property property, BookingHandoffChannel channel) {
    final String phone =
        property.hostPhoneE164?.replaceAll(RegExp(r'[^0-9+]'), '') ?? '';
    final String message =
        'Hi ${property.hostName}, I found ${property.title} '
        'on Staywise. I am interested in ${_dateOnly(_dateRange.start)} to '
        '${_dateOnly(_dateRange.end)} for $_guestCount guest(s). '
        'The estimated total is ${formatPrice(_estimatedTotal(property))} USD. '
        'Please confirm availability and final terms.';
    return switch (channel) {
      BookingHandoffChannel.hostWhatsApp => Uri.https(
        'wa.me',
        '/${phone.replaceAll('+', '')}',
        <String, String>{'text': message},
      ),
      BookingHandoffChannel.hostCall => Uri(scheme: 'tel', path: phone),
      BookingHandoffChannel.affiliate => _affiliateUri(
        property.affiliateBookingUrl!,
      ),
    };
  }

  Uri _affiliateUri(String raw) {
    final String url = raw
        .replaceAll('{checkin}', _dateOnly(_dateRange.start))
        .replaceAll('{checkout}', _dateOnly(_dateRange.end))
        .replaceAll('{guests}', '$_guestCount')
        .replaceAll('{nights}', '${_dateRange.duration.inDays}');
    final Uri uri = Uri.parse(url);
    if (uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('The partner URL is not a valid HTTPS link.');
    }
    return uri;
  }

  double _estimatedTotal(Property property) {
    final int nights = _dateRange.duration.inDays;
    final double base = property.nightlyRate * nights;
    return base +
        property.cleaningFee +
        (base + property.cleaningFee) * property.taxRate;
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Property>> catalog = ref.watch(
      propertyCatalogProvider,
    );
    final Property? property = propertyById(
      catalog.value ?? const <Property>[],
      widget.propertyId,
    );
    if (property == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Booking options')),
        body: Center(
          child: catalog.isLoading
              ? const CircularProgressIndicator(color: AppColors.green)
              : Text(
                  catalog.hasError
                      ? 'Could not load this stay: ${catalog.error}'
                      : 'This stay is no longer available.',
                  textAlign: TextAlign.center,
                ),
        ),
      );
    }

    final int nights = _dateRange.duration.inDays;
    final double total = _estimatedTotal(property);
    return Scaffold(
      appBar: AppBar(title: const Text('Contact host or partner')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
            children: <Widget>[
              Text(
                'Plan your stay',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                '${property.title} · ${property.neighborhood}',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 20),
              _HandoffSetting(
                title: 'Requested dates',
                subtitle:
                    '${_dateOnly(_dateRange.start)} – ${_dateOnly(_dateRange.end)} · $nights ${nights == 1 ? 'night' : 'nights'}',
                icon: Icons.calendar_month_outlined,
                action: TextButton(
                  onPressed: _selectDates,
                  child: const Text('Change'),
                ),
              ),
              const SizedBox(height: 10),
              _HandoffSetting(
                title: 'Guests',
                subtitle:
                    '$_guestCount ${_guestCount == 1 ? 'guest' : 'guests'}',
                icon: Icons.person_outline,
                action: TextButton(
                  onPressed: _selectGuests,
                  child: const Text('Change'),
                ),
              ),
              const SizedBox(height: 16),
              _PriceEstimate(property: property, nights: nights, total: total),
              const SizedBox(height: 14),
              CheckboxListTile(
                value: _understandsHandoff,
                onChanged: (bool? value) =>
                    setState(() => _understandsHandoff = value ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'I understand this request does not reserve the stay.',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Availability, final price, payment, and cancellation must be confirmed directly with the host or partner.',
                  style: TextStyle(fontSize: 11),
                ),
              ),
              const SizedBox(height: 12),
              const _BookingDisclaimer(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _sending ? null : () => _chooseHandoff(property),
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.open_in_new),
                  label: Text(
                    _sending ? 'Saving handoff…' : 'Choose contact option',
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuestPicker extends StatefulWidget {
  const _GuestPicker({required this.initial});

  final int initial;

  @override
  State<_GuestPicker> createState() => _GuestPickerState();
}

class _GuestPickerState extends State<_GuestPicker> {
  late int _count = widget.initial;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Guests'),
      content: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          const Text('Guests'),
          Row(
            children: <Widget>[
              IconButton(
                onPressed: _count <= 1 ? null : () => setState(() => _count--),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('$_count'),
              IconButton(
                onPressed: _count >= 20 ? null : () => setState(() => _count++),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _count),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _HandoffSetting extends StatelessWidget {
  const _HandoffSetting({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.action,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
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
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          action,
        ],
      ),
    );
  }
}

class _PriceEstimate extends StatelessWidget {
  const _PriceEstimate({
    required this.property,
    required this.nights,
    required this.total,
  });

  final Property property;
  final int nights;
  final double total;

  @override
  Widget build(BuildContext context) {
    final double base = property.nightlyRate * nights;
    final double tax = (base + property.cleaningFee) * property.taxRate;
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: <Widget>[
          _PriceRow(
            label: '${formatPrice(property.nightlyRate)} × $nights nights',
            amount: base,
          ),
          const SizedBox(height: 9),
          _PriceRow(label: 'Cleaning fee', amount: property.cleaningFee),
          const SizedBox(height: 9),
          _PriceRow(label: 'Estimated taxes', amount: tax),
          const Divider(height: 22),
          _PriceRow(label: 'Estimated total', amount: total, bold: true),
          const SizedBox(height: 8),
          const Text(
            'Estimate only. It is not a charge or booking confirmation.',
            style: TextStyle(color: AppColors.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.amount,
    this.bold = false,
  });

  final String label;
  final double amount;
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
          '${formatPrice(amount)} USD',
          style: TextStyle(fontWeight: bold ? FontWeight.w800 : null),
        ),
      ],
    );
  }
}

class _BookingDisclaimer extends StatelessWidget {
  const _BookingDisclaimer();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5E5),
        borderRadius: BorderRadius.circular(15),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, color: Color(0xFF795717)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Staywise records the request, then opens the host or partner contact. It does not check availability, collect payment, or treat a click as a reservation.',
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

class _HandoffOptions extends StatelessWidget {
  const _HandoffOptions({required this.channels, required this.property});

  final List<BookingHandoffChannel> channels;
  final Property property;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Continue with',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            for (final BookingHandoffChannel channel in channels)
              ListTile(
                leading: Icon(switch (channel) {
                  BookingHandoffChannel.hostWhatsApp => Icons.chat_outlined,
                  BookingHandoffChannel.hostCall => Icons.call_outlined,
                  BookingHandoffChannel.affiliate => Icons.open_in_new,
                }),
                title: Text(switch (channel) {
                  BookingHandoffChannel.hostWhatsApp => 'WhatsApp host',
                  BookingHandoffChannel.hostCall => 'Call host',
                  BookingHandoffChannel.affiliate => 'Open booking partner',
                }),
                subtitle: Text(switch (channel) {
                  BookingHandoffChannel.hostWhatsApp =>
                    'Ask ${property.hostName} to confirm availability',
                  BookingHandoffChannel.hostCall =>
                    'Discuss dates and terms directly',
                  BookingHandoffChannel.affiliate =>
                    'Continue on the partner website',
                }),
                onTap: () => Navigator.pop(context, channel),
              ),
            const SizedBox(height: 8),
            const Text(
              'No payment is collected in Staywise.',
              style: TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

String _dateOnly(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';
