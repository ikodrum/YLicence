import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/widgets/app_shell.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class DashboardScreen extends StatelessWidget {
  final AppController controller;
  final ValueChanged<AppSection> onNavigate;

  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final s = c.s;
    final org = c.activeOrg;
    final alertThreshold = org?.alertDaysBefore ?? 30;
    final currency = org?.defaultCurrency ?? 'EUR';
    final compact = isCompactScreen(context);

    final licenses = c.licenses;
    final activeLicenses = licenses
        .where((l) => l.effectiveStatus(alertThreshold) == 'active')
        .length;
    final expiringLicenses = licenses
        .where((l) => l.effectiveStatus(alertThreshold) == 'expiring_soon')
        .length;
    final expiredLicenses = licenses
        .where((l) => l.effectiveStatus(alertThreshold) == 'expired')
        .length;

    final totalSeats =
        licenses.fold<int>(0, (sum, l) => sum + l.seatsTotal);
    final usedSeats =
        licenses.fold<int>(0, (sum, l) => sum + l.seatsUsed);
    final annualSpend =
        licenses.fold<double>(0, (sum, l) => sum + l.annualizedCost);

    final activeAlerts = c.alerts.where((a) => !a.isAcknowledged).toList();
    final recentDocs = c.documents.take(5).toList();

    return ListView(
      padding: responsivePagePadding(context),
      children: [
        SectionHeader(
          title: s.t('dashboard'),
          subtitle: org != null ? '${org.name} • ${s.t('app_tagline')}' : null,
          actions: [
            if (!c.canEdit)
              Chip(
                avatar: const Icon(Icons.visibility_outlined, size: 16),
                label: Text(s.t('read_only_hint')),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // KPI Grid — uniform tile dimensions across all breakpoints
        LayoutBuilder(
          builder: (ctx, constraints) {
            final width = constraints.maxWidth;
            final cols = width >= 1150
                ? 6
                : width >= 760
                    ? 3
                    : 2;
            final spacing = compact ? 10.0 : 14.0;
            final cards = [
              KpiCard(
                title: s.t('kpi_licenses'),
                value: '${licenses.length}',
                subtitle: '$activeLicenses ${s.t('active')}',
                icon: Icons.vpn_key_rounded,
                accent: AppColors.indigo600,
                onTap: () => onNavigate(AppSection.licenses),
              ),
              KpiCard(
                title: s.t('kpi_seats'),
                value: '$usedSeats / $totalSeats',
                subtitle: totalSeats > 0
                    ? '${((usedSeats / totalSeats) * 100).round()}%'
                    : '0%',
                icon: Icons.chair_alt_rounded,
                accent: AppColors.sky500,
                onTap: () => onNavigate(AppSection.associations),
              ),
              KpiCard(
                title: s.t('kpi_hardware'),
                value: '${c.hardware.length}',
                subtitle: '${c.links.length} ${s.t('associations').toLowerCase()}',
                icon: Icons.devices_rounded,
                accent: AppColors.emerald600,
                onTap: () => onNavigate(AppSection.hardware),
              ),
              KpiCard(
                title: s.t('kpi_clients'),
                value: '${c.clients.length}',
                subtitle: '${c.documents.length} ${s.t('documents').toLowerCase()}',
                icon: Icons.business_rounded,
                accent: AppColors.slate700,
                onTap: () => onNavigate(AppSection.clients),
              ),
              KpiCard(
                title: s.t('kpi_alerts'),
                value: '${activeAlerts.length}',
                subtitle: activeAlerts.isEmpty
                    ? s.t('no_upcoming')
                    : '${activeAlerts.length} ${s.t('alerts').toLowerCase()}',
                icon: Icons.notifications_active_rounded,
                accent: activeAlerts.isEmpty
                    ? AppColors.emerald600
                    : AppColors.rose600,
                onTap: () => onNavigate(AppSection.alerts),
              ),
              KpiCard(
                title: s.t('kpi_annual_spend'),
                value: formatMoney(annualSpend, currency),
                subtitle: '${licenses.length} ${s.t('licenses').toLowerCase()}',
                icon: Icons.payments_rounded,
                accent: AppColors.indigo500,
                onTap: () => onNavigate(AppSection.licenses),
              ),
            ];
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cards.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: spacing,
                mainAxisSpacing: spacing,
                mainAxisExtent: compact ? 136 : 150,
              ),
              itemBuilder: (_, index) => cards[index],
            );
          },
        ),
        const SizedBox(height: 16),

        // Distribution + Annual Spend Card
        Card(
          child: Padding(
            padding: EdgeInsets.all(compact ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      s.t('license_distribution'),
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${s.t('kpi_annual_spend')}: ${formatMoney(annualSpend, currency)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.indigo600),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (licenses.isEmpty)
                  Text(s.t('no_data'))
                else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 12,
                      child: Row(
                        children: [
                          if (activeLicenses > 0)
                            Expanded(
                              flex: activeLicenses,
                              child: Container(color: AppColors.emerald600),
                            ),
                          if (expiringLicenses > 0)
                            Expanded(
                              flex: expiringLicenses,
                              child: Container(color: AppColors.amber600),
                            ),
                          if (expiredLicenses > 0)
                            Expanded(
                              flex: expiredLicenses,
                              child: Container(color: AppColors.rose600),
                            ),
                          if (licenses.length -
                                  activeLicenses -
                                  expiringLicenses -
                                  expiredLicenses >
                              0)
                            Expanded(
                              flex: licenses.length -
                                  activeLicenses -
                                  expiringLicenses -
                                  expiredLicenses,
                              child: Container(color: AppColors.slate400),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _LegendDot(
                          color: AppColors.emerald600,
                          label: '${s.t('active')} ($activeLicenses)'),
                      _LegendDot(
                          color: AppColors.amber600,
                          label: '${s.t('expiring_soon')} ($expiringLicenses)'),
                      _LegendDot(
                          color: AppColors.rose600,
                          label: '${s.t('expired')} ($expiredLicenses)'),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        LayoutBuilder(
          builder: (ctx, constraints) {
            final twoCols = constraints.maxWidth >= 820;
            final upcomingCard = Card(
              child: Padding(
                padding: EdgeInsets.all(compact ? 16 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.t('upcoming_expirations'),
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton(
                          onPressed: () => onNavigate(AppSection.alerts),
                          child: Text(s.t('alerts')),
                        ),
                      ],
                    ),
                    const Divider(),
                    if (activeAlerts.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(s.t('no_upcoming')),
                      )
                    else
                      ...activeAlerts.take(6).map((a) {
                        final isCrit = a.daysRemaining <= 7;
                        final color =
                            isCrit ? AppColors.rose600 : AppColors.amber600;
                        final daysTxt = a.daysRemaining < 0
                            ? '${-a.daysRemaining}${s.t('days_ago')}'
                            : a.daysRemaining == 0
                                ? s.t('today')
                                : '${a.daysRemaining}${s.t('days_left')}';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            a.entityType == 'license'
                                ? Icons.vpn_key_outlined
                                : Icons.devices_outlined,
                            color: color,
                          ),
                          title: Text(a.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                              '${s.t('alert_${a.alertKind}')} • ${formatDisplayDate(a.targetDate)}'),
                          trailing: StatusBadge(label: daysTxt, color: color),
                        );
                      }),
                  ],
                ),
              ),
            );

            final docsCard = Card(
              child: Padding(
                padding: EdgeInsets.all(compact ? 16 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.t('recent_documents'),
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton(
                          onPressed: () => onNavigate(AppSection.documents),
                          child: Text(s.t('documents')),
                        ),
                      ],
                    ),
                    const Divider(),
                    if (recentDocs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(s.t('no_data')),
                      )
                    else
                      ...recentDocs.map((d) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.description_outlined),
                            title: Text(d.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              '${s.t(d.docType)} • ${d.fileName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: d.amount != null
                                ? Text(
                                    formatMoney(d.amount, d.currency),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  )
                                : null,
                          )),
                  ],
                ),
              ),
            );

            if (!twoCols) {
              return Column(
                children: [
                  upcomingCard,
                  const SizedBox(height: 14),
                  docsCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: upcomingCard),
                const SizedBox(width: 16),
                Expanded(child: docsCard),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 13)),
      ],
    );
  }
}
