import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/config/app_version.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/screens/backup_screen.dart';
import 'package:ylicence/ui/screens/organization_screen.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class SettingsScreen extends StatefulWidget {
  final AppController controller;
  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _tabIndex = 0; // 0: Organisation, 1: Sauvegarde, 2: Préférences

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final compact = isCompactScreen(context);

    return ListView(
      padding: responsivePagePadding(context),
      children: [
        SectionHeader(
          title: s.t('settings'),
          subtitle: s.t('settings_subtitle'),
        ),
        const SizedBox(height: 14),
        _SettingsTabBar(
          selectedIndex: _tabIndex,
          compact: compact,
          tabs: [
            (Icons.groups_outlined, s.t('organization')),
            (Icons.backup_outlined, s.t('backup')),
            (Icons.tune_rounded, s.t('preferences')),
          ],
          onChanged: (idx) => setState(() => _tabIndex = idx),
        ),
        const SizedBox(height: 18),
        if (_tabIndex == 0)
          OrganizationScreen(controller: c, embedded: true)
        else if (_tabIndex == 1)
          BackupScreen(controller: c, embedded: true)
        else
          _PreferencesPanel(controller: c),
      ],
    );
  }
}

class _SettingsTabBar extends StatelessWidget {
  final int selectedIndex;
  final bool compact;
  final List<(IconData, String)> tabs;
  final ValueChanged<int> onChanged;

  const _SettingsTabBar({
    required this.selectedIndex,
    required this.compact,
    required this.tabs,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.slate900 : AppColors.slate100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.slate800 : AppColors.slate200,
        ),
      ),
      child: Row(
        children: [
          for (int i = 0; i < tabs.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 6 : 12,
                    vertical: compact ? 9 : 10,
                  ),
                  decoration: BoxDecoration(
                    color: selectedIndex == i
                        ? (isDark ? AppColors.slate800 : Colors.white)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: selectedIndex == i && !isDark
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: compact
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              tabs[i].$1,
                              size: 18,
                              color: selectedIndex == i
                                  ? (isDark
                                      ? AppColors.sky500
                                      : AppColors.indigo600)
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                tabs[i].$2,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selectedIndex == i
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selectedIndex == i
                                      ? (isDark
                                          ? Colors.white
                                          : AppColors.indigo600)
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              tabs[i].$1,
                              size: 18,
                              color: selectedIndex == i
                                  ? (isDark
                                      ? AppColors.sky500
                                      : AppColors.indigo600)
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                tabs[i].$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: selectedIndex == i
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selectedIndex == i
                                      ? (isDark
                                          ? Colors.white
                                          : AppColors.indigo600)
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PreferencesPanel extends StatelessWidget {
  final AppController controller;
  const _PreferencesPanel({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final s = c.s;
    final compact = isCompactScreen(context);

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Card(
          child: Padding(
            padding: EdgeInsets.all(compact ? 14 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('appearance'),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                _CompactThemeModeBar(
                  selected: c.themeMode,
                  options: [
                    (
                      ThemeMode.system,
                      Icons.brightness_auto_outlined,
                      s.t('theme_auto'),
                    ),
                    (
                      ThemeMode.light,
                      Icons.light_mode_outlined,
                      s.t('theme_light'),
                    ),
                    (
                      ThemeMode.dark,
                      Icons.dark_mode_outlined,
                      s.t('theme_dark'),
                    ),
                  ],
                  onChanged: c.setThemeMode,
                ),
                if (c.themeMode == ThemeMode.system) ...[
                  const SizedBox(height: 8),
                  Text(
                    s.t('theme_auto_hint'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: EdgeInsets.all(compact ? 16 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t('notifications'),
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.t('alert_notifications_android')),
                    subtitle: Text(s.t('alert_notifications_desc')),
                    secondary: const Icon(Icons.notifications_active_outlined),
                    value: c.notificationsEnabled,
                    onChanged: (v) async {
                      final ok = await c.setNotificationsEnabled(v);
                      if (v && !ok && context.mounted) {
                        showAppSnackBar(
                          context,
                          s.t('notifications_permission_denied'),
                          isError: true,
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: c.notificationsEnabled
                          ? () async {
                              final sent = await c.sendTestNotification();
                              if (context.mounted) {
                                showAppSnackBar(
                                  context,
                                  sent
                                      ? s.t('test_notification_sent')
                                      : s.t('notifications_permission_denied'),
                                  isError: !sent,
                                );
                              }
                            }
                          : null,
                      icon: const Icon(Icons.send_outlined, size: 17),
                      label: Text(s.t('test_notification')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: EdgeInsets.all(compact ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('account'),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(
                    c.profile?.fullName.isNotEmpty == true
                        ? c.profile!.fullName
                        : (c.profile?.email ?? ''),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${c.profile?.email ?? ''} • ${s.t('role_${c.myRole.value}')}',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'YLicence v${AppVersion.full}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _showChangePasswordDialog(context),
                          icon: const Icon(Icons.lock_reset_rounded, size: 18),
                          label: Text(s.t('change_password')),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.rose600,
                            side: BorderSide(
                                color: AppColors.rose600.withValues(alpha: 0.4)),
                          ),
                          onPressed: () => c.repo.signOut(),
                          icon: const Icon(Icons.logout_rounded),
                          label: Text(s.t('sign_out')),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
      ),
    );
  }

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final s = controller.s;
    final passCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => ResponsiveFormDialog(
          title: s.t('change_password'),
          desktopWidth: 400,
          body: TextField(
            controller: passCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: '${s.t('new_password')} (min 6)',
              prefixIcon: const Icon(Icons.lock_outline),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: Text(s.t('cancel')),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (passCtrl.text.length < 6) return;
                      setModalState(() => saving = true);
                      try {
                        await controller.repo.updatePassword(passCtrl.text);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (context.mounted) {
                          showAppSnackBar(context, s.t('password_updated'));
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          showAppSnackBar(ctx, e.toString(), isError: true);
                        }
                      } finally {
                        if (ctx.mounted) setModalState(() => saving = false);
                      }
                    },
              child: Text(s.t('save')),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactThemeModeBar extends StatelessWidget {
  final ThemeMode selected;
  final List<(ThemeMode, IconData, String)> options;
  final ValueChanged<ThemeMode> onChanged;

  const _CompactThemeModeBar({
    required this.selected,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.slate900 : AppColors.slate100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? AppColors.slate800 : AppColors.slate200,
        ),
      ),
      child: Row(
        children: [
          for (final opt in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(opt.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: selected == opt.$1
                        ? (isDark ? AppColors.slate800 : Colors.white)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: selected == opt.$1 && !isDark
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 3,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        opt.$2,
                        size: 15,
                        color: selected == opt.$1
                            ? (isDark ? AppColors.sky500 : AppColors.indigo600)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            opt.$3,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: selected == opt.$1
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected == opt.$1
                                  ? (isDark
                                      ? Colors.white
                                      : AppColors.indigo600)
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
