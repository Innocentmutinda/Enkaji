import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';
import '../../shared/repositories/property_repository.dart';
import '../../shared/widgets/auto_rotating_property_image.dart';
import '../discovery/discovery_state.dart';

class SavedStaysScreen extends ConsumerWidget {
  const SavedStaysScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DiscoveryState state = ref.watch(discoveryProvider);
    final AsyncValue<List<Property>> catalogAsync =
        ref.watch(propertyCatalogProvider);
    final List<Property> properties = (catalogAsync.value ?? <Property>[])
        .where((Property property) => state.savedIds.contains(property.id))
        .toList();
    return SafeArea(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth > 760;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: wide ? 34 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SizedBox(height: 22),
                    if (catalogAsync.hasError)
                      Text(
                        'Could not load approved listings: ${catalogAsync.error}',
                        style: const TextStyle(
                          color: Color(0xFF9A4A40),
                          fontSize: 11,
                        ),
                      ),
                    if (catalogAsync.isLoading)
                      const LinearProgressIndicator(color: AppColors.green),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Saved stays',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -1,
                                    ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                properties.isEmpty
                                    ? 'Your shortlist is ready when you are.'
                                    : '${properties.length} thoughtful ${properties.length == 1 ? 'option' : 'options'} to compare',
                                style: const TextStyle(color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        if (properties.length > 1)
                          OutlinedButton.icon(
                            onPressed: () => _showComparison(context, properties, state),
                            icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                            label: Text(wide ? 'Compare stays' : 'Compare'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    if (catalogAsync.isLoading)
                      const Expanded(
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.green,
                          ),
                        ),
                      )
                    else if (properties.isEmpty)
                      Expanded(
                        child: Center(
                          child: _SavedEmptyState(
                            onDiscover: () => context.go('/discover'),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: GridView.builder(
                          padding: const EdgeInsets.only(bottom: 20),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: wide
                                ? constraints.maxWidth > 1050
                                    ? 3
                                    : 2
                                : 1,
                            mainAxisExtent: wide ? 360 : 375,
                            crossAxisSpacing: 18,
                            mainAxisSpacing: 18,
                          ),
                          itemCount: properties.length,
                          itemBuilder: (BuildContext context, int index) {
                            final Property property = properties[index];
                            return _SavedPropertyCard(
                              property: property,
                              distance: state.distanceTo(property),
                              onOpen: () => context.push('/property/${property.id}'),
                              onBook: () => context.push('/booking/${property.id}'),
                              onRemove: () => ref
                                  .read(discoveryProvider.notifier)
                                  .removeSaved(property.id),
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

  void _showComparison(
    BuildContext context,
    List<Property> properties,
    DiscoveryState state,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Compare your stays',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: const WidgetStatePropertyAll<Color>(
                    Color(0xFFF4F6F1),
                  ),
                  columns: const <DataColumn>[
                    DataColumn(label: Text('Stay')),
                    DataColumn(label: Text('Per night')),
                    DataColumn(label: Text('Distance')),
                    DataColumn(label: Text('Rating')),
                  ],
                  rows: properties.map((Property property) {
                    return DataRow(
                      cells: <DataCell>[
                        DataCell(
                          SizedBox(
                            width: 150,
                            child: Text(
                              property.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        DataCell(Text(formatPrice(property.nightlyRate))),
                        DataCell(Text(formatDistance(state.distanceTo(property)))),
                        DataCell(Text('★ ${property.rating.toStringAsFixed(2)}')),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedPropertyCard extends StatelessWidget {
  const _SavedPropertyCard({
    required this.property,
    required this.distance,
    required this.onOpen,
    required this.onBook,
    required this.onRemove,
  });

  final Property property;
  final double distance;
  final VoidCallback onOpen;
  final VoidCallback onBook;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              height: 204,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  AutoRotatingPropertyImage(
                    images: property.images,
                    fit: BoxFit.cover,
                    showProgress: false,
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: IconButton.filledTonal(
                      tooltip: 'Remove from saved',
                      onPressed: onRemove,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: .93),
                        foregroundColor: AppColors.green,
                      ),
                      icon: const Icon(Icons.favorite, size: 20),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: _ImageBadge(
                      icon: Icons.near_me_outlined,
                      label: formatDistance(distance),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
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
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const Icon(Icons.star, color: Color(0xFFE6A92C), size: 16),
                        const SizedBox(width: 3),
                        Text(
                          property.rating.toStringAsFixed(2),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      property.neighborhood,
                      style: const TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                    const Spacer(),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: <InlineSpan>[
                                TextSpan(
                                  text: formatPrice(property.nightlyRate),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                  ),
                                ),
                                const TextSpan(
                                  text: ' / night',
                                  style: TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 38,
                          child: FilledButton(
                            onPressed: onBook,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              textStyle: const TextStyle(fontSize: 12),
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

class _ImageBadge extends StatelessWidget {
  const _ImageBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .48),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }
}

class _SavedEmptyState extends StatelessWidget {
  const _SavedEmptyState({required this.onDiscover});

  final VoidCallback onDiscover;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.favorite_border, size: 45, color: AppColors.green),
          const SizedBox(height: 15),
          Text(
            'No saved stays yet',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Swipe right on a place you love and it’ll be waiting here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onDiscover,
            icon: const Icon(Icons.explore_outlined),
            label: const Text('Explore stays'),
          ),
        ],
      ),
    );
  }
}
