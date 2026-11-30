import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/models/models.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class LicensesScreen extends StatefulWidget {
  final AppController controller;
  const LicensesScreen({super.key, required this.controller});

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _statusFilter = 'all';
  String? _clientFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openEditor([SoftwareLicense? existing]) async {
    final c = widget.controller;
    final s = c.s;
    final org = c.activeOrg;
    if (org == null) return;

    final nameCtrl = TextEditingController(text: existing?.softwareName ?? '');
    final pubCtrl = TextEditingController(text: existing?.publisher ?? '');
    final keyCtrl = TextEditingController(text: existing?.licenseKey ?? '');
    final seatsCtrl =
        TextEditingController(text: '${existing?.seatsTotal ?? 1}');
    final costCtrl = TextEditingController(
        text: existing?.cost != null ? existing!.cost!.toString() : '');
    final vendorCtrl = TextEditingController(text: existing?.vendor ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    String? clientId = existing?.clientId;
    String licenseType = existing?.licenseType ?? 'subscription';
    String status = existing?.status ?? 'active';
    String billingCycle = existing?.billingCycle ?? 'yearly';
    String currency = existing?.currency ?? org.defaultCurrency;
    bool autoRenew = existing?.autoRenew ?? false;
    DateTime? activationDate = existing?.activationDate;
    DateTime? purchaseDate = existing?.purchaseDate;
    DateTime? renewalDate = existing?.renewalDate;
    DateTime? expirationDate = existing?.expirationDate;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => ResponsiveFormDialog(
          title: existing == null ? s.t('new_license') : s.t('edit_license'),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration:
                    InputDecoration(labelText: '${s.t('software_name')} *'),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: TextField(
                  controller: pubCtrl,
                  decoration: InputDecoration(labelText: s.t('publisher')),
                ),
                second: DropdownButtonFormField<String?>(
                  initialValue: clientId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('client')),
                  items: [
                    DropdownMenuItem<String?>(
                        value: null, child: Text(s.t('no_client'))),
                    ...c.clients.map((cl) => DropdownMenuItem<String?>(
                        value: cl.id, child: Text(cl.name))),
                  ],
                  onChanged: (v) => setModalState(() => clientId = v),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: keyCtrl,
                decoration: InputDecoration(
                  labelText: s.t('license_key'),
                  suffixIcon: buildScanSuffixIcon(
                    context: ctx,
                    controller: keyCtrl,
                    title: s.t('scan_license_key'),
                    initialMode: 'ocr',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: DropdownButtonFormField<String>(
                  initialValue: licenseType,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('license_type')),
                  items: const [
                    'subscription',
                    'perpetual',
                    'volume',
                    'oem',
                    'trial',
                    'open_source',
                  ]
                      .map((v) =>
                          DropdownMenuItem(value: v, child: Text(s.t(v))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => licenseType = v);
                  },
                ),
                second: DropdownButtonFormField<String>(
                  initialValue: status,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('status')),
                  items: const [
                    'active',
                    'expiring_soon',
                    'expired',
                    'suspended',
                    'revoked',
                  ]
                      .map((v) =>
                          DropdownMenuItem(value: v, child: Text(s.t(v))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => status = v);
                  },
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: TextField(
                  controller: seatsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: s.t('seats_total')),
                ),
                second: DropdownButtonFormField<String>(
                  initialValue: billingCycle,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('billing_cycle')),
                  items: const ['yearly', 'monthly', 'one_time', 'custom']
                      .map((v) =>
                          DropdownMenuItem(value: v, child: Text(s.t(v))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => billingCycle = v);
                  },
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: TextField(
                  controller: costCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      InputDecoration(labelText: '${s.t('cost')} ($currency)'),
                ),
                second: TextField(
                  controller: vendorCtrl,
                  decoration: InputDecoration(labelText: s.t('vendor')),
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: DatePickerField(
                  label: s.t('activation_date'),
                  value: activationDate,
                  onChanged: (d) => setModalState(() => activationDate = d),
                ),
                second: DatePickerField(
                  label: s.t('purchase_date'),
                  value: purchaseDate,
                  onChanged: (d) => setModalState(() => purchaseDate = d),
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: DatePickerField(
                  label: s.t('renewal_date'),
                  value: renewalDate,
                  onChanged: (d) => setModalState(() => renewalDate = d),
                ),
                second: DatePickerField(
                  label: s.t('expiration_date'),
                  value: expirationDate,
                  onChanged: (d) => setModalState(() => expirationDate = d),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.t('auto_renew')),
                value: autoRenew,
                onChanged: (v) => setModalState(() => autoRenew = v),
              ),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(labelText: s.t('notes')),
              ),
            ],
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
                      if (nameCtrl.text.trim().isEmpty) return;
                      setModalState(() => saving = true);
                      try {
                        final item = SoftwareLicense(
                          id: existing?.id ?? '',
                          organizationId: org.id,
                          clientId: clientId,
                          softwareName: nameCtrl.text.trim(),
                          publisher: pubCtrl.text.trim(),
                          licenseKey: keyCtrl.text.trim(),
                          licenseType: licenseType,
                          status: status,
                          seatsTotal:
                              (int.tryParse(seatsCtrl.text.trim()) ?? 1)
                                  .clamp(1, 99999),
                          activationDate: activationDate,
                          purchaseDate: purchaseDate,
                          renewalDate: renewalDate,
                          expirationDate: expirationDate,
                          autoRenew: autoRenew,
                          billingCycle: billingCycle,
                          cost: parseDouble(costCtrl.text.trim()),
                          currency: currency,
                          vendor: vendorCtrl.text.trim(),
                          notes: notesCtrl.text.trim(),
                        );
                        await c.repo.saveLicense(item, isNew: existing == null);
                        await c.refreshOrgData();
                        if (ctx.mounted) Navigator.of(ctx).pop();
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

  Future<void> _deleteLicense(SoftwareLicense item) async {
    final s = widget.controller.s;
    final ok = await showConfirmDeleteDialog(
      context,
      title: s.t('confirm_delete'),
      message: '${item.softwareName} — ${s.t('confirm_delete_msg')}',
      cancelLabel: s.t('cancel'),
      confirmLabel: s.t('delete'),
    );
    if (!ok) return;
    try {
      await widget.controller.repo.deleteLicense(item.id);
      await widget.controller.refreshOrgData();
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final threshold = c.activeOrg?.alertDaysBefore ?? 30;
    final compact = isCompactScreen(context);

    final filtered = c.licenses.where((l) {
      final eff = l.effectiveStatus(threshold);
      if (_statusFilter != 'all' && eff != _statusFilter) return false;
      if (_clientFilter != null && l.clientId != _clientFilter) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        final clientName = c.clientById(l.clientId)?.name.toLowerCase() ?? '';
        return l.softwareName.toLowerCase().contains(q) ||
            l.publisher.toLowerCase().contains(q) ||
            l.licenseKey.toLowerCase().contains(q) ||
            clientName.contains(q);
      }
      return true;
    }).toList();

    return ListView(
      padding: responsivePagePadding(context),
      children: [
        SectionHeader(
          title: s.t('licenses'),
          subtitle: '${filtered.length} / ${c.licenses.length}',
          actions: [
            if (c.canEdit)
              FilledButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add_rounded),
                label: Text(s.t('new_license')),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (compact) ...[
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: s.t('search_hint'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: buildScanSuffixIcon(
                context: context,
                controller: _searchCtrl,
                title: s.t('scan_search'),
                initialMode: 'ocr',
                onScanned: () => setState(() => _search = _searchCtrl.text.trim()),
              ),
            ),
            onChanged: (v) => setState(() => _search = v.trim()),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _statusFilter,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('status')),
                  items: ['all', 'active', 'expiring_soon', 'expired', 'suspended']
                      .map((v) => DropdownMenuItem(value: v, child: Text(s.t(v))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _statusFilter = v);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _clientFilter,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('client')),
                  items: [
                    DropdownMenuItem<String?>(value: null, child: Text(s.t('all'))),
                    ...c.clients.map((cl) =>
                        DropdownMenuItem<String?>(value: cl.id, child: Text(cl.name))),
                  ],
                  onChanged: (v) => setState(() => _clientFilter = v),
                ),
              ),
            ],
          ),
        ] else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  decoration: InputDecoration(
                    hintText: s.t('search_hint'),
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                  onChanged: (v) => setState(() => _search = v.trim()),
                ),
              ),
              SizedBox(
                width: 190,
                child: DropdownButtonFormField<String>(
                  initialValue: _statusFilter,
                  decoration: InputDecoration(labelText: s.t('status')),
                  items: ['all', 'active', 'expiring_soon', 'expired', 'suspended']
                      .map((v) => DropdownMenuItem(value: v, child: Text(s.t(v))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _statusFilter = v);
                  },
                ),
              ),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String?>(
                  initialValue: _clientFilter,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('client')),
                  items: [
                    DropdownMenuItem<String?>(value: null, child: Text(s.t('all'))),
                    ...c.clients.map((cl) =>
                        DropdownMenuItem<String?>(value: cl.id, child: Text(cl.name))),
                  ],
                  onChanged: (v) => setState(() => _clientFilter = v),
                ),
              ),
            ],
          ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          EmptyStateCard(
            icon: Icons.vpn_key_outlined,
            message: s.t('no_data'),
            action: c.canEdit
                ? FilledButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add),
                    label: Text(s.t('new_license')),
                  )
                : null,
          )
        else
          ...filtered.map((lic) {
            final eff = lic.effectiveStatus(threshold);
            final client = c.clientById(lic.clientId);
            final linkedHwCount =
                c.links.where((lk) => lk.licenseId == lic.id).length;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(compact ? 14 : 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lic.softwareName,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    StatusBadge.forLicenseStatus(eff, s.t(eff)),
                                    Chip(
                                      label: Text(s.t(lic.licenseType),
                                          style: const TextStyle(fontSize: 12)),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ],
                                ),
                                if (lic.publisher.isNotEmpty ||
                                    client != null ||
                                    lic.vendor.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    [
                                      if (lic.publisher.isNotEmpty) lic.publisher,
                                      if (client != null) client.name,
                                      if (lic.vendor.isNotEmpty) lic.vendor,
                                    ].join(' • '),
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (c.canEdit)
                            compact
                                ? PopupMenuButton<String>(
                                    onSelected: (v) {
                                      if (v == 'edit') _openEditor(lic);
                                      if (v == 'delete') _deleteLicense(lic);
                                    },
                                    itemBuilder: (_) => [
                                      PopupMenuItem(
                                          value: 'edit',
                                          child: Text(s.t('edit'))),
                                      PopupMenuItem(
                                          value: 'delete',
                                          child: Text(s.t('delete'),
                                              style: const TextStyle(
                                                  color: AppColors.rose600))),
                                    ],
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: s.t('edit'),
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => _openEditor(lic),
                                      ),
                                      IconButton(
                                        tooltip: s.t('delete'),
                                        icon: const Icon(Icons.delete_outline,
                                            color: AppColors.rose600),
                                        onPressed: () => _deleteLicense(lic),
                                      ),
                                    ],
                                  ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LicenseKeyChip(
                        licenseKey: lic.licenseKey,
                        copiedMessage: s.t('copied'),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          _InfoPill(
                            icon: Icons.chair_alt_outlined,
                            label:
                                '${s.t('seats_used')}: ${lic.seatsUsed}/${lic.seatsTotal}',
                          ),
                          _InfoPill(
                            icon: Icons.devices_outlined,
                            label: '$linkedHwCount ${s.t('hardware').toLowerCase()}',
                          ),
                          _InfoPill(
                            icon: Icons.event_outlined,
                            label:
                                '${s.t('expiration_date')}: ${formatDisplayDate(lic.expirationDate)}',
                          ),
                          if (lic.renewalDate != null)
                            _InfoPill(
                              icon: Icons.autorenew_rounded,
                              label:
                                  '${s.t('renewal_date')}: ${formatDisplayDate(lic.renewalDate)}',
                            ),
                          if (lic.cost != null)
                            _InfoPill(
                              icon: Icons.payments_outlined,
                              label:
                                  '${formatMoney(lic.cost, lic.currency)} (${s.t(lic.billingCycle)})',
                            ),
                        ],
                      ),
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

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon,
            size: 15, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Flexible(child: Text(label, style: const TextStyle(fontSize: 13))),
      ],
    );
  }
}
