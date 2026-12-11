import 'dart:async';

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widget/glass_scaffold.dart';
import '../widget/profile_avatar.dart';
import '../services/profile_identity.dart';
import '../services/presence_service.dart';
import '../services/zitface_backend.dart';
import 'groups_screen.dart';
import 'home_screen.dart';
import 'market_screen.dart';
import 'chats_screen.dart';
import 'profile_screen.dart';
import 'materials_screen.dart';
import 'friends_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  // Home and Profile load on startup; other tabs build on first visit so
  // signing in doesn't trigger every screen's backend requests at once.
  final Set<int> _builtTabs = {0, 6};
  final ValueNotifier<int> _postSignal = ValueNotifier(0);
  final ValueNotifier<int> _chatSignal = ValueNotifier(0);
  final ValueNotifier<int> _homeSignal = ValueNotifier(0);
  final ValueNotifier<int> _friendsSignal = ValueNotifier(0);
  final ValueNotifier<int> _marketSignal = ValueNotifier(0);
  final ValueNotifier<ProfileIdentity> _profile = ValueNotifier(
    const ProfileIdentity(),
  );

  late final List<Widget> _screens = [
    HomeScreen(
      onProfileTap: _openProfileTab,
      onPostPublished: () => _postSignal.value++,
      onNavigate: _selectTab,
      onProfileChanged: (profile) => _profile.value = profile,
      profile: _profile,
      refreshSignal: _homeSignal,
    ),
    const MaterialsScreen(),
    FriendsScreen(refreshSignal: _friendsSignal),
    const GroupsScreen(),
    MarketplaceScreen(profile: _profile, refreshSignal: _marketSignal),
    ChatsScreen(refreshSignal: _chatSignal),
    ProfileScreen(
      postSignal: _postSignal,
      profile: _profile,
      onMessagesTap: () => _selectTab(5),
      onProfileChanged: (profile) => _profile.value = profile,
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (ZitfaceBackend.isConfigured) {
      unawaited(PresenceService.instance.start());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!ZitfaceBackend.isConfigured) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(PresenceService.instance.start());
    } else if (state == AppLifecycleState.detached) {
      unawaited(PresenceService.instance.stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(PresenceService.instance.stop());
    _postSignal.dispose();
    _chatSignal.dispose();
    _homeSignal.dispose();
    _friendsSignal.dispose();
    _marketSignal.dispose();
    _profile.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == 0) _homeSignal.value++;
    if (index == 2) _friendsSignal.value++;
    if (index == 4) _marketSignal.value++;
    if (index == 5) _chatSignal.value++;
    setState(() {
      _currentIndex = index;
      _builtTabs.add(index);
    });
  }

  void _openProfileTab() {
    final profileIndex = _screens.indexWhere(
      (screen) => screen is ProfileScreen,
    );
    if (profileIndex < 0) return;
    _selectTab(profileIndex);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1200;
        final isTablet = constraints.maxWidth >= 900;
        final bottomNavigationBar = isDesktop
            ? null
            : isTablet
            ? Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: _buildFloatingNavBar(),
                ),
              )
            : _buildFloatingNavBar();
        final appBody = isDesktop
            ? Row(
                children: [
                  _buildWideNavigationRail(),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1440),
                        child: SizedBox.expand(child: _buildTabStack()),
                      ),
                    ),
                  ),
                ],
              )
            : _buildTabStack();

        return GlassScaffold(
          bottomNavigationBar: bottomNavigationBar,
          child: appBody,
        );
      },
    );
  }

  Widget _buildTabStack() {
    return IndexedStack(
      index: _currentIndex,
      children: [
        for (var i = 0; i < _screens.length; i++)
          _builtTabs.contains(i) ? _screens[i] : const SizedBox.shrink(),
      ],
    );
  }

  Widget _buildWideNavigationRail() {
    return NavigationRail(
      selectedIndex: _currentIndex,
      onDestinationSelected: _selectTab,
      extended: true,
      minExtendedWidth: 232,
      backgroundColor: Theme.of(context).colorScheme.surface,
      indicatorColor: AppColors.accent.withValues(alpha: 0.16),
      leading: Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 28, left: 12),
        child: Text(
          'ZITFACE',
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: 3,
          ),
        ),
      ),
      destinations: [
        const NavigationRailDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: Text('Home'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.menu_book_outlined),
          selectedIcon: Icon(Icons.menu_book),
          label: Text('Materials'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.person_search_outlined),
          selectedIcon: Icon(Icons.person_search),
          label: Text('Friends'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.group_outlined),
          selectedIcon: Icon(Icons.group),
          label: Text('Groups'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront),
          label: Text('Market'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.chat_bubble_outline),
          selectedIcon: Icon(Icons.chat_bubble),
          label: Text('Chats'),
        ),
        NavigationRailDestination(
          icon: _navigationProfileAvatar(),
          selectedIcon: _navigationProfileAvatar(),
          label: const Text('Profile'),
        ),
      ],
    );
  }

  Widget _buildFloatingNavBar() {
    final List<Map<String, dynamic>> navItems = [
      {'icon': Icons.home_outlined, 'activeIcon': Icons.home, 'label': 'Home'},
      {
        'icon': Icons.menu_book_outlined,
        'activeIcon': Icons.menu_book,
        'label': 'Materials',
      },
      {
        'icon': Icons.person_search_outlined,
        'activeIcon': Icons.person_search,
        'label': 'Friends',
      },
      {
        'icon': Icons.group_outlined,
        'activeIcon': Icons.group,
        'label': 'Groups',
      },
      {
        'icon': Icons.storefront_outlined,
        'activeIcon': Icons.storefront,
        'label': 'Market',
      },
      {
        'icon': Icons.chat_bubble_outline,
        'activeIcon': Icons.chat_bubble,
        'label': 'Chats',
      },
      {
        'icon': Icons.person_outline,
        'activeIcon': Icons.person,
        'label': 'Profile',
      },
    ];

    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 14, bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: Theme.of(
              context,
            ).colorScheme.outline.withValues(alpha: 0.45),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: Theme.of(context).brightness == Brightness.dark
                    ? 0.18
                    : 0.06,
              ),
              blurRadius: 30,
              spreadRadius: -4,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(navItems.length, (index) {
            final bool isActive = _currentIndex == index;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _selectTab(index);
                },
                child: AnimatedContainer(
                  width: double.infinity,
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 2,
                  ),
                  decoration: BoxDecoration(
                    gradient: isActive ? AppColors.brandGradient : null,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      index == 6
                          ? _navigationProfileAvatar()
                          : Icon(
                              isActive
                                  ? navItems[index]['activeIcon']
                                  : navItems[index]['icon'],
                              color: isActive
                                  ? Colors.white
                                  : Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                              size: 20,
                            ),
                      const SizedBox(height: 2),
                      Text(
                        navItems[index]['label'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isActive
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 9,
                          fontWeight: isActive
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _navigationProfileAvatar() {
    return ValueListenableBuilder<ProfileIdentity>(
      valueListenable: _profile,
      builder: (_, identity, _) => ProfileAvatar(
        radius: 14,
        name: identity.name,
        avatarUrl: identity.avatarUrl,
        photoData: identity.photoData,
      ),
    );
  }
}
