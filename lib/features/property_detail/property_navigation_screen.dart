import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/property.dart';
import '../../shared/repositories/property_repository.dart';

class PropertyNavigationScreen extends ConsumerStatefulWidget {
  const PropertyNavigationScreen({required this.propertyId, super.key});

  final String propertyId;

  @override
  ConsumerState<PropertyNavigationScreen> createState() =>
      _PropertyNavigationScreenState();
}

class _PropertyNavigationScreenState
    extends ConsumerState<PropertyNavigationScreen> {
  GoogleMapController? _mapController;
  Position? _currentPosition;
  bool _isLocating = false;

  Future<void> _locateMe() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);
    try {
      final bool serviceEnabled =
          await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw StateError('Turn on location services to find your position.');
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
      if (!mounted) return;
      setState(() => _currentPosition = position);
      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(position.latitude, position.longitude),
          15,
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not get your location: $error')),
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _startNavigation(Property property) async {
    final Uri uri = Uri.https(
      'www.google.com',
      '/maps/dir/',
      <String, String>{
        'api': '1',
        if (_currentPosition case final Position position)
          'origin': '${position.latitude},${position.longitude}',
        'destination': '${property.latitude},${property.longitude}',
        'travelmode': 'driving',
        'dir_action': 'navigate',
      },
    );
    try {
      final bool opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open turn-by-turn directions.')),
        );
      }
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open directions: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Property>> propertyCatalog =
        ref.watch(propertyCatalogProvider);
    final Property? property = _propertyById(
      propertyCatalog.value ?? const <Property>[],
      widget.propertyId,
    );
    if (property == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Map')),
        body: Center(
          child: propertyCatalog.isLoading
              ? const CircularProgressIndicator(color: AppColors.green)
              : Text(
                  propertyCatalog.hasError
                      ? 'Could not load this stay: ${propertyCatalog.error}'
                      : 'This stay is no longer available.',
                ),
          ),
      );
    }

    final LatLng destination = LatLng(property.latitude, property.longitude);
    final Set<Marker> markers = <Marker>{
      Marker(
        markerId: const MarkerId('stay'),
        position: destination,
        infoWindow: InfoWindow(title: property.title),
      ),
      if (_currentPosition case final Position position)
        Marker(
          markerId: const MarkerId('you'),
          position: LatLng(position.latitude, position.longitude),
          infoWindow: const InfoWindow(title: 'Your location'),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueAzure,
          ),
        ),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Navigate to your stay'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Center on my location',
            onPressed: _isLocating ? null : _locateMe,
            icon: _isLocating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
          ),
        ],
      ),
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: destination,
                zoom: 15,
              ),
              markers: markers,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: true,
              compassEnabled: true,
              onMapCreated: (GoogleMapController controller) {
                _mapController = controller;
              },
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 18,
            child: SafeArea(
              top: false,
              child: Material(
                color: Colors.white,
                elevation: 5,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        property.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${property.neighborhood} · ${property.latitude.toStringAsFixed(5)}, ${property.longitude.toStringAsFixed(5)}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _startNavigation(property),
                          icon: const Icon(Icons.navigation_outlined),
                          label: const Text('Start turn-by-turn navigation'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Property? _propertyById(List<Property> properties, String id) {
  for (final Property property in properties) {
    if (property.id == id) return property;
  }
  return null;
}
