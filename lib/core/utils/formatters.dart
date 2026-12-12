import 'dart:math' as math;

String formatPrice(double amount) {
  final int rounded = amount.round();
  final String digits = rounded.abs().toString();
  final String grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (Match _) => ',',
  );
  return 'KSh ${rounded < 0 ? '-' : ''}$grouped';
}

String formatDistance(double distanceKm) {
  if (distanceKm < 1) return '${(distanceKm * 1000).round()} m away';
  return '${distanceKm.toStringAsFixed(1)} km away';
}

double distanceInKm({
  required double latitudeA,
  required double longitudeA,
  required double latitudeB,
  required double longitudeB,
}) {
  const double earthRadiusKm = 6371;
  final double latA = _toRadians(latitudeA);
  final double latB = _toRadians(latitudeB);
  final double deltaLat = _toRadians(latitudeB - latitudeA);
  final double deltaLon = _toRadians(longitudeB - longitudeA);
  final double haversine =
      math.pow(math.sin(deltaLat / 2), 2) +
      math.cos(latA) * math.cos(latB) * math.pow(math.sin(deltaLon / 2), 2);
  return earthRadiusKm *
      2 *
      math.atan2(math.sqrt(haversine), math.sqrt(1 - haversine));
}

double _toRadians(double degrees) => degrees * math.pi / 180;
