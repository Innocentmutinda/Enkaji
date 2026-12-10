import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_screen.dart';
import '../../features/booking/booking_activity_screen.dart';
import '../../features/booking/booking_handoff_screen.dart';
import '../../features/conversation/conversation_screen.dart';
import '../../features/discovery/discovery_screen.dart';
import '../../features/host_listings/host_inquiries_screen.dart';
import '../../features/host_listings/listing_review_screen.dart';
import '../../features/host_listings/host_listings_screen.dart';
import '../../features/listings/listings_screen.dart';
import '../../features/property_detail/property_detail_screen.dart';
import '../../features/property_detail/property_navigation_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/saved_stays/saved_stays_screen.dart';
import '../../shared/widgets/app_shell.dart';

GoRouter createAppRouter() {
  return GoRouter(
    initialLocation: '/discover',
    routes: <RouteBase>[
      GoRoute(
        path: '/auth',
        builder: (BuildContext context, GoRouterState state) =>
            const AuthScreen(),
      ),
      ShellRoute(
        builder: (BuildContext context, GoRouterState state, Widget child) =>
            AppShell(location: state.uri.path, child: child),
        routes: <RouteBase>[
          GoRoute(
            path: '/discover',
            builder: (BuildContext context, GoRouterState state) =>
                const DiscoveryScreen(),
          ),
          GoRoute(
            path: '/saved',
            builder: (BuildContext context, GoRouterState state) =>
                const SavedStaysScreen(),
          ),
          GoRoute(
            path: '/listings',
            builder: (BuildContext context, GoRouterState state) =>
                const ListingsScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (BuildContext context, GoRouterState state) =>
                const ProfileScreen(),
          ),
          GoRoute(
            path: '/host/listings',
            builder: (BuildContext context, GoRouterState state) =>
                const HostListingsScreen(),
          ),
          GoRoute(
            path: '/host/listings/new',
            builder: (BuildContext context, GoRouterState state) =>
                const HostListingFormScreen(),
          ),
          GoRoute(
            path: '/host/listings/:id/edit',
            builder: (BuildContext context, GoRouterState state) =>
                HostListingFormScreen(listingId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/host/inquiries',
            builder: (BuildContext context, GoRouterState state) =>
                const HostInquiriesScreen(),
          ),
          GoRoute(
            path: '/review/listings',
            builder: (BuildContext context, GoRouterState state) =>
                const ListingReviewScreen(),
          ),
          GoRoute(
            path: '/conversation/:id',
            builder: (BuildContext context, GoRouterState state) =>
                ConversationScreen(propertyId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/property/:id',
            builder: (BuildContext context, GoRouterState state) =>
                PropertyDetailScreen(propertyId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/navigation/:id',
            builder: (BuildContext context, GoRouterState state) =>
                PropertyNavigationScreen(
                  propertyId: state.pathParameters['id']!,
                ),
          ),
          GoRoute(
            path: '/booking/:id',
            builder: (BuildContext context, GoRouterState state) =>
                BookingHandoffScreen(propertyId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/trips',
            builder: (BuildContext context, GoRouterState state) =>
                const BookingActivityScreen(),
          ),
        ],
      ),
    ],
  );
}
