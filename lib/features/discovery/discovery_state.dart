import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/utils/formatters.dart';
import '../../shared/models/property.dart';

class SwipeRecord {
  const SwipeRecord(this.propertyId, this.direction);

  final String propertyId;
  final CardSwiperDirection direction;
}

class DiscoveryState {
  const DiscoveryState({
    this.maxNightlyPrice = 30000,
    this.radiusKm = 1000,
    this.locationName = 'Nairobi, Kenya',
    this.latitude = -1.2921,
    this.longitude = 36.8219,
    this.savedIds = const <String>{},
    this.seenIds = const <String>{},
    this.history = const <SwipeRecord>[],
    this.deckRevision = 0,
  });

  final double maxNightlyPrice;
  final double radiusKm;
  final String locationName;
  final double latitude;
  final double longitude;
  final Set<String> savedIds;
  final Set<String> seenIds;
  final List<SwipeRecord> history;
  final int deckRevision;

  DiscoveryState copyWith({
    double? maxNightlyPrice,
    double? radiusKm,
    String? locationName,
    double? latitude,
    double? longitude,
    Set<String>? savedIds,
    Set<String>? seenIds,
    List<SwipeRecord>? history,
    int? deckRevision,
  }) {
    return DiscoveryState(
      maxNightlyPrice: maxNightlyPrice ?? this.maxNightlyPrice,
      radiusKm: radiusKm ?? this.radiusKm,
      locationName: locationName ?? this.locationName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      savedIds: savedIds ?? this.savedIds,
      seenIds: seenIds ?? this.seenIds,
      history: history ?? this.history,
      deckRevision: deckRevision ?? this.deckRevision,
    );
  }

  List<Property> discoverableProperties(List<Property> properties) {
    final List<(Property, double, double)> candidates = properties
        .map((Property property) {
          final double distance = distanceInKm(
            latitudeA: latitude,
            longitudeA: longitude,
            latitudeB: property.latitude,
            longitudeB: property.longitude,
          );
          return (property, distance, property.estimatedFirstNightTotal);
        })
        .where(
          ((Property, double, double) entry) =>
              entry.$2 <= radiusKm && entry.$1.nightlyRate <= maxNightlyPrice,
        )
        .toList();
    candidates.sort((a, b) {
      final double scoreA =
          (a.$2 / radiusKm) * .58 + (a.$3 / maxNightlyPrice) * .42;
      final double scoreB =
          (b.$2 / radiusKm) * .58 + (b.$3 / maxNightlyPrice) * .42;
      return scoreA.compareTo(scoreB);
    });
    return candidates
        .map(((Property, double, double) item) => item.$1)
        .toList();
  }

  double distanceTo(Property property) => distanceInKm(
    latitudeA: latitude,
    longitudeA: longitude,
    latitudeB: property.latitude,
    longitudeB: property.longitude,
  );
}

final NotifierProvider<DiscoveryController, DiscoveryState> discoveryProvider =
    NotifierProvider<DiscoveryController, DiscoveryState>(
      DiscoveryController.new,
    );

class DiscoveryController extends Notifier<DiscoveryState> {
  @override
  DiscoveryState build() => const DiscoveryState();

  void recordSwipe(Property property, CardSwiperDirection direction) {
    final Set<String> saved = {...state.savedIds};
    if (direction == CardSwiperDirection.right) saved.add(property.id);
    state = state.copyWith(
      savedIds: saved,
      seenIds: {...state.seenIds, property.id},
      history: [...state.history, SwipeRecord(property.id, direction)],
    );
  }

  bool undoSwipe() {
    if (state.history.isEmpty) return false;
    final SwipeRecord last = state.history.last;
    final Set<String> saved = {...state.savedIds};
    if (last.direction == CardSwiperDirection.right)
      saved.remove(last.propertyId);
    state = state.copyWith(
      savedIds: saved,
      seenIds: {...state.seenIds}..remove(last.propertyId),
      history: state.history.sublist(0, state.history.length - 1),
    );
    return true;
  }

  void toggleSaved(Property property) {
    final Set<String> updated = {...state.savedIds};
    if (!updated.add(property.id)) updated.remove(property.id);
    state = state.copyWith(savedIds: updated);
  }

  void removeSaved(String propertyId) {
    state = state.copyWith(savedIds: {...state.savedIds}..remove(propertyId));
  }

  void setBudget(double budget) {
    if (budget == state.maxNightlyPrice) return;
    state = state.copyWith(
      maxNightlyPrice: budget,
      history: <SwipeRecord>[],
      deckRevision: state.deckRevision + 1,
    );
  }

  void setRadius(double radius) {
    if (radius == state.radiusKm) return;
    state = state.copyWith(
      radiusKm: radius,
      history: <SwipeRecord>[],
      deckRevision: state.deckRevision + 1,
    );
  }

  void increaseRadius() {
    final double nextRadius = state.radiusKm < 50
        ? 50
        : state.radiusKm < 250
        ? 250
        : state.radiusKm < 500
        ? 500
        : 1000;
    state = state.copyWith(
      radiusKm: nextRadius,
      history: <SwipeRecord>[],
      deckRevision: state.deckRevision + 1,
    );
  }

  void increaseBudget() {
    state = state.copyWith(
      maxNightlyPrice: state.maxNightlyPrice + 5000,
      history: <SwipeRecord>[],
      deckRevision: state.deckRevision + 1,
    );
  }

  void resetDeck() {
    state = state.copyWith(
      seenIds: <String>{},
      history: <SwipeRecord>[],
      deckRevision: state.deckRevision + 1,
    );
  }

  Future<String> detectLocation() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw StateError('Turn on location services to find stays near you.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError('Location access was not granted.');
    }

    final Position position = await Geolocator.getCurrentPosition();
    final List<Placemark> placemarks = await Geocoding()
        .placemarkFromCoordinates(position.latitude, position.longitude);
    final Placemark? place = placemarks.isEmpty ? null : placemarks.first;
    final String city =
        place?.locality ?? place?.subAdministrativeArea ?? 'Nearby';
    final String region = place?.administrativeArea ?? '';
    state = state.copyWith(
      latitude: position.latitude,
      longitude: position.longitude,
      locationName: region.isEmpty ? city : '$city, $region',
      history: <SwipeRecord>[],
      deckRevision: state.deckRevision + 1,
    );
    return state.locationName;
  }
}
