class Property {
  const Property({
    required this.id,
    required this.title,
    required this.neighborhood,
    required this.type,
    required this.nightlyRate,
    required this.cleaningFee,
    required this.taxRate,
    required this.neighborhoodMedianNightlyRate,
    required this.rating,
    required this.reviewCount,
    required this.latitude,
    required this.longitude,
    required this.images,
    required this.amenities,
    required this.hostName,
    required this.hostInitials,
    required this.description,
    required this.houseRules,
    this.isDemo = false,
    this.ownerId,
    this.hostPhoneE164,
    this.affiliateBookingUrl,
  });

  final String id;
  final String title;
  final String neighborhood;
  final String type;
  final double nightlyRate;
  final double cleaningFee;
  final double taxRate;
  final double neighborhoodMedianNightlyRate;
  final double rating;
  final int reviewCount;
  final double latitude;
  final double longitude;
  final List<String> images;
  final List<String> amenities;
  final String hostName;
  final String hostInitials;
  final String description;
  final List<String> houseRules;
  final bool isDemo;
  final String? ownerId;
  final String? hostPhoneE164;
  final String? affiliateBookingUrl;

  double get totalPerNight => nightlyRate * (1 + taxRate);
  double get estimatedFirstNightTotal =>
      (nightlyRate + cleaningFee) * (1 + taxRate);

  factory Property.fromSupabase(Map<String, dynamic> row) {
    final List<String> storedImages =
        (row['images'] as List<dynamic>? ?? <dynamic>[])
            .whereType<String>()
            .toList();
    final String title = row['title'] as String;
    final String? hostPhone = row['host_phone_e164'] as String?;
    final String hostName = row['host_name'] as String? ?? 'Stay host';
    final List<String> storedAmenities =
        (row['amenities'] as List<dynamic>? ?? <dynamic>[])
            .whereType<String>()
            .toList();
    final List<String> storedHouseRules =
        (row['house_rules'] as List<dynamic>? ?? <dynamic>[])
            .whereType<String>()
            .toList();
    return Property(
      id: row['id'] as String,
      title: title,
      neighborhood: row['neighborhood'] as String,
      type: row['property_type'] as String,
      nightlyRate: (row['nightly_rate'] as num).toDouble(),
      cleaningFee: (row['cleaning_fee'] as num).toDouble(),
      taxRate: (row['tax_rate'] as num).toDouble(),
      neighborhoodMedianNightlyRate:
          (row['neighborhood_median_nightly_rate'] as num?)?.toDouble() ??
          (row['nightly_rate'] as num).toDouble(),
      rating: (row['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (row['review_count'] as num?)?.toInt() ?? 0,
      latitude: (row['latitude'] as num).toDouble(),
      longitude: (row['longitude'] as num).toDouble(),
      images: storedImages,
      amenities: storedAmenities,
      hostName: hostName,
      hostInitials: _initials(hostName),
      description: row['description'] as String,
      houseRules: storedHouseRules,
      isDemo: row['is_demo'] as bool? ?? title.startsWith('Demo | '),
      ownerId: row['owner_id'] as String?,
      hostPhoneE164: hostPhone,
      affiliateBookingUrl: row['affiliate_booking_url'] as String?,
    );
  }

  Property copyWith({
    String? title,
    String? neighborhood,
    String? type,
    double? nightlyRate,
    double? cleaningFee,
    double? taxRate,
    double? neighborhoodMedianNightlyRate,
    double? rating,
    int? reviewCount,
    double? latitude,
    double? longitude,
    List<String>? images,
    List<String>? amenities,
    String? hostName,
    String? hostInitials,
    String? description,
    List<String>? houseRules,
    bool? isDemo,
    String? hostPhoneE164,
    String? affiliateBookingUrl,
  }) {
    return Property(
      id: id,
      title: title ?? this.title,
      neighborhood: neighborhood ?? this.neighborhood,
      type: type ?? this.type,
      nightlyRate: nightlyRate ?? this.nightlyRate,
      cleaningFee: cleaningFee ?? this.cleaningFee,
      taxRate: taxRate ?? this.taxRate,
      neighborhoodMedianNightlyRate:
          neighborhoodMedianNightlyRate ?? this.neighborhoodMedianNightlyRate,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      images: images ?? this.images,
      amenities: amenities ?? this.amenities,
      hostName: hostName ?? this.hostName,
      hostInitials: hostInitials ?? this.hostInitials,
      description: description ?? this.description,
      houseRules: houseRules ?? this.houseRules,
      isDemo: isDemo ?? this.isDemo,
      ownerId: ownerId,
      hostPhoneE164: hostPhoneE164 ?? this.hostPhoneE164,
      affiliateBookingUrl: affiliateBookingUrl ?? this.affiliateBookingUrl,
    );
  }

  static String _initials(String name) {
    final List<String> parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'H';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
