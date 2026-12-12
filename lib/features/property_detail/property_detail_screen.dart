import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';
import '../../shared/widgets/directions_button.dart';
import '../../shared/widgets/shimmer_placeholder.dart';
import '../../shared/repositories/property_repository.dart';
import '../discovery/discovery_state.dart';

class PropertyDetailScreen extends ConsumerStatefulWidget {
  const PropertyDetailScreen({required this.propertyId, super.key});

  final String propertyId;

  @override
  ConsumerState<PropertyDetailScreen> createState() =>
      _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends ConsumerState<PropertyDetailScreen>
    with WidgetsBindingObserver {
  final PageController _galleryController = PageController();
  Timer? _galleryTimer;
  int _currentPhoto = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startGalleryTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startGalleryTimer();
    } else {
      _galleryTimer?.cancel();
    }
  }

  void _startGalleryTimer() {
    _galleryTimer?.cancel();
    _galleryTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      final Property? property = _propertyFromList(
        ref.read(propertyCatalogProvider).value ?? const <Property>[],
        widget.propertyId,
      );
      if (!mounted || property == null || !_galleryController.hasClients) {
        return;
      }
      final int nextPhoto = (_currentPhoto + 1) % property.images.length;
      _galleryController.animateToPage(
        nextPhoto,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _galleryTimer?.cancel();
    _galleryController.dispose();
    super.dispose();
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
        appBar: AppBar(title: const Text('Stay details')),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stay details'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Save stay',
            onPressed: () =>
                ref.read(discoveryProvider.notifier).toggleSaved(property),
            icon: Icon(
              ref.watch(discoveryProvider).savedIds.contains(property.id)
                  ? Icons.favorite
                  : Icons.favorite_border,
              color: AppColors.green,
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth > 760;
          final Widget content = _DetailContent(
            property: property,
            galleryController: _galleryController,
            currentPhoto: _currentPhoto,
            onPhotoChanged: (int value) =>
                setState(() => _currentPhoto = value),
          );
          return Column(
            children: <Widget>[
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1050),
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(flex: 6, child: content),
                              const SizedBox(width: 28),
                              Expanded(
                                flex: 4,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.only(top: 18),
                                  child: _ReservationSummary(
                                    property: property,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : content,
                  ),
                ),
              ),
              if (!wide)
                _StickyReserveBar(
                  property: property,
                  onReserve: () => context.push('/booking/${property.id}'),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DetailContent extends StatelessWidget {
  const _DetailContent({
    required this.property,
    required this.galleryController,
    required this.currentPhoto,
    required this.onPhotoChanged,
  });

  final Property property;
  final PageController galleryController;
  final int currentPhoto;
  final ValueChanged<int> onPhotoChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _PhotoGallery(
            property: property,
            controller: galleryController,
            currentPhoto: currentPhoto,
            onPhotoChanged: onPhotoChanged,
          ),
          if (property.isDemo) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3D6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Demo listing — this property, host, price, and photos are illustrative only.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 23),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      property.title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.8,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${property.type} · ${property.neighborhood}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.star, color: Color(0xFFE6A92C), size: 17),
                    const SizedBox(width: 4),
                    Text(
                      property.rating.toStringAsFixed(2),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(color: AppColors.line),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFFEAF2EA),
                child: Text(
                  property.hostInitials,
                  style: const TextStyle(
                    color: AppColors.green,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Hosted by ${property.hostName}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Welcoming host · Quick replies',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.verified_outlined, color: AppColors.green),
            ],
          ),
          const SizedBox(height: 13),
          OutlinedButton.icon(
            onPressed: () => context.push('/conversation/${property.id}'),
            icon: const Icon(Icons.chat_bubble_outline, size: 18),
            label: Text('Message ${property.hostName.split(' ').first}'),
          ),
          const SizedBox(height: 20),
          Text(
            property.description,
            style: const TextStyle(color: AppColors.muted, height: 1.65),
          ),
          const SizedBox(height: 24),
          const _SectionTitle(title: 'What this place offers'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: property.amenities.map((String amenity) {
              return _AmenityTile(amenity: amenity);
            }).toList(),
          ),
          const SizedBox(height: 25),
          const _SectionTitle(title: 'A little about the area'),
          const SizedBox(height: 12),
          InkWell(
            onTap: () => context.push('/navigation/${property.id}'),
            borderRadius: BorderRadius.circular(18),
            child: _MapPreview(property: property),
          ),
          const SizedBox(height: 9),
          Text(
            '${property.neighborhood}, Kenya',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          DirectionsButton(property: property),
          const SizedBox(height: 24),
          const _SectionTitle(title: 'House rules'),
          const SizedBox(height: 12),
          ...property.houseRules.map(
            (String rule) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: AppColors.green,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      rule,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 25),
          _PriceBreakdown(property: property, nights: 1),
        ],
      ),
    );
  }
}

class _PhotoGallery extends StatelessWidget {
  const _PhotoGallery({
    required this.property,
    required this.controller,
    required this.currentPhoto,
    required this.onPhotoChanged,
  });

  final Property property;
  final PageController controller;
  final int currentPhoto;
  final ValueChanged<int> onPhotoChanged;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.45,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            PageView.builder(
              controller: controller,
              itemCount: property.images.length,
              onPageChanged: onPhotoChanged,
              itemBuilder: (BuildContext context, int index) {
                return CachedNetworkImage(
                  imageUrl: property.images[index],
                  fit: BoxFit.cover,
                  placeholder: (BuildContext context, String url) =>
                      const ShimmerPlaceholder(),
                  errorWidget:
                      (BuildContext context, String url, Object error) =>
                          const ColoredBox(
                            color: Color(0xFFE4E9E1),
                            child: Icon(
                              Icons.home_work_outlined,
                              size: 54,
                              color: AppColors.muted,
                            ),
                          ),
                );
              },
            ),
            Positioned(
              top: 13,
              left: 13,
              right: 13,
              child: Row(
                children: List<Widget>.generate(property.images.length, (
                  int i,
                ) {
                  return Expanded(
                    child: Container(
                      height: 3,
                      margin: EdgeInsets.only(
                        right: i == property.images.length - 1 ? 0 : 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(
                          alpha: i == currentPhoto ? 1 : .45,
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Positioned(
              bottom: 13,
              right: 13,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${currentPhoto + 1} / ${property.images.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w800),
    );
  }
}

class _AmenityTile extends StatelessWidget {
  const _AmenityTile({required this.amenity});

  final String amenity;

  IconData get _icon {
    final String normalized = amenity.toLowerCase();
    if (normalized.contains('wi-fi')) return Icons.wifi_rounded;
    if (normalized.contains('kitchen')) return Icons.kitchen_outlined;
    if (normalized.contains('workspace') || normalized.contains('desk')) {
      return Icons.work_outline;
    }
    if (normalized.contains('check-in')) return Icons.key_outlined;
    if (normalized.contains('parking')) return Icons.local_parking_outlined;
    if (normalized.contains('garden') || normalized.contains('patio')) {
      return Icons.yard_outlined;
    }
    return Icons.check_circle_outline;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(_icon, size: 17, color: AppColors.green),
          const SizedBox(width: 8),
          Text(amenity, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

class _MapPreview extends StatelessWidget {
  const _MapPreview({required this.property});

  final Property property;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 154,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFE6EEE3),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: CustomPaint(painter: _MapPainter())),
          Center(
            child: Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: AppColors.green,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.home_rounded,
                color: Colors.white,
                size: 21,
              ),
            ),
          ),
          Positioned(
            left: 13,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                '${property.neighborhood} · Kenya',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint road = Paint()
      ..color = Colors.white.withValues(alpha: .85)
      ..strokeWidth = 12
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final Paint minorRoad = Paint()
      ..color = Colors.white.withValues(alpha: .65)
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke;
    final Path major = Path()
      ..moveTo(-10, size.height * .73)
      ..cubicTo(
        size.width * .28,
        size.height * .55,
        size.width * .58,
        size.height * .94,
        size.width + 10,
        size.height * .48,
      )
      ..moveTo(size.width * .18, -10)
      ..cubicTo(
        size.width * .28,
        size.height * .36,
        size.width * .1,
        size.height * .65,
        size.width * .36,
        size.height + 10,
      )
      ..moveTo(size.width * .82, -10)
      ..cubicTo(
        size.width * .63,
        size.height * .33,
        size.width * .91,
        size.height * .65,
        size.width * .68,
        size.height + 10,
      );
    canvas.drawPath(major, road);
    for (double y = 22; y < size.height; y += 38) {
      final Path line = Path()
        ..moveTo(0, y)
        ..lineTo(size.width, y - 12);
      canvas.drawPath(line, minorRoad);
    }
    for (double x = 25; x < size.width; x += 45) {
      final Path line = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 25, size.height);
      canvas.drawPath(line, minorRoad);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PriceBreakdown extends StatelessWidget {
  const _PriceBreakdown({required this.property, required this.nights});

  final Property property;
  final int nights;

  @override
  Widget build(BuildContext context) {
    final double base = property.nightlyRate * nights;
    final double taxes = (base + property.cleaningFee) * property.taxRate;
    final double total = base + property.cleaningFee + taxes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _SectionTitle(title: 'Transparent pricing'),
        const SizedBox(height: 13),
        _PriceRow(
          label:
              '${formatPrice(property.nightlyRate)} × $nights ${nights == 1 ? 'night' : 'nights'}',
          amount: base,
        ),
        const SizedBox(height: 9),
        _PriceRow(label: 'Cleaning fee', amount: property.cleaningFee),
        const SizedBox(height: 9),
        _PriceRow(label: 'Taxes', amount: taxes),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 13),
          child: Divider(color: AppColors.line),
        ),
        _PriceRow(label: 'Total', amount: total, bold: true),
        const SizedBox(height: 5),
        const Text(
          'Rates shown are sample estimates. Final price depends on dates.',
          style: TextStyle(color: AppColors.muted, fontSize: 11),
        ),
      ],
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
          formatPrice(amount),
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ReservationSummary extends StatelessWidget {
  const _ReservationSummary({required this.property});

  final Property property;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.line),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  formatPrice(property.nightlyRate),
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 5, bottom: 4),
                  child: Text(
                    '/ night',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _PriceBreakdown(property: property, nights: 1),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => context.push('/booking/${property.id}'),
                child: const Text('Choose booking option'),
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'Payment and final terms are handled externally',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StickyReserveBar extends StatelessWidget {
  const _StickyReserveBar({required this.property, required this.onReserve});

  final Property property;
  final VoidCallback onReserve;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 13, 20, 13),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '${formatPrice(property.nightlyRate)} / night',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Fees shown before booking',
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: onReserve,
            child: const Text('Choose booking option'),
          ),
        ],
      ),
    );
  }
}

Property? _propertyFromList(List<Property> properties, String id) {
  for (final Property property in properties) {
    if (property.id == id) return property;
  }
  return null;
}
