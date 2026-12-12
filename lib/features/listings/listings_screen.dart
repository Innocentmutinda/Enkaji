import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';
import '../../shared/repositories/property_repository.dart';
import '../../shared/widgets/shimmer_placeholder.dart';
import '../discovery/discovery_state.dart';

enum _ListingSort { recommended, lowestPrice, closest }

class ListingsScreen extends ConsumerStatefulWidget {
  const ListingsScreen({super.key});

  @override
  ConsumerState<ListingsScreen> createState() => _ListingsScreenState();
}

class _ListingsScreenState extends ConsumerState<ListingsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _ListingSort _sort = _ListingSort.recommended;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DiscoveryState discovery = ref.watch(discoveryProvider);
    final AsyncValue<List<Property>> propertyCatalog = ref.watch(
      propertyCatalogProvider,
    );
    final List<Property> catalog = propertyCatalog.value ?? <Property>[];
    final List<Property> listings = catalog.where((Property property) {
      final String query = _query.trim().toLowerCase();
      return query.isEmpty ||
          property.title.toLowerCase().contains(query) ||
          property.neighborhood.toLowerCase().contains(query) ||
          property.type.toLowerCase().contains(query) ||
          property.amenities.any(
            (String amenity) => amenity.toLowerCase().contains(query),
          );
    }).toList();
    listings.sort((Property a, Property b) {
      switch (_sort) {
        case _ListingSort.lowestPrice:
          return a.estimatedFirstNightTotal.compareTo(
            b.estimatedFirstNightTotal,
          );
        case _ListingSort.closest:
          return discovery.distanceTo(a).compareTo(discovery.distanceTo(b));
        case _ListingSort.recommended:
          return b.rating.compareTo(a.rating);
      }
    });

    return SafeArea(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth > 760;
          final int columns = constraints.maxWidth > 1100
              ? 3
              : wide
              ? 2
              : 1;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: wide ? 34 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SizedBox(height: 22),
                    Text(
                      'All stays',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${listings.length} places in ${discovery.locationName} · transparent prices, no surprises',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Demo listings use fictional hosts, sample prices, and illustrative photos.',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                    if (propertyCatalog.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Could not load approved listings: ${propertyCatalog.error}',
                          style: const TextStyle(
                            color: Color(0xFF9A4A40),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (String value) =>
                                setState(() => _query = value),
                            decoration: InputDecoration(
                              hintText: 'Search neighborhood, stay, or amenity',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _query = '');
                                      },
                                      icon: const Icon(Icons.close),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        PopupMenuButton<_ListingSort>(
                          tooltip: 'Sort listings',
                          initialValue: _sort,
                          onSelected: (_ListingSort value) =>
                              setState(() => _sort = value),
                          itemBuilder: (BuildContext context) =>
                              const <PopupMenuEntry<_ListingSort>>[
                                PopupMenuItem(
                                  value: _ListingSort.recommended,
                                  child: Text('Top rated'),
                                ),
                                PopupMenuItem(
                                  value: _ListingSort.lowestPrice,
                                  child: Text('Lowest total price'),
                                ),
                                PopupMenuItem(
                                  value: _ListingSort.closest,
                                  child: Text('Closest to me'),
                                ),
                              ],
                          child: Container(
                            height: 54,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: const Row(
                              children: <Widget>[
                                Icon(Icons.swap_vert_rounded, size: 19),
                                SizedBox(width: 6),
                                Text(
                                  'Sort',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: propertyCatalog.isLoading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.green,
                              ),
                            )
                          : listings.isEmpty
                          ? const Center(
                              child: Text(
                                'No stays match that search. Try another area or amenity.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.muted),
                              ),
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.only(bottom: 20),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisExtent: 355,
                                    crossAxisSpacing: 18,
                                    mainAxisSpacing: 18,
                                  ),
                              itemCount: listings.length,
                              itemBuilder: (BuildContext context, int index) {
                                final Property property = listings[index];
                                return _ListingCard(
                                  property: property,
                                  distance: discovery.distanceTo(property),
                                  isSaved: discovery.savedIds.contains(
                                    property.id,
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ListingCard extends ConsumerWidget {
  const _ListingCard({
    required this.property,
    required this.distance,
    required this.isSaved,
  });

  final Property property;
  final double distance;
  final bool isSaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/property/${property.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              height: 180,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  CachedNetworkImage(
                    imageUrl: property.images.first,
                    fit: BoxFit.cover,
                    placeholder: (BuildContext context, String url) =>
                        const ShimmerPlaceholder(),
                    errorWidget:
                        (BuildContext context, String url, Object error) =>
                            const ColoredBox(
                              color: Color(0xFFE4E9E1),
                              child: Center(
                                child: Icon(
                                  Icons.home_work_outlined,
                                  size: 48,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                  ),
                  Positioned(
                    top: 11,
                    right: 11,
                    child: IconButton.filledTonal(
                      tooltip: isSaved ? 'Remove from saved' : 'Save stay',
                      onPressed: () => ref
                          .read(discoveryProvider.notifier)
                          .toggleSaved(property),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: .93),
                        foregroundColor: AppColors.green,
                      ),
                      icon: Icon(
                        isSaved ? Icons.favorite : Icons.favorite_border,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 11,
                    child: _PhotoLabel(
                      icon: Icons.near_me_outlined,
                      text: formatDistance(distance),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            property.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.star,
                          size: 15,
                          color: Color(0xFFE6A92C),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          property.rating.toStringAsFixed(2),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${property.type} · ${property.neighborhood}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${formatPrice(property.nightlyRate)} / night',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '${formatPrice(property.estimatedFirstNightTotal)} first night incl. fees',
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Message host',
                          onPressed: () =>
                              context.push('/conversation/${property.id}'),
                          icon: const Icon(Icons.chat_bubble_outline),
                          color: AppColors.green,
                        ),
                        IconButton(
                          tooltip: 'View stay details',
                          onPressed: () =>
                              context.push('/property/${property.id}'),
                          icon: const Icon(Icons.info_outline_rounded),
                          color: AppColors.green,
                        ),
                        SizedBox(
                          height: 36,
                          child: FilledButton(
                            onPressed: () =>
                                context.push('/booking/${property.id}'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              textStyle: const TextStyle(fontSize: 11),
                            ),
                            child: const Text('Book'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoLabel extends StatelessWidget {
  const _PhotoLabel({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .48),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 10)),
        ],
      ),
    );
  }
}
