enum HostListingStatus { pendingReview, approved, rejected, suspended }

class HostListingSubmission {
  const HostListingSubmission({
    required this.id,
    required this.title,
    required this.neighborhood,
    required this.propertyType,
    required this.description,
    required this.nightlyRate,
    required this.cleaningFee,
    required this.taxRate,
    required this.latitude,
    required this.longitude,
    required this.photoUrl,
    this.photoPath,
    required this.amenities,
    required this.houseRules,
    required this.hostName,
    required this.hostPhoneE164,
    required this.affiliateBookingUrl,
    required this.submittedAt,
    this.status = HostListingStatus.pendingReview,
  });

  final String id;
  final String title;
  final String neighborhood;
  final String propertyType;
  final String description;
  final double nightlyRate;
  final double cleaningFee;
  final double taxRate;
  final double latitude;
  final double longitude;
  final String photoUrl;
  final String? photoPath;
  final List<String> amenities;
  final List<String> houseRules;
  final String hostName;
  final String hostPhoneE164;
  final String affiliateBookingUrl;
  final DateTime submittedAt;
  final HostListingStatus status;

  factory HostListingSubmission.fromJson(Map<String, dynamic> json) {
    final List<String> images =
        (json['images'] as List<dynamic>? ?? <dynamic>[])
            .whereType<String>()
            .toList();
    return HostListingSubmission(
      id: json['id'] as String,
      title: json['title'] as String,
      neighborhood: json['neighborhood'] as String,
      propertyType: json['property_type'] as String,
      description: json['description'] as String,
      nightlyRate: (json['nightly_rate'] as num).toDouble(),
      cleaningFee: (json['cleaning_fee'] as num).toDouble(),
      taxRate: (json['tax_rate'] as num).toDouble(),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      photoUrl:
          json['photo_url'] as String? ??
          (images.isEmpty || !images.first.startsWith('https://')
              ? ''
              : images.first),
      photoPath: images.isEmpty || images.first.startsWith('https://')
          ? null
          : images.first,
      amenities: (json['amenities'] as List<dynamic>? ?? <dynamic>[])
          .whereType<String>()
          .toList(),
      houseRules: (json['house_rules'] as List<dynamic>? ?? <dynamic>[])
          .whereType<String>()
          .toList(),
      hostName: json['host_name'] as String? ?? 'Stay host',
      hostPhoneE164: json['host_phone_e164'] as String? ?? '',
      affiliateBookingUrl: json['affiliate_booking_url'] as String? ?? '',
      submittedAt: DateTime.parse(json['created_at'] as String),
      status: HostListingStatus.values.firstWhere(
        (HostListingStatus value) =>
            value.name.toLowerCase() ==
            (json['status'] as String).replaceAll('_', '').toLowerCase(),
        orElse: () => HostListingStatus.pendingReview,
      ),
    );
  }

  Map<String, Object?> toSupabaseInsert() => <String, Object?>{
    'id': id,
    'title': title,
    'neighborhood': neighborhood,
    'property_type': propertyType,
    'description': description,
    'nightly_rate': nightlyRate,
    'cleaning_fee': cleaningFee,
    'tax_rate': taxRate,
    'latitude': latitude,
    'longitude': longitude,
    'images': <String>[photoPath ?? photoUrl],
    'amenities': amenities,
    'house_rules': houseRules,
    'host_name': hostName,
    'host_phone_e164': hostPhoneE164.isEmpty ? null : hostPhoneE164,
    'affiliate_booking_url': affiliateBookingUrl.isEmpty
        ? null
        : affiliateBookingUrl,
  };

  Map<String, Object?> toSupabaseUpdate() {
    final Map<String, Object?> update = toSupabaseInsert()..remove('id');
    return update;
  }

  HostListingSubmission withPhotoUrl(String value) => HostListingSubmission(
    id: id,
    title: title,
    neighborhood: neighborhood,
    propertyType: propertyType,
    description: description,
    nightlyRate: nightlyRate,
    cleaningFee: cleaningFee,
    taxRate: taxRate,
    latitude: latitude,
    longitude: longitude,
    photoUrl: value,
    photoPath: photoPath,
    amenities: amenities,
    houseRules: houseRules,
    hostName: hostName,
    hostPhoneE164: hostPhoneE164,
    affiliateBookingUrl: affiliateBookingUrl,
    submittedAt: submittedAt,
    status: status,
  );
}
