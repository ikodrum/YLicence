import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/config/app_version.dart';
import 'package:ylicence/core/l10n/app_strings.dart';
import 'package:ylicence/core/services/alert_notification_service.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/screens/alerts_screen.dart';
import 'package:ylicence/ui/screens/associations_screen.dart';
import 'package:ylicence/ui/screens/clients_screen.dart';
import 'package:ylicence/ui/screens/dashboard_screen.dart';
import 'package:ylicence/ui/screens/documents_screen.dart';
import 'package:ylicence/ui/screens/hardware_screen.dart';
import 'package:ylicence/ui/screens/licenses_screen.dart';
import 'package:ylicence/ui/screens/settings_screen.dart';

enum AppSection {
  dashboard,
  licenses,
  hardware,
  clients,
  associations,
  alerts,
  documents,
  settings,
}

IconData _themeIcon(ThemeMode mode) => switch (mode) {
      ThemeMode.light => Icons.light_mode_outlined,
      ThemeMode.dark => Icons.dark_mode_outlined,
      ThemeMode.system => Icons.brightness_auto_outlined,
    };

String _themeTooltip(ThemeMode mode, AppStrings s) => switch (mode) {
      ThemeMode.light => s.t('theme_light'),
      ThemeMode.dark => s.t('theme_dark'),
      ThemeMode.system => s.t('theme_auto'),
    };

class AppShell extends StatefulWidget {
  final AppController controller;
  const AppShell({super.key, required this.controller});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final PageController _pageController = PageController(initialPage: 0);
  AppSection _section = AppSection.dashboard;

  static const List<AppSection> _primaryTabs = [
    AppSection.dashboard,
    AppSection.licenses,
    AppSection.hardware,
    AppSection.alerts,
  ];

  @override
  void initState() {
    super.initState();
    AlertNotificationService.instance.init(
      onOpenSection: (section) {
        if (section == 'alerts' && mounted) {
          _navigate(AppSection.alerts);
        }
      },
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _navigate(AppSection s) {
    final wasSecondary = !_primaryTabs.contains(_section);
    final targetIdx = _primaryTabs.indexOf(s);
    setState(() => _section = s);
    if (targetIdx >= 0 && _pageController.hasClients) {
      if (wasSecondary) {
        _pageController.jumpToPage(targetIdx);
      } else {
        _pageController.animateToPage(
          targetIdx,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final alertCount = c.activeAlertsCount;
    final isWide = MediaQuery.sizeOf(context).width >= 920;

    final navItems = [
      (AppSection.dashboard, s.t('dashboard'), Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 0),
      (AppSection.licenses, s.t('licenses'), Icons.vpn_key_outlined, Icons.vpn_key_rounded, 0),
      (AppSection.hardware, s.t('hardware'), Icons.devices_outlined, Icons.devices_rounded, 0),
      (AppSection.clients, s.t('clients'), Icons.business_outlined, Icons.business_rounded, 0),
      (AppSection.associations, s.t('associations'), Icons.link_outlined, Icons.link_rounded, 0),
      (AppSection.alerts, s.t('alerts'), Icons.notifications_outlined, Icons.notifications_active_rounded, alertCount),
      (AppSection.documents, s.t('documents'), Icons.folder_open_outlined, Icons.folder_rounded, 0),
      (AppSection.settings, s.t('settings'), Icons.settings_outlined, Icons.settings_rounded, 0),
    ];

    Widget currentBody() {
      switch (_section) {
        case AppSection.dashboard:
          return DashboardScreen(controller: c, onNavigate: _navigate);
        case AppSection.licenses:
          return LicensesScreen(controller: c);
        case AppSection.hardware:
          return HardwareScreen(controller: c);
        case AppSection.clients:
          return ClientsScreen(controller: c);
        case AppSection.associations:
          return AssociationsScreen(controller: c);
        case AppSection.alerts:
          return AlertsScreen(controller: c, onNavigate: _navigate);
        case AppSection.documents:
          return DocumentsScreen(controller: c);
        case AppSection.settings:
          return SettingsScreen(controller: c);
      }
    }

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            _DesktopSidebar(
              controller: c,
              current: _section,
              items: navItems,
              onSelect: _navigate,
            ),
            Expanded(
              child: Column(
                children: [
                  if (c.loadingOrgData)
                    const LinearProgressIndicator(minHeight: 2),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1440),
                        child: currentBody(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final idxInPrimary = _primaryTabs.indexOf(_section);
    final selectedNavIdx = idxInPrimary >= 0 ? idxInPrimary : 4;

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        titleSpacing: 8,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.asset('assets/icon/ylicence_icon.png',
                  width: 26, height: 26),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: c.activeOrg?.id,
                  isExpanded: true,
                  items: c.organizations
                      .map((o) => DropdownMenuItem(
                            value: o.id,
                            child: Text(
                              o.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 15),
                            ),
                          ))
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    final org = c.organizations.firstWhere((o) => o.id == id);
                    c.selectOrganization(org);
                  },
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.t('refresh'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: c.refreshOrgData,
          ),
          IconButton(
            tooltip: _themeTooltip(c.themeMode, s),
            icon: Icon(_themeIcon(c.themeMode)),
            onPressed: c.toggleTheme,
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset('assets/icon/ylicence_icon.png',
                      width: 36, height: 36),
                ),
                title: const Text('YLicence',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  c.profile?.email ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: navItems.map((item) {
                    final selected = item.$1 == _section;
                    return ListTile(
                      selected: selected,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      leading: Icon(selected ? item.$4 : item.$3),
                      title: Text(item.$2),
                      trailing: item.$5 > 0
                          ? Badge(label: Text('${item.$5}'))
                          : null,
                      onTap: () {
                        Navigator.of(context).pop();
                        _navigate(item.$1);
                      },
                    );
                  }).toList(),
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Text(
                      'v${AppVersion.version}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: s.t('sign_out'),
                      icon: const Icon(Icons.logout_rounded),
                      onPressed: () => c.repo.signOut(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          if (c.loadingOrgData) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: Stack(
              children: [
                Offstage(
                  offstage: idxInPrimary < 0,
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (idx) {
                      if (idxInPrimary >= 0 && _section != _primaryTabs[idx]) {
                        setState(() => _section = _primaryTabs[idx]);
                      }
                    },
                    children: [
                      DashboardScreen(controller: c, onNavigate: _navigate),
                      LicensesScreen(controller: c),
                      HardwareScreen(controller: c),
                      AlertsScreen(controller: c, onNavigate: _navigate),
                    ],
                  ),
                ),
                if (idxInPrimary < 0) currentBody(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedNavIdx,
        onDestinationSelected: (idx) {
          if (idx == 4) {
            _scaffoldKey.currentState?.openDrawer();
          } else {
            _navigate(_primaryTabs[idx]);
          }
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.space_dashboard_outlined),
            selectedIcon: const Icon(Icons.space_dashboard_rounded),
            label: s.t('dashboard'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.vpn_key_outlined),
            selectedIcon: const Icon(Icons.vpn_key_rounded),
            label: s.t('licenses'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.devices_outlined),
            selectedIcon: const Icon(Icons.devices_rounded),
            label: s.t('hardware'),
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: alertCount > 0,
              label: Text('$alertCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
            selectedIcon: const Icon(Icons.notifications_active_rounded),
            label: s.t('alerts'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.apps_rounded),
            selectedIcon: const Icon(Icons.apps_rounded),
            label: s.t('more'),
          ),
        ],
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  final AppController controller;
  final AppSection current;
  final List<(AppSection, String, IconData, IconData, int)> items;
  final ValueChanged<AppSection> onSelect;

  const _DesktopSidebar({
    required this.controller,
    required this.current,
    required this.items,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final s = c.s;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: 256,
      decoration: BoxDecoration(
        color: isDark ? AppColors.slate900 : Colors.white,
        border: Border(
          right: BorderSide(
            color: isDark ? AppColors.slate800 : AppColors.slate200,
          ),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 20, 14, 14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset('assets/icon/ylicence_icon.png',
                      width: 36, height: 36),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'YLicence',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      Text(
                        c.profile?.fullName.isNotEmpty == true
                            ? c.profile!.fullName
                            : (c.profile?.email ?? ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: s.t('refresh'),
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                  onPressed: c.refreshOrgData,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              decoration: BoxDecoration(
                color: isDark ? AppColors.slate800 : AppColors.slate50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? AppColors.slate700 : AppColors.slate200,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: c.activeOrg?.id,
                  isExpanded: true,
                  items: c.organizations
                      .map((o) => DropdownMenuItem(
                            value: o.id,
                            child: Text(
                              o.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                          ))
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    final org = c.organizations.firstWhere((o) => o.id == id);
                    c.selectOrganization(org);
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 2),
              itemBuilder: (ctx, idx) {
                final item = items[idx];
                final selected = item.$1 == current;
                return Material(
                  color: selected
                      ? AppColors.indigo600.withValues(alpha: isDark ? 0.22 : 0.1)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onSelect(item.$1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Icon(
                            selected ? item.$4 : item.$3,
                            size: 19,
                            color: selected
                                ? (isDark
                                    ? AppColors.sky500
                                    : AppColors.indigo600)
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.$2,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: selected
                                    ? (isDark
                                        ? Colors.white
                                        : AppColors.indigo600)
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                          if (item.$5 > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.rose600,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${item.$5}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.profile?.fullName.isNotEmpty == true
                                ? c.profile!.fullName
                                : (c.profile?.email ?? ''),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          Text(
                            s.t('role_${c.myRole.value}'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: s.t('sign_out'),
                      icon: const Icon(Icons.logout_rounded, size: 19),
                      onPressed: () => c.repo.signOut(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'v${AppVersion.version}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: _themeTooltip(c.themeMode, s),
                      icon: Icon(_themeIcon(c.themeMode), size: 19),
                      onPressed: c.toggleTheme,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
