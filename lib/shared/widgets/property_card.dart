import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../models/property.dart';
import 'shimmer_placeholder.dart';

class PropertyCard extends StatefulWidget {
  const PropertyCard({
    required this.property,
    required this.distanceKm,
    required this.horizontalOffsetPercentage,
    required this.verticalOffsetPercentage,
    required this.onOpenDetails,
    super.key,
  });

  final Property property;
  final double distanceKm;
  final int horizontalOffsetPercentage;
  final int verticalOffsetPercentage;
  final VoidCallback onOpenDetails;

  @override
  State<PropertyCard> createState() => _PropertyCardState();
}

class _PropertyCardState extends State<PropertyCard>
    with WidgetsBindingObserver {
  int _photoIndex = 0;
  Timer? _photoTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPhotoTimer();
  }

  @override
  void didUpdateWidget(covariant PropertyCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.property.id != widget.property.id ||
        oldWidget.property.images.length != widget.property.images.length) {
      _photoIndex = 0;
      _startPhotoTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPhotoTimer();
    } else {
      _photoTimer?.cancel();
    }
  }

  void _startPhotoTimer() {
    _photoTimer?.cancel();
    if (widget.property.images.length < 2) return;
    _photoTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) _changePhoto(1);
    });
  }

  void _changePhoto(int delta) {
    setState(() {
      _photoIndex =
          (_photoIndex + delta + widget.property.images.length) %
          widget.property.images.length;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _photoTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double horizontalProgress =
        (widget.horizontalOffsetPercentage.abs() / 100).clamp(0, 1).toDouble();
    final double verticalProgress =
        (widget.verticalOffsetPercentage.abs() / 100).clamp(0, 1).toDouble();
    final bool swipingUp = widget.verticalOffsetPercentage < 0;
    final bool swipingRight = widget.horizontalOffsetPercentage > 0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CachedNetworkImage(
            imageUrl: widget.property.images[_photoIndex],
            fit: BoxFit.cover,
            placeholder: (BuildContext context, String url) =>
                const ShimmerPlaceholder(),
            errorWidget: (BuildContext context, String url, Object error) =>
                const ColoredBox(
                  color: Color(0xFFE4E9E1),
                  child: Center(
                    child: Icon(
                      Icons.home_work_outlined,
                      size: 56,
                      color: AppColors.muted,
                    ),
                  ),
                ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.black.withValues(alpha: .28),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withValues(alpha: .04),
                    Colors.black.withValues(alpha: .84),
                  ],
                  stops: const <double>[0, .18, .45, .57, 1],
                ),
              ),
            ),
          ),
          if (widget.property.isDemo)
            Positioned(
              top: 60,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .68),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'DEMO LISTING',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .5,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              children: <Widget>[
                Row(
                  children: List<Widget>.generate(
                    widget.property.images.length,
                    (int i) {
                      return Expanded(
                        child: Container(
                          height: 3,
                          margin: EdgeInsets.only(
                            right: i == widget.property.images.length - 1
                                ? 0
                                : 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(
                              alpha: i == _photoIndex ? 1 : .4,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 13),
                Row(
                  children: <Widget>[
                    _GlassBadge(
                      icon: Icons.near_me_outlined,
                      label: formatDistance(widget.distanceKm),
                    ),
                    const Spacer(),
                    _GlassBadge(
                      icon: Icons.star_rounded,
                      label: widget.property.rating.toStringAsFixed(2),
                      iconColor: const Color(0xFFFFD66B),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _GlassBadge(
                      icon: Icons.home_work_outlined,
                      label: widget.property.type,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Tap-only recognizers let the swiper's horizontal drag win as soon as
          // a finger moves, while preserving intuitive photo-edge taps.
          Positioned(
            left: 0,
            top: 74,
            bottom: 112,
            width: 48,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => _changePhoto(-1),
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            right: 0,
            top: 74,
            bottom: 112,
            width: 48,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => _changePhoto(1),
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            right: 14,
            bottom: 14,
            child: IconButton.filledTonal(
              onPressed: widget.onOpenDetails,
              tooltip: 'View stay details',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: .93),
                foregroundColor: AppColors.ink,
              ),
              icon: const Icon(Icons.info_outline_rounded),
            ),
          ),
          Positioned(
            left: 22,
            right: 68,
            bottom: 25,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      formatPrice(widget.property.nightlyRate),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Padding(
                      padding: EdgeInsets.only(top: 9),
                      child: Text(
                        '/ night',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (widget.property.nightlyRate <
                        widget.property.neighborhoodMedianNightlyRate)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lime,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'GREAT DEAL',
                          style: TextStyle(
                            color: AppColors.green,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .5,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  widget.property.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.property.neighborhood,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 13),
                Wrap(
                  spacing: 7,
                  runSpacing: 6,
                  children: widget.property.amenities.take(3).map((
                    String amenity,
                  ) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .2),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .2),
                        ),
                      ),
                      child: Text(
                        amenity,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          if (horizontalProgress > 0)
            Positioned(
              top: 112,
              left: swipingRight ? 22 : null,
              right: swipingRight ? null : 22,
              child: Transform.rotate(
                angle: swipingRight ? -.15 : .15,
                child: _SwipeStamp(
                  text: swipingRight ? 'SAVE' : 'PASS',
                  color: swipingRight
                      ? const Color(0xFFB8F27C)
                      : const Color(0xFFFF827A),
                  opacity: horizontalProgress,
                ),
              ),
            ),
          if (verticalProgress > 0 && swipingUp)
            Positioned(
              top: 120,
              left: 0,
              right: 0,
              child: Center(
                child: _SwipeStamp(
                  text: 'BOOK NOW',
                  color: const Color(0xFFFFD66B),
                  opacity: verticalProgress,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GlassBadge extends StatelessWidget {
  const _GlassBadge({required this.icon, required this.label, this.iconColor});

  final IconData icon;
  final String label;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .34),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: .22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: iconColor ?? Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SwipeStamp extends StatelessWidget {
  const _SwipeStamp({
    required this.text,
    required this.color,
    required this.opacity,
  });

  final String text;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 3),
          borderRadius: BorderRadius.circular(9),
          color: Colors.black.withValues(alpha: .25),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }
}
