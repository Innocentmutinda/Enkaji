import 'package:enkaji/features/discovery/discovery_screen.dart';
import 'package:enkaji/features/listings/listings_screen.dart';
import 'package:enkaji/shared/models/property.dart';
import 'package:enkaji/shared/repositories/property_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('shows an approved stay in the discovery swipe deck', (
    WidgetTester tester,
  ) async {
    final Property property = _sampleProperty();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          propertyCatalogProvider.overrideWith(
            (Ref ref) async => <Property>[property],
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: DiscoveryScreen())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(property.title), findsOneWidget);
  });

  testWidgets('tapping a listing card opens its stay details', (
    WidgetTester tester,
  ) async {
    final Property property = _sampleProperty();
    final GoRouter router = GoRouter(
      initialLocation: '/listings',
      routes: <RouteBase>[
        GoRoute(
          path: '/listings',
          builder: (BuildContext context, GoRouterState state) =>
              const ListingsScreen(),
        ),
        GoRoute(
          path: '/property/:id',
          builder: (BuildContext context, GoRouterState state) =>
              Text('Details for ${state.pathParameters['id']}'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          propertyCatalogProvider.overrideWith(
            (Ref ref) async => <Property>[property],
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text(property.title));
    await tester.pumpAndSettle();

    expect(find.text('Details for ${property.id}'), findsOneWidget);
  });
}

Property _sampleProperty() {
  return const Property(
    id: 'demo-stay',
    title: 'Demo | Kilimani Garden Studio',
    neighborhood: 'Kilimani, Nairobi',
    type: 'Studio',
    nightlyRate: 6500,
    cleaningFee: 0,
    taxRate: 0,
    neighborhoodMedianNightlyRate: 8000,
    rating: 4.8,
    reviewCount: 20,
    latitude: -1.2895,
    longitude: 36.7870,
    images: <String>['https://example.com/demo.jpg'],
    amenities: <String>['Wi-Fi'],
    hostName: 'Demo Host',
    hostInitials: 'DH',
    description: 'A fictional sample stay for product demonstration.',
    houseRules: <String>['Demo only'],
    isDemo: true,
  );
}
