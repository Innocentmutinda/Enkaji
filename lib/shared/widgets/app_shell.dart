import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';

class AppShell extends StatelessWidget {
  const AppShell({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  int get _selectedIndex {
    if (location.startsWith('/host')) return 4;
    if (location.startsWith('/listings')) return 1;
    if (location.startsWith('/saved')) return 2;
    if (location.startsWith('/trips')) return 3;
    if (location.startsWith('/profile')) return 4;
    return 0;
  }

  void _navigate(BuildContext context, int index) {
    const List<String> destinations = <String>[
      '/discover',
      '/listings',
      '/saved',
      '/trips',
      '/profile',
    ];
    context.go(destinations[index]);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 900;
        if (!wide) {
          return Scaffold(
            body: child,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (int index) => _navigate(context, index),
              backgroundColor: Colors.white,
              indicatorColor: const Color(0xFFE9F2E9),
              destinations: const <NavigationDestination>[
                NavigationDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore),
                  label: 'Discover',
                ),
                NavigationDestination(
                  icon: Icon(Icons.home_work_outlined),
                  selectedIcon: Icon(Icons.home_work),
                  label: 'Listings',
                ),
                NavigationDestination(
                  icon: Icon(Icons.favorite_border),
                  selectedIcon: Icon(Icons.favorite),
                  label: 'Saved',
                ),
                NavigationDestination(
                  icon: Icon(Icons.luggage_outlined),
                  selectedIcon: Icon(Icons.luggage),
                  label: 'Trips',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Profile',
                ),
              ],
            ),
          );
        }

        return Scaffold(
          body: Row(
            children: <Widget>[
              Container(
                width: 240,
                padding: const EdgeInsets.fromLTRB(24, 34, 16, 24),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(right: BorderSide(color: AppColors.line)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.green,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.waves_rounded,
                            color: Colors.white,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Text(
                          'staywise',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 48),
                    _SideNavItem(
                      label: 'Discover stays',
                      icon: Icons.explore_outlined,
                      selected: _selectedIndex == 0,
                      onTap: () => _navigate(context, 0),
                    ),
                    const SizedBox(height: 8),
                    _SideNavItem(
                      label: 'All listings',
                      icon: Icons.home_work_outlined,
                      selected: _selectedIndex == 1,
                      onTap: () => _navigate(context, 1),
                    ),
                    const SizedBox(height: 8),
                    _SideNavItem(
                      label: 'Saved stays',
                      icon: Icons.favorite_border,
                      selected: _selectedIndex == 2,
                      onTap: () => _navigate(context, 2),
                    ),
                    const SizedBox(height: 8),
                    _SideNavItem(
                      label: 'My trips',
                      icon: Icons.luggage_outlined,
                      selected: _selectedIndex == 3,
                      onTap: () => _navigate(context, 3),
                    ),
                    const SizedBox(height: 8),
                    _SideNavItem(
                      label: 'My profile',
                      icon: Icons.person_outline,
                      selected: _selectedIndex == 4,
                      onTap: () => _navigate(context, 4),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F6EE),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(Icons.eco_outlined, color: AppColors.green),
                          SizedBox(height: 10),
                          Text(
                            'Good stays, fair prices.',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Find a place that feels like yours.',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        );
      },
    );
  }
}

class _SideNavItem extends StatelessWidget {
  const _SideNavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFEAF2EA) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: <Widget>[
              Icon(
                icon,
                size: 20,
                color: selected ? AppColors.green : AppColors.muted,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.green : AppColors.ink,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
