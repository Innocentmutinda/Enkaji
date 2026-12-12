import 'package:flutter_test/flutter_test.dart';

import 'package:enkaji/core/utils/formatters.dart';
import 'package:enkaji/features/discovery/discovery_state.dart';
import 'package:enkaji/shared/models/property.dart';

void main() {
  group('location and pricing helpers', () {
    test('calculates a known distance between Nairobi and Mombasa', () {
      final double distance = distanceInKm(
        latitudeA: -1.2921,
        longitudeA: 36.8219,
        latitudeB: -4.0435,
        longitudeB: 39.6682,
      );

      expect(distance, closeTo(440, 5));
    });

    test('formats distance and Kenyan shilling prices', () {
      expect(formatDistance(.45), '450 m away');
      expect(formatDistance(1.8), '1.8 km away');
      expect(formatPrice(2800), 'KSh 2,800');
      expect(formatPrice(1250000), 'KSh 1,250,000');
    });
  });

  test('filters stays by Kenya-wide radius and nightly KES budget', () {
    const DiscoveryState state = DiscoveryState(
      maxNightlyPrice: 10000,
      radiusKm: 1000,
    );
    final List<Property> results = state.discoverableProperties(<Property>[
      _property(id: 'nairobi', latitude: -1.30, longitude: 36.82, price: 8000),
      _property(id: 'mombasa', latitude: -4.04, longitude: 39.67, price: 9000),
      _property(
        id: 'over-budget',
        latitude: -1.30,
        longitude: 36.82,
        price: 12000,
      ),
    ]);

    expect(results.map((Property property) => property.id), <String>[
      'nairobi',
      'mombasa',
    ]);
  });

  test('reads the explicit demo flag from Supabase listings', () {
    final Property property = Property.fromSupabase(<String, dynamic>{
      'id': 'demo-stay',
      'title': 'Nairobi Sample Stay',
      'neighborhood': 'Nairobi',
      'property_type': 'Apartment',
      'description': 'A fictional sample stay for product demonstration.',
      'nightly_rate': 6500,
      'cleaning_fee': 0,
      'tax_rate': 0,
      'neighborhood_median_nightly_rate': 8000,
      'rating': 4.8,
      'review_count': 10,
      'latitude': -1.2921,
      'longitude': 36.8219,
      'images': <String>['https://example.com/demo.jpg'],
      'amenities': <String>[],
      'house_rules': <String>[],
      'host_name': 'Demo Host',
      'is_demo': true,
    });

    expect(property.isDemo, isTrue);
  });
}

Property _property({
  required String id,
  required double latitude,
  required double longitude,
  required double price,
}) {
  return Property(
    id: id,
    title: id,
    neighborhood: 'Kenya',
    type: 'Guesthouse',
    nightlyRate: price,
    cleaningFee: 0,
    taxRate: 0,
    neighborhoodMedianNightlyRate: price,
    rating: 4.8,
    reviewCount: 20,
    latitude: latitude,
    longitude: longitude,
    images: const <String>['https://example.com/demo.jpg'],
    amenities: const <String>[],
    hostName: 'Demo Host',
    hostInitials: 'DH',
    description: 'A sample stay for testing location and price filters.',
    houseRules: const <String>[],
  );
}
