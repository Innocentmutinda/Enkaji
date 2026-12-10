import 'package:flutter_test/flutter_test.dart';

import 'package:staywise/core/utils/formatters.dart';
import 'package:staywise/features/discovery/discovery_state.dart';
import 'package:staywise/features/discovery/property_data.dart';

void main() {
  group('location and pricing helpers', () {
    test('calculates a known distance between Portland and Seattle', () {
      final double distance = distanceInKm(
        latitudeA: 45.5231,
        longitudeA: -122.6765,
        latitudeB: 47.6062,
        longitudeB: -122.3321,
      );

      expect(distance, closeTo(234, 2));
    });

    test('formats distance and whole-dollar prices', () {
      expect(formatDistance(.45), '450 m away');
      expect(formatDistance(1.8), '1.8 km away');
      expect(formatPrice(28), '\$28');
    });

    test('includes taxes in transparent nightly price', () {
      expect(sampleProperties.first.totalPerNight, closeTo(38.08, .001));
    });
  });

  group('discovery data', () {
    test('provides twelve listings', () {
      expect(sampleProperties, hasLength(12));
    });

    test('ranks affordable and nearby properties ahead of distant options', () {
      const DiscoveryState state = DiscoveryState();
      final List<String> rankedIds = state
          .discoverableProperties(sampleProperties)
          .map((property) => property.id)
          .toList();

      expect(rankedIds, isNotEmpty);
      final List<double> scores = state
          .discoverableProperties(sampleProperties)
          .map(
            (property) =>
                (state.distanceTo(property) / state.radiusKm) * .58 +
                (property.estimatedFirstNightTotal / 100) * .42,
          )
          .toList();
      expect(
        List<bool>.generate(
          scores.length - 1,
          (int index) => scores[index] <= scores[index + 1],
        ).every((bool isSorted) => isSorted),
        isTrue,
      );
      expect(
        state
            .discoverableProperties(sampleProperties)
            .every(
              (property) =>
                  property.nightlyRate <= state.maxNightlyPrice &&
                  state.distanceTo(property) <= state.radiusKm,
            ),
        isTrue,
      );
    });

    test('respects budget and radius filters', () {
      const DiscoveryState state = DiscoveryState(
        maxNightlyPrice: 30,
        radiusKm: 5,
      );
      final List<PropertyResult> results = state
          .discoverableProperties(sampleProperties)
          .map(
            (property) => (
              price: property.nightlyRate,
              distance: state.distanceTo(property),
            ),
          )
          .toList();

      expect(results, isNotEmpty);
      expect(results.every((result) => result.price <= 30), isTrue);
      expect(results.every((result) => result.distance <= 5), isTrue);
    });
  });
}

typedef PropertyResult = ({double price, double distance});
