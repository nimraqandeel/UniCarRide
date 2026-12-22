
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/app_theme.dart';
import '../../services/notification_service.dart';

import '../profile/profile_screen.dart';
import '../vehicle/my_vehicles_screen.dart';
import '../rides/publish_ride_screen.dart';
import '../rides/my_rides_screen.dart';
import '../rides/find_ride_screen.dart';
import '../rides/my_ride_requests_screen.dart';
import '../rides/driver_requests_screen.dart';
import '../safety/emergency_contacts_screen.dart';
import '../notifications/notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  bool _isLoggingOut = false;
  bool _isLoadingNotifications = false;

  int _unreadCount = 0;

  final NotificationService _notificationService =
      NotificationService();

  final List<String> _titles = [
    'UniCarRide',
    'Find a Ride',
    'My Rides',
    'My Profile',
  ];

  @override
  void initState() {
    super.initState();
    _loadUnreadCount();
  }

  Future<void> _loadUnreadCount() async {
    if (_isLoadingNotifications) return;

    _isLoadingNotifications = true;

    try {
      final count = await _notificationService.getUnreadCount();

      if (!mounted) return;

      setState(() {
        _unreadCount = count;
      });
    } catch (error) {
      debugPrint('Notification error: $error');
    } finally {
      _isLoadingNotifications = false;
    }
  }

  void _selectTab(int index) {
    Navigator.popUntil(context, (route) => route.isFirst);

    if (!mounted) return;

    setState(() {
      _selectedIndex = index;
    });
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );

    if (mounted) {
      _loadUnreadCount();
    }
  }

  Future<void> _openDrawerScreen(Widget screen) async {
    Navigator.pop(context);
    await _openScreen(screen);
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NotificationsScreen(),
      ),
    );

    if (mounted) {
      _loadUnreadCount();
    }
  }

  Future<void> _openDrawerNotifications() async {
    Navigator.pop(context);
    await _openNotifications();
  }

  Future<void> _logout() async {
    if (_isLoggingOut) return;

    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.card,
          title: const Text('Logout'),
          content: const Text(
            'Are you sure you want to logout?',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true || !mounted) return;

    setState(() => _isLoggingOut = true);

    try {
      await Supabase.instance.client.auth.signOut();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logout failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  List<Widget> get _pages => [
        _HomeDashboard(
          onFindRide: () => _selectTab(1),
          onPublishRide: () =>
              _openScreen(const PublishRideScreen()),
          onMyRides: () => _selectTab(2),
          onMyRequests: () =>
              _openScreen(const MyRideRequestsScreen()),
          onDriverRequests: () =>
              _openScreen(const DriverRequestsScreen()),
          onVehicles: () =>
              _openScreen(const MyVehiclesScreen()),
          onEmergencyContacts: () =>
              _openScreen(const EmergencyContactsScreen()),
        ),
        const FindRideScreen(),
        const MyRidesScreen(),
        const ProfileScreen(),
      ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 1000;

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: !desktop,
            titleSpacing: desktop ? 28 : null,
            title: Text(
              _titles[_selectedIndex],
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Notifications',
                onPressed: _openNotifications,
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.notifications_none),
                    if (_unreadCount > 0)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            _unreadCount > 99
                                ? '99+'
                                : '$_unreadCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Logout',
                onPressed: _isLoggingOut ? null : _logout,
                icon: _isLoggingOut
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.logout),
              ),
              const SizedBox(width: 12),
            ],
          ),
          drawer: desktop ? null : _buildDrawer(),
          body: desktop
              ? Row(
                  children: [
                    _buildDesktopSidebar(),
                    Expanded(
                      child: IndexedStack(
                        index: _selectedIndex,
                        children: _pages,
                      ),
                    ),
                  ],
                )
              : IndexedStack(
                  index: _selectedIndex,
                  children: _pages,
                ),
          bottomNavigationBar: desktop
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectTab,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.search),
                      selectedIcon: Icon(Icons.manage_search),
                      label: 'Find Ride',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.directions_car_outlined),
                      selectedIcon: Icon(Icons.directions_car),
                      label: 'My Rides',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: 'Profile',
                    ),
                  ],
                ),
        );
      },
    );
  }

  // DESKTOP SIDEBAR
  // The complete sidebar is scrollable to prevent bottom overflow.

  Widget _buildDesktopSidebar() {
    return Container(
      width: 255,
      decoration: BoxDecoration(
        color: AppTheme.card,
        border: Border(
          right: BorderSide(color: AppTheme.border),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 18, 25),
                child: Row(
                  children: [
                    Container(
                      width: 45,
                      height: 45,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            AppTheme.cyan,
                            AppTheme.purple,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.directions_car_filled,
                        color: Colors.white,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'UniCarRide',
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'CAMPUS CARPOOLING',
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 9,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              _sidebarHeading('MAIN MENU'),
              const SizedBox(height: 10),

              _desktopNavItem(
                Icons.home_outlined,
                'Dashboard',
                0,
              ),
              _desktopNavItem(
                Icons.search_rounded,
                'Find a Ride',
                1,
              ),
              _desktopNavItem(
                Icons.directions_car_outlined,
                'My Rides',
                2,
              ),
              _desktopNavItem(
                Icons.person_outline,
                'My Profile',
                3,
              ),

              const SizedBox(height: 20),

              _sidebarHeading('RIDE MANAGEMENT'),
              const SizedBox(height: 10),

              _desktopActionItem(
                Icons.add_road,
                'Publish a Ride',
                () => _openScreen(const PublishRideScreen()),
              ),
              _desktopActionItem(
                Icons.assignment_outlined,
                'My Ride Requests',
                () => _openScreen(
                  const MyRideRequestsScreen(),
                ),
              ),
              _desktopActionItem(
                Icons.people_outline,
                'Passenger Requests',
                () => _openScreen(
                  const DriverRequestsScreen(),
                ),
              ),
              _desktopActionItem(
                Icons.directions_car_filled_outlined,
                'My Vehicles',
                () => _openScreen(
                  const MyVehiclesScreen(),
                ),
              ),

              const SizedBox(height: 20),

              _sidebarHeading('OTHER'),
              const SizedBox(height: 10),

              _desktopActionItem(
                Icons.notifications_none,
                'Notifications',
                _openNotifications,
                trailing: _unreadCount > 0
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _unreadCount > 99
                              ? '99+'
                              : '$_unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    : null,
              ),

              _desktopActionItem(
                Icons.contact_emergency_outlined,
                'Emergency Contacts',
                () => _openScreen(
                  const EmergencyContactsScreen(),
                ),
              ),

              // LOGOUT IS NOW AVAILABLE IN THE SIDEBAR.
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Material(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    leading: _isLoggingOut
                        ? const SizedBox(
                            width: 19,
                            height: 19,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.red,
                            ),
                          )
                        : const Icon(
                            Icons.logout,
                            color: Colors.redAccent,
                            size: 19,
                          ),
                    title: const Text(
                      'Logout',
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: _isLoggingOut ? null : _logout,
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.school_outlined,
                        color: AppTheme.cyan,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Your campus journey starts here.',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sidebarHeading(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Text(
        title,
        style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.3,
        ),
      ),
    );
  }

  Widget _desktopNavItem(
    IconData icon,
    String title,
    int index,
  ) {
    final selected = _selectedIndex == index;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 3,
      ),
      child: Material(
        color: selected
            ? AppTheme.cyan.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: () => _selectTab(index),
          borderRadius: BorderRadius.circular(11),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 13,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: selected
                  ? Border.all(
                      color: AppTheme.cyan.withValues(alpha: 0.25),
                    )
                  : null,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? AppTheme.cyan
                      : AppTheme.textSecondary,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: selected
                          ? AppTheme.cyan
                          : AppTheme.textPrimary,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (selected)
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: AppTheme.cyan,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _desktopActionItem(
    IconData icon,
    String title,
    VoidCallback onTap, {
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 2,
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        leading: Icon(
          icon,
          color: AppTheme.cyan,
          size: 19,
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }

  // MOBILE DRAWER

  Widget _buildDrawer() {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 28,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.cyan,
                    AppTheme.purple,
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.directions_car,
                    size: 42,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'UniCarRide',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    Supabase.instance.client.auth.currentUser?.email ??
                        'University Carpooling',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _drawerItem(
                    Icons.home,
                    'Home',
                    () => _selectTab(0),
                  ),
                  _drawerItem(
                    Icons.search,
                    'Find a Ride',
                    () => _selectTab(1),
                  ),
                  _drawerItem(
                    Icons.directions_car,
                    'My Rides',
                    () => _selectTab(2),
                  ),
                  _drawerItem(
                    Icons.person,
                    'My Profile',
                    () => _selectTab(3),
                  ),
                  const Divider(),
                  _drawerItem(
                    Icons.add_road,
                    'Publish a Ride',
                    () => _openDrawerScreen(
                      const PublishRideScreen(),
                    ),
                  ),
                  _drawerItem(
                    Icons.assignment,
                    'My Ride Requests',
                    () => _openDrawerScreen(
                      const MyRideRequestsScreen(),
                    ),
                  ),
                  _drawerItem(
                    Icons.people,
                    'Passenger Requests',
                    () => _openDrawerScreen(
                      const DriverRequestsScreen(),
                    ),
                  ),
                  _drawerItem(
                    Icons.directions_car_filled,
                    'My Vehicles',
                    () => _openDrawerScreen(
                      const MyVehiclesScreen(),
                    ),
                  ),
                  const Divider(),
                  _drawerItem(
                    Icons.notifications,
                    'Notifications',
                    _openDrawerNotifications,
                  ),
                  _drawerItem(
                    Icons.contact_emergency,
                    'Emergency Contacts',
                    () => _openDrawerScreen(
                      const EmergencyContactsScreen(),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(
                Icons.logout,
                color: Colors.red,
              ),
              title: const Text('Logout'),
              onTap: () {
                Navigator.pop(context);
                _logout();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerItem(
    IconData icon,
    String title,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(
        icon,
        color: AppTheme.cyan,
      ),
      title: Text(title),
      trailing: const Icon(
        Icons.arrow_forward_ios,
        size: 14,
      ),
      onTap: onTap,
    );
  }
}

// ------------------------------------------------------
// HOME DASHBOARD
// ------------------------------------------------------

class _HomeDashboard extends StatelessWidget {
  final VoidCallback onFindRide;
  final VoidCallback onPublishRide;
  final VoidCallback onMyRides;
  final VoidCallback onMyRequests;
  final VoidCallback onDriverRequests;
  final VoidCallback onVehicles;
  final VoidCallback onEmergencyContacts;

  const _HomeDashboard({
    required this.onFindRide,
    required this.onPublishRide,
    required this.onMyRides,
    required this.onMyRequests,
    required this.onDriverRequests,
    required this.onVehicles,
    required this.onEmergencyContacts,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 1000;
          final compact = constraints.maxHeight < 650;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 1450,
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  desktop ? 38 : 18,
                  desktop ? 30 : 16,
                  desktop ? 38 : 18,
                  30,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildWelcomeHeader(desktop: desktop),
                    SizedBox(height: desktop ? 32 : 22),
                    if (desktop)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 6,
                            child: _buildMainRideSection(
                              desktop: true,
                            ),
                          ),
                          const SizedBox(width: 25),
                          Expanded(
                            flex: 4,
                            child: _buildQuickActions(
                              desktop: true,
                            ),
                          ),
                        ],
                      )
                    else ...[
                      _buildMainRideSection(
                        desktop: false,
                        compact: compact,
                      ),
                      const SizedBox(height: 25),
                      _buildQuickActions(desktop: false),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWelcomeHeader({
    required bool desktop,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome to Air University CarPooling App 👋',
                style: TextStyle(
                  fontSize: desktop ? 27 : 21,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your next campus journey starts here.',
                style: TextStyle(
                  fontSize: desktop ? 14 : 13,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 18),
        Container(
          width: desktop ? 60 : 50,
          height: desktop ? 60 : 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.cyan.withValues(alpha: 0.12),
            border: Border.all(
              color: AppTheme.cyan.withValues(alpha: 0.45),
            ),
          ),
          child: Icon(
            Icons.school_outlined,
            color: AppTheme.cyan,
            size: desktop ? 32 : 27,
          ),
        ),
      ],
    );
  }

  Widget _buildMainRideSection({
    required bool desktop,
    bool compact = false,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(23),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(
          minHeight: desktop ? 390 : compact ? 270 : 300,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.cyan,
              Color(0xFF4778D9),
              AppTheme.purple,
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.cyan.withValues(alpha: 0.18),
              blurRadius: 20,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -35,
              top: -45,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.09),
                ),
              ),
            ),
            Positioned(
              right: 20,
              bottom: -65,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(
                desktop ? 30 : compact ? 16 : 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              color: Colors.white,
                              size: 14,
                            ),
                            SizedBox(width: 7),
                            Text(
                              'CAMPUS CARPOOLING',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.directions_car_filled,
                        color: Colors.white.withValues(alpha: 0.9),
                        size: desktop ? 42 : 32,
                      ),
                    ],
                  ),
                  SizedBox(height: desktop ? 45 : 28),
                  Text(
                    'Where are you\ngoing today?',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: desktop ? 37 : compact ? 26 : 29,
                      height: 1.12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 13),
                  Text(
                    'Connect with students travelling your way.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: desktop ? 15 : 13,
                    ),
                  ),
                  SizedBox(height: desktop ? 38 : 25),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: onFindRide,
                          icon: const Icon(
                            Icons.search,
                            size: 19,
                          ),
                          label: const Text(
                            'Find a Ride',
                            maxLines: 1,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF5367C9),
                            elevation: 0,
                            minimumSize: Size(
                              0,
                              desktop ? 54 : 48,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onPublishRide,
                          icon: const Icon(
                            Icons.add_road,
                            size: 18,
                          ),
                          label: const Text(
                            'Publish Ride',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                            minimumSize: Size(
                              0,
                              desktop ? 54 : 48,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions({
    required bool desktop,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Quick Actions',
              style: TextStyle(
                fontSize: desktop ? 20 : 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              'Open',
              style: TextStyle(
                color: AppTheme.cyan,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (desktop) ...[
          _quickActionTile(
            Icons.directions_car_outlined,
            'My Rides',
            onMyRides,
            desktop: true,
          ),
          const SizedBox(height: 11),
          _quickActionTile(
            Icons.assignment_outlined,
            'My Ride Requests',
            onMyRequests,
            desktop: true,
          ),
          const SizedBox(height: 11),
          _quickActionTile(
            Icons.people_outline,
            'Passenger Requests',
            onDriverRequests,
            desktop: true,
          ),
          const SizedBox(height: 11),
          _quickActionTile(
            Icons.directions_car_filled_outlined,
            'My Vehicles',
            onVehicles,
            desktop: true,
          ),
          const SizedBox(height: 11),
          _quickActionTile(
            Icons.contact_emergency_outlined,
            'Emergency Contacts',
            onEmergencyContacts,
            desktop: true,
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: _quickActionTile(
                  Icons.directions_car_outlined,
                  'My Rides',
                  onMyRides,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickActionTile(
                  Icons.assignment_outlined,
                  'My Requests',
                  onMyRequests,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _quickActionTile(
                  Icons.people_outline,
                  'Passenger Requests',
                  onDriverRequests,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickActionTile(
                  Icons.directions_car_filled_outlined,
                  'My Vehicles',
                  onVehicles,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _quickActionTile(
            Icons.contact_emergency_outlined,
            'Emergency Contacts',
            onEmergencyContacts,
            fullWidth: true,
          ),
        ],
      ],
    );
  }

  Widget _quickActionTile(
    IconData icon,
    String title,
    VoidCallback onTap, {
    bool fullWidth = false,
    bool desktop = false,
  }) {
    return Material(
      color: AppTheme.card,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        splashColor: AppTheme.cyan.withValues(alpha: 0.15),
        highlightColor: AppTheme.cyan.withValues(alpha: 0.06),
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            minHeight: desktop ? 58 : 76,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: desktop || fullWidth ? 15 : 10,
            vertical: desktop ? 9 : 12,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: AppTheme.cyan.withValues(alpha: 0.16),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: desktop ? 40 : 39,
                height: desktop ? 40 : 39,
                decoration: BoxDecoration(
                  color: AppTheme.cyan.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: AppTheme.cyan,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: desktop ? 13 : 12,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: AppTheme.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
