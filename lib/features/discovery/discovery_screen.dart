import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/repositories/property_repository.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';
import '../../shared/widgets/property_card.dart';
import 'discovery_state.dart';

class DiscoveryScreen extends ConsumerStatefulWidget {
  const DiscoveryScreen({super.key});

  @override
  ConsumerState<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends ConsumerState<DiscoveryScreen> {
  late final CardSwiperController _swiperController = CardSwiperController();
  bool _deckEnded = false;
  bool _retriedEmptyCatalog = false;

  @override
  void dispose() {
    unawaited(_swiperController.dispose());
    super.dispose();
  }

  void _swipe(CardSwiperDirection direction) {
    _swiperController.swipe(direction);
  }

  void _refreshListings() {
    ref.invalidate(propertyCatalogProvider);
    ref.read(discoveryProvider.notifier).resetDeck();
  }

  Future<void> _openFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (BuildContext context) => const _FilterSheet(),
    );
  }

  Future<void> _detectLocation() async {
    try {
      final String location = await ref
          .read(discoveryProvider.notifier)
          .detectLocation();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Showing stays near $location')));
    } on Object catch (error) {
      if (!mounted) return;
      final String message = error is StateError
          ? error.message
          : 'Could not detect your location: $error';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(
      discoveryProvider.select((DiscoveryState state) => state.deckRevision),
      (int? previous, int next) {
        if (mounted) setState(() => _deckEnded = false);
      },
    );
    final DiscoveryState state = ref.watch(discoveryProvider);
    final AsyncValue<List<Property>> propertyCatalog = ref.watch(
      propertyCatalogProvider,
    );
    if (!_retriedEmptyCatalog &&
        propertyCatalog.hasValue &&
        propertyCatalog.value?.isEmpty == true) {
      _retriedEmptyCatalog = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshListings();
      });
    }
    final List<Property> properties = state.discoverableProperties(
      propertyCatalog.value ?? <Property>[],
    );
    final Size screenSize = MediaQuery.sizeOf(context);
    final bool wide = screenSize.width > 600;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 20),
        child: Column(
          children: <Widget>[
            _DiscoveryHeader(
              location: state.locationName,
              onTapLocation: _detectLocation,
              onOpenFilters: _openFilters,
              savedCount: state.savedIds.length,
            ),
            const SizedBox(height: 13),
            _FilterBar(
              state: state,
              onOpenFilters: _openFilters,
              onSetRadius: (double radius) =>
                  ref.read(discoveryProvider.notifier).setRadius(radius),
            ),
            if (propertyCatalog.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Could not load approved listings from Supabase: ${propertyCatalog.error}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF9A4A40),
                          fontSize: 11,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Retry loading stays',
                      onPressed: _refreshListings,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double deckWidth = wide
                      ? 420
                      : math.min(constraints.maxWidth, 480).toDouble();
                  final double deckHeight = math
                      .min(
                        constraints.maxHeight,
                        wide ? 680 : constraints.maxHeight * .96,
                      )
                      .toDouble();
                  if (propertyCatalog.isLoading) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.green),
                    );
                  }
                  if (properties.isEmpty || _deckEnded) {
                    return Center(
                      child: SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 430),
                          child: _EmptyState(
                            onExpandRadius: () => ref
                                .read(discoveryProvider.notifier)
                                .increaseRadius(),
                            onIncreaseBudget: () => ref
                                .read(discoveryProvider.notifier)
                                .increaseBudget(),
                            onReset: () => ref
                                .read(discoveryProvider.notifier)
                                .resetDeck(),
                            onRefreshListings: _refreshListings,
                          ),
                        ),
                      ),
                    );
                  }
                  return Center(
                    child: SizedBox(
                      width: deckWidth,
                      height: deckHeight,
                      child: Actions(
                        actions: <Type, Action<Intent>>{
                          _DeckSwipeIntent: CallbackAction<_DeckSwipeIntent>(
                            onInvoke: (_DeckSwipeIntent intent) {
                              _swipe(intent.direction);
                              return null;
                            },
                          ),
                          _DeckUndoIntent: CallbackAction<_DeckUndoIntent>(
                            onInvoke: (_DeckUndoIntent intent) {
                              _swiperController.undo();
                              return null;
                            },
                          ),
                        },
                        child: Shortcuts(
                          shortcuts: const <ShortcutActivator, Intent>{
                            SingleActivator(LogicalKeyboardKey.arrowLeft):
                                _DeckSwipeIntent(CardSwiperDirection.left),
                            SingleActivator(LogicalKeyboardKey.arrowRight):
                                _DeckSwipeIntent(CardSwiperDirection.right),
                            SingleActivator(LogicalKeyboardKey.arrowUp):
                                _DeckSwipeIntent(CardSwiperDirection.top),
                            SingleActivator(
                              LogicalKeyboardKey.keyZ,
                              control: true,
                            ): _DeckUndoIntent(),
                            SingleActivator(
                              LogicalKeyboardKey.keyZ,
                              meta: true,
                            ): _DeckUndoIntent(),
                          },
                          child: Focus(
                            autofocus: wide,
                            child: CardSwiper(
                              key: ValueKey<int>(state.deckRevision),
                              controller: _swiperController,
                              cardsCount: properties.length,
                              numberOfCardsDisplayed: math.min(
                                3,
                                properties.length,
                              ),
                              backCardOffset: const Offset(0, 35),
                              scale: .92,
                              isLoop: false,
                              showBackCardOnUndo: true,
                              onEnd: () {
                                if (mounted) setState(() => _deckEnded = true);
                              },
                              allowedSwipeDirection:
                                  const AllowedSwipeDirection.only(
                                    left: true,
                                    right: true,
                                    up: true,
                                  ),
                              cardBuilder:
                                  (
                                    BuildContext context,
                                    int index,
                                    int horizontalOffsetPercentage,
                                    int verticalOffsetPercentage,
                                  ) {
                                    final Property property = properties[index];
                                    return PropertyCard(
                                      key: ValueKey<String>(property.id),
                                      property: property,
                                      distanceKm: state.distanceTo(property),
                                      horizontalOffsetPercentage:
                                          horizontalOffsetPercentage,
                                      verticalOffsetPercentage:
                                          verticalOffsetPercentage,
                                      onOpenDetails: () => context.push(
                                        '/property/${property.id}',
                                      ),
                                    );
                                  },
                              onSwipe:
                                  (
                                    int previousIndex,
                                    int? currentIndex,
                                    CardSwiperDirection direction,
                                  ) {
                                    final Property property =
                                        properties[previousIndex];
                                    ref
                                        .read(discoveryProvider.notifier)
                                        .recordSwipe(property, direction);
                                    if (direction ==
                                        CardSwiperDirection.right) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '${property.title} saved',
                                          ),
                                          duration: const Duration(
                                            milliseconds: 1500,
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    } else if (direction ==
                                        CardSwiperDirection.top) {
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                            if (mounted) {
                                              context.push(
                                                '/property/${property.id}',
                                              );
                                            }
                                          });
                                    }
                                    return true;
                                  },
                              onUndo:
                                  (
                                    int? previousIndex,
                                    int currentIndex,
                                    CardSwiperDirection direction,
                                  ) => ref
                                      .read(discoveryProvider.notifier)
                                      .undoSwipe(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            _ActionDock(
              onUndo: () => _swiperController.undo(),
              onPass: () => _swipe(CardSwiperDirection.left),
              onInstantBook: () => _swipe(CardSwiperDirection.top),
              onSave: () => _swipe(CardSwiperDirection.right),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _DeckSwipeIntent extends Intent {
  const _DeckSwipeIntent(this.direction);

  final CardSwiperDirection direction;
}

class _DeckUndoIntent extends Intent {
  const _DeckUndoIntent();
}

class _DiscoveryHeader extends StatelessWidget {
  const _DiscoveryHeader({
    required this.location,
    required this.onTapLocation,
    required this.onOpenFilters,
    required this.savedCount,
  });

  final String location;
  final VoidCallback onTapLocation;
  final VoidCallback onOpenFilters;
  final int savedCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Find your somewhere',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 3),
                InkWell(
                  onTap: onTapLocation,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: AppColors.green,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.my_location,
                          size: 12,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Filters',
            onPressed: onOpenFilters,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppColors.line),
              fixedSize: const Size(46, 46),
            ),
            icon: const Icon(Icons.tune_rounded),
          ),
          if (savedCount > 0) ...<Widget>[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2EA),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.favorite, size: 14, color: AppColors.green),
                  const SizedBox(width: 5),
                  Text(
                    '$savedCount',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.state,
    required this.onOpenFilters,
    required this.onSetRadius,
  });

  final DiscoveryState state;
  final VoidCallback onOpenFilters;
  final ValueChanged<double> onSetRadius;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: InkWell(
            onTap: onOpenFilters,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: 43,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2EA),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(
                    Icons.payments_outlined,
                    size: 16,
                    color: AppColors.green,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      'Under ${formatPrice(state.maxNightlyPrice)}/night',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.green,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 17,
                    color: AppColors.green,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 9),
        for (final double radius in <double>[50, 250, 1000])
          Padding(
            padding: EdgeInsets.only(right: radius == 15 ? 0 : 6),
            child: _RadiusChip(
              radius: radius,
              selected: state.radiusKm == radius,
              onTap: () => onSetRadius(radius),
            ),
          ),
      ],
    );
  }
}

class _RadiusChip extends StatelessWidget {
  const _RadiusChip({
    required this.radius,
    required this.selected,
    required this.onTap,
  });

  final double radius;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        height: 43,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink : Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: selected ? AppColors.ink : AppColors.line),
        ),
        alignment: Alignment.center,
        child: Text(
          '${radius.toStringAsFixed(0)} km',
          style: TextStyle(
            color: selected ? Colors.white : AppColors.ink,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ActionDock extends StatelessWidget {
  const _ActionDock({
    required this.onUndo,
    required this.onPass,
    required this.onInstantBook,
    required this.onSave,
  });

  final VoidCallback onUndo;
  final VoidCallback onPass;
  final VoidCallback onInstantBook;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          _DockButton(
            label: 'Rewind',
            icon: Icons.replay_rounded,
            size: 46,
            color: const Color(0xFFEDEAF7),
            iconColor: const Color(0xFF7662AD),
            onPressed: onUndo,
          ),
          const SizedBox(width: 14),
          _DockButton(
            label: 'Pass',
            icon: Icons.close_rounded,
            size: 56,
            color: const Color(0xFFFFECE8),
            iconColor: const Color(0xFFE66D5D),
            onPressed: onPass,
          ),
          const SizedBox(width: 14),
          _DockButton(
            label: 'Instant book',
            icon: Icons.bolt_rounded,
            size: 56,
            color: const Color(0xFFFFF3D8),
            iconColor: const Color(0xFFCC8A13),
            onPressed: onInstantBook,
          ),
          const SizedBox(width: 14),
          _DockButton(
            label: 'Save',
            icon: Icons.favorite_rounded,
            size: 56,
            color: const Color(0xFFE4F2E6),
            iconColor: AppColors.green,
            onPressed: onSave,
          ),
        ],
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.label,
    required this.icon,
    required this.size,
    required this.color,
    required this.iconColor,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final double size;
  final Color color;
  final Color iconColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: Icon(icon, size: size * .48, color: iconColor),
        ),
      ),
    );
  }
}

class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DiscoveryState state = ref.watch(discoveryProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Make it your kind of stay',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Max nightly price',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  'Under ${formatPrice(state.maxNightlyPrice)}',
                  style: const TextStyle(
                    color: AppColors.green,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            Slider(
              value: state.maxNightlyPrice.clamp(2000, 30000).toDouble(),
              min: 2000,
              max: 30000,
              divisions: 14,
              activeColor: AppColors.green,
              label: formatPrice(state.maxNightlyPrice),
              onChanged: (double value) =>
                  ref.read(discoveryProvider.notifier).setBudget(value),
            ),
            const SizedBox(height: 12),
            const Text(
              'Search radius',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 9,
              children: <double>[50, 250, 500, 1000].map((double radius) {
                return ChoiceChip(
                  label: Text('${radius.toStringAsFixed(0)} km'),
                  selected: state.radiusKm == radius,
                  selectedColor: const Color(0xFFEAF2EA),
                  onSelected: (_) =>
                      ref.read(discoveryProvider.notifier).setRadius(radius),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Show stays'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.onExpandRadius,
    required this.onIncreaseBudget,
    required this.onReset,
    required this.onRefreshListings,
  });

  final VoidCallback onExpandRadius;
  final VoidCallback onIncreaseBudget;
  final VoidCallback onReset;
  final VoidCallback onRefreshListings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: Color(0xFFEAF2EA),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.travel_explore,
              size: 32,
              color: AppColors.green,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'That’s all for now',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'Try a wider search or refresh your deck to see more affordable stays.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onRefreshListings,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh stays'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onExpandRadius,
              icon: const Icon(Icons.radar),
              label: const Text('Expand search radius'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onIncreaseBudget,
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Raise nightly budget'),
            ),
          ),
          TextButton.icon(
            onPressed: onReset,
            icon: const Icon(Icons.refresh),
            label: const Text('Reset dismissed stays'),
          ),
        ],
      ),
    );
  }
}
