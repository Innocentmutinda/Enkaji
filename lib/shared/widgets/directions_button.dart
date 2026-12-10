import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/property.dart';

class DirectionsButton extends StatelessWidget {
  const DirectionsButton({
    required this.property,
    super.key,
  });

  final Property property;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => context.push('/navigation/${property.id}'),
      icon: const Icon(Icons.directions_outlined),
      label: const Text('Navigate to stay'),
    );
  }
}
