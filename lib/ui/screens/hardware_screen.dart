import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:ylicence/core/models/models.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class HardwareScreen extends StatefulWidget {
  final AppController controller;
  const HardwareScreen({super.key, required this.controller});

  @override
  State<HardwareScreen> createState() => _HardwareScreenState();
}

class _HardwareScreenState extends State<HardwareScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _statusFilter = 'all';
  String? _clientFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openEditor([HardwareAsset? existing]) async {
    final c = widget.controller;
    final s = c.s;
    final org = c.activeOrg;
    if (org == null) return;

    final nameCtrl = TextEditingController(text: existing?.deviceName ?? '');
    final mfgCtrl = TextEditingController(text: existing?.manufacturer ?? '');
    final modelCtrl = TextEditingController(text: existing?.model ?? '');
    final serialCtrl = TextEditingController(text: existing?.serialNumber ?? '');
    final tagCtrl = TextEditingController(text: existing?.assetTag ?? '');
    final assignedCtrl = TextEditingController(text: existing?.assignedTo ?? '');
    final priceCtrl = TextEditingController(
        text: existing?.purchasePrice != null
            ? existing!.purchasePrice!.toString()
            : '');
    final supplierCtrl = TextEditingController(text: existing?.supplier ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    String? clientId = existing?.clientId;
    String deviceType = existing?.deviceType ?? 'workstation';
    String status = existing?.status ?? 'active';
    String currency = existing?.currency ?? org.defaultCurrency;
    DateTime? purchaseDate = existing?.purchaseDate;
    DateTime? warrantyDate = existing?.warrantyExpiration;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => ResponsiveFormDialog(
          title: existing == null ? s.t('new_hardware') : s.t('edit_hardware'),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration:
                    InputDecoration(labelText: '${s.t('device_name')} *'),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: DropdownButtonFormField<String>(
                  initialValue: deviceType,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('device_type')),
                  items: const [
                    'workstation',
                    'laptop',
                    'server',
                    'mobile',
                    'tablet',
                    'network',
                    'peripheral',
                    'other',
                  ]
                      .map((v) =>
                          DropdownMenuItem(value: v, child: Text(s.t(v))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => deviceType = v);
                  },
                ),
                second: DropdownButtonFormField<String>(
                  initialValue: status,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('status')),
                  items: const [
                    'active',
                    'in_stock',
                    'maintenance',
                    'retired',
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
                  controller: mfgCtrl,
                  decoration: InputDecoration(labelText: s.t('manufacturer')),
                ),
                second: TextField(
                  controller: modelCtrl,
                  decoration: InputDecoration(labelText: s.t('model')),
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: TextField(
                  controller: serialCtrl,
                  decoration: InputDecoration(
                    labelText: s.t('serial_number'),
                    suffixIcon: buildScanSuffixIcon(
                      context: ctx,
                      controller: serialCtrl,
                      title: s.t('scan_serial_number'),
                      initialMode: 'barcode',
                    ),
                  ),
                ),
                second: TextField(
                  controller: tagCtrl,
                  decoration: InputDecoration(
                    labelText: s.t('asset_tag'),
                    suffixIcon: buildScanSuffixIcon(
                      context: ctx,
                      controller: tagCtrl,
                      title: s.t('scan_asset_tag'),
                      initialMode: 'barcode',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: DropdownButtonFormField<String?>(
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
                second: TextField(
                  controller: assignedCtrl,
                  decoration: InputDecoration(labelText: s.t('assigned_to')),
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: TextField(
                  controller: priceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: '${s.t('purchase_price')} ($currency)'),
                ),
                second: TextField(
                  controller: supplierCtrl,
                  decoration: InputDecoration(labelText: s.t('supplier')),
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: DatePickerField(
                  label: s.t('purchase_date'),
                  value: purchaseDate,
                  onChanged: (d) => setModalState(() => purchaseDate = d),
                ),
                second: DatePickerField(
                  label: s.t('warranty_expiration'),
                  value: warrantyDate,
                  onChanged: (d) => setModalState(() => warrantyDate = d),
                ),
              ),
              const SizedBox(height: 12),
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
                        final item = HardwareAsset(
                          id: existing?.id ?? '',
                          organizationId: org.id,
                          clientId: clientId,
                          deviceName: nameCtrl.text.trim(),
                          deviceType: deviceType,
                          manufacturer: mfgCtrl.text.trim(),
                          model: modelCtrl.text.trim(),
                          serialNumber: serialCtrl.text.trim(),
                          assetTag: tagCtrl.text.trim(),
                          assignedTo: assignedCtrl.text.trim(),
                          status: status,
                          purchaseDate: purchaseDate,
                          purchasePrice: parseDouble(priceCtrl.text.trim()),
                          currency: currency,
                          supplier: supplierCtrl.text.trim(),
                          warrantyExpiration: warrantyDate,
                          notes: notesCtrl.text.trim(),
                        );
                        await c.repo.saveHardware(item, isNew: existing == null);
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

  Future<void> _deleteHardware(HardwareAsset item) async {
    final s = widget.controller.s;
    final ok = await showConfirmDeleteDialog(
      context,
      title: s.t('confirm_delete'),
      message: '${item.deviceName} — ${s.t('confirm_delete_msg')}',
      cancelLabel: s.t('cancel'),
      confirmLabel: s.t('delete'),
    );
    if (!ok) return;
    try {
      await widget.controller.repo.deleteHardware(item.id);
      await widget.controller.refreshOrgData();
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final compact = isCompactScreen(context);

    final filtered = c.hardware.where((h) {
      if (_statusFilter != 'all' && h.status != _statusFilter) return false;
      if (_clientFilter != null && h.clientId != _clientFilter) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        final clientName = c.clientById(h.clientId)?.name.toLowerCase() ?? '';
        return h.deviceName.toLowerCase().contains(q) ||
            h.serialNumber.toLowerCase().contains(q) ||
            h.assetTag.toLowerCase().contains(q) ||
            h.manufacturer.toLowerCase().contains(q) ||
            h.model.toLowerCase().contains(q) ||
            clientName.contains(q);
      }
      return true;
    }).toList();

    return ListView(
      padding: responsivePagePadding(context),
      children: [
        SectionHeader(
          title: s.t('hardware'),
          subtitle: '${filtered.length} / ${c.hardware.length}',
          actions: [
            if (c.canEdit)
              FilledButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add_rounded),
                label: Text(s.t('new_hardware')),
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
                initialMode: 'barcode',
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
                  items: ['all', 'active', 'in_stock', 'maintenance', 'retired']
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
                  items: ['all', 'active', 'in_stock', 'maintenance', 'retired']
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
            icon: Icons.devices_outlined,
            message: s.t('no_data'),
            action: c.canEdit
                ? FilledButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add),
                    label: Text(s.t('new_hardware')),
                  )
                : null,
          )
        else
          ...filtered.map((hw) {
            final client = c.clientById(hw.clientId);
            final linkedLicCount =
                c.links.where((lk) => lk.hardwareId == hw.id).length;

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
                                  hw.deviceName,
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
                                    StatusBadge.forHardwareStatus(
                                        hw.status, s.t(hw.status)),
                                    Chip(
                                      label: Text(s.t(hw.deviceType),
                                          style: const TextStyle(fontSize: 12)),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ],
                                ),
                                if (hw.manufacturer.isNotEmpty ||
                                    hw.model.isNotEmpty ||
                                    client != null ||
                                    hw.assignedTo.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    [
                                      if (hw.manufacturer.isNotEmpty ||
                                          hw.model.isNotEmpty)
                                        '${hw.manufacturer} ${hw.model}'.trim(),
                                      if (client != null) client.name,
                                      if (hw.assignedTo.isNotEmpty) hw.assignedTo,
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
                                      if (v == 'edit') _openEditor(hw);
                                      if (v == 'delete') _deleteHardware(hw);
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
                                        onPressed: () => _openEditor(hw),
                                      ),
                                      IconButton(
                                        tooltip: s.t('delete'),
                                        icon: const Icon(Icons.delete_outline,
                                            color: AppColors.rose600),
                                        onPressed: () => _deleteHardware(hw),
                                      ),
                                    ],
                                  ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (hw.serialNumber.isNotEmpty)
                            InkWell(
                              onTap: () {
                                Clipboard.setData(
                                    ClipboardData(text: hw.serialNumber));
                                showAppSnackBar(context, s.t('copied'));
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.qr_code_2_rounded, size: 16),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      'S/N: ${hw.serialNumber}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.copy_rounded, size: 13),
                                ],
                              ),
                            ),
                          Text(
                            '${s.t('licenses')}: $linkedLicCount',
                            style: const TextStyle(fontSize: 13),
                          ),
                          Text(
                            '${s.t('warranty_expiration')}: ${formatDisplayDate(hw.warrantyExpiration)}',
                            style: const TextStyle(fontSize: 13),
                          ),
                          if (hw.purchasePrice != null)
                            Text(
                              '${s.t('purchase_price')}: ${formatMoney(hw.purchasePrice, hw.currency)}',
                              style: const TextStyle(fontSize: 13),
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
