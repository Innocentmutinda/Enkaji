import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/property.dart';

final FutureProvider<List<Property>>
propertyCatalogProvider = FutureProvider<List<Property>>((Ref ref) async {
  final List<Map<String, dynamic>> rows = await Supabase.instance.client
      .from('properties')
      .select(
        'id, title, neighborhood, property_type, description, nightly_rate, '
        'cleaning_fee, tax_rate, neighborhood_median_nightly_rate, rating, '
        'review_count, latitude, longitude, images, amenities, house_rules, '
        'host_name, is_demo, host_phone_e164, affiliate_booking_url',
      )
      .eq('status', 'approved')
      .order('created_at', ascending: false);
  final List<Property> approved = rows
      .map(Property.fromSupabase)
      .toList(growable: false);
  final List<Property> withSignedPhotos = await Future.wait(
    approved.map(
      (Property property) async => property.copyWith(
        images: (await Future.wait(property.images.map(resolveListingPhoto)))
            .where((String image) => image.isNotEmpty)
            .toList(),
      ),
    ),
  );
  return withSignedPhotos;
});

const String listingPhotosBucket = 'enkaji-property-photos';

Future<String> resolveListingPhoto(String storedImage) async {
  if (storedImage.isEmpty || storedImage.startsWith('https://')) {
    return storedImage;
  }
  final storage = Supabase.instance.client.storage.from(listingPhotosBucket);
  if (!await storage.exists(storedImage)) return '';
  return storage.createSignedUrl(storedImage, 60 * 60 * 24 * 7);
}

Property? propertyById(List<Property> properties, String id) {
  for (final Property property in properties) {
    if (property.id == id) return property;
  }
  return null;
}
