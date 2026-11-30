import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/models/models.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/widgets/app_shell.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class AlertsScreen extends StatefulWidget {
  final AppController controller;
  final ValueChanged<AppSection> onNavigate;

  const AlertsScreen({
    super.key,
    required this.controller,
    required this.onNavigate,
  });

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  bool _showAcknowledged = true;
  String _filterType = 'all'; // all | license | hardware

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final org = c.activeOrg;
    final compact = MediaQuery.sizeOf(context).width < 650;

    final filtered = c.alerts.where((a) {
      if (!_showAcknowledged && a.isAcknowledged) return false;
      if (_filterType != 'all' && a.entityType != _filterType) return false;
      return true;
    }).toList();

    return ListView(
      padding: responsivePagePadding(context),
      children: [
        SectionHeader(
          title: s.t('alerts'),
          subtitle:
              '${s.t('alerts_subtitle')} (${org?.alertDaysBefore ?? 30}j)',
          actions: [
            FilterChip(
              label: Text(s.t('acknowledged')),
              selected: _showAcknowledged,
              onSelected: (v) => setState(() => _showAcknowledged = v),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SegmentedButton<String>(
          showSelectedIcon: !compact,
          segments: [
            ButtonSegment(value: 'all', label: Text(s.t('all'))),
            ButtonSegment(value: 'license', label: Text(s.t('licenses'))),
            ButtonSegment(value: 'hardware', label: Text(s.t('hardware'))),
          ],
          selected: {_filterType},
          onSelectionChanged: (v) => setState(() => _filterType = v.first),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          EmptyStateCard(
            icon: Icons.check_circle_outline_rounded,
            message: s.t('no_upcoming'),
          )
        else
          ...filtered.map((a) {
            final isCrit = a.severity == AlertSeverity.critical;
            final color = a.isAcknowledged
                ? AppColors.slate500
                : (isCrit ? AppColors.rose600 : AppColors.amber600);
            final daysTxt = a.daysRemaining < 0
                ? '${-a.daysRemaining}${s.t('days_ago')}'
                : a.daysRemaining == 0
                    ? s.t('today')
                    : '${a.daysRemaining}${s.t('days_left')}';
            final client = c.clientById(a.clientId);

            final infoColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(label: daysTxt, color: color),
                    if (a.isAcknowledged)
                      Chip(
                        label: Text(s.t('acknowledged'),
                            style: const TextStyle(fontSize: 11)),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    s.t('alert_${a.alertKind}'),
                    formatDisplayDate(a.targetDate),
                    if (a.subtitle.isNotEmpty) a.subtitle,
                    if (client != null) client.name,
                  ].join(' • '),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );

            final actionWidgets = <Widget>[
              if (c.canEdit && org != null)
                if (a.isAcknowledged)
                  TextButton(
                    onPressed: () async {
                      await c.repo.reopenAlert(
                        orgId: org.id,
                        entityType: a.entityType,
                        entityId: a.entityId,
                        alertKind: a.alertKind,
                      );
                      await c.refreshOrgData();
                    },
                    child: Text(s.t('reopen')),
                  )
                else
                  OutlinedButton(
                    onPressed: () async {
                      await c.repo.acknowledgeAlert(
                        orgId: org.id,
                        entityType: a.entityType,
                        entityId: a.entityId,
                        alertKind: a.alertKind,
                      );
                      await c.refreshOrgData();
                    },
                    child: Text(s.t('acknowledge')),
                  ),
              IconButton(
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                onPressed: () => widget.onNavigate(
                  a.entityType == 'license'
                      ? AppSection.licenses
                      : AppSection.hardware,
                ),
              ),
            ];

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(compact ? 14 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              a.entityType == 'license'
                                  ? Icons.vpn_key_outlined
                                  : Icons.devices_outlined,
                              color: color,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: infoColumn),
                          if (!compact) ...[
                            const SizedBox(width: 12),
                            ...actionWidgets,
                          ],
                        ],
                      ),
                      if (compact) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: actionWidgets,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
