import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/models/models.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class AssociationsScreen extends StatefulWidget {
  final AppController controller;
  const AssociationsScreen({super.key, required this.controller});

  @override
  State<AssociationsScreen> createState() => _AssociationsScreenState();
}

class _AssociationsScreenState extends State<AssociationsScreen> {
  String _search = '';

  Future<void> _openCreateDialog() async {
    final c = widget.controller;
    final s = c.s;
    final org = c.activeOrg;
    if (org == null) return;

    if (c.licenses.isEmpty || c.hardware.isEmpty) {
      showAppSnackBar(
        context,
        '${s.t('licenses')} & ${s.t('hardware')} requis',
        isError: true,
      );
      return;
    }

    String selectedLicId = c.licenses.first.id;
    String selectedHwId = c.hardware.first.id;
    final seatsCtrl = TextEditingController(text: '1');
    final notesCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final lic = c.licenseById(selectedLicId);
          final requested = int.tryParse(seatsCtrl.text.trim()) ?? 1;
          final overCapacity =
              lic != null && (lic.seatsUsed + requested > lic.seatsTotal);

          return ResponsiveFormDialog(
            title: s.t('new_association'),
            desktopWidth: 480,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedLicId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('select_license')),
                  items: c.licenses
                      .map((l) => DropdownMenuItem(
                            value: l.id,
                            child: Text(
                                '${l.softwareName} (${l.seatsUsed}/${l.seatsTotal})'),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => selectedLicId = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedHwId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('select_hardware')),
                  items: c.hardware
                      .map((h) => DropdownMenuItem(
                            value: h.id,
                            child: Text(
                                '${h.deviceName} ${h.serialNumber.isNotEmpty ? "(${h.serialNumber})" : ""}'),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => selectedHwId = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: seatsCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setModalState(() {}),
                  decoration: InputDecoration(labelText: s.t('seats_allocated')),
                ),
                if (overCapacity) ...[
                  const SizedBox(height: 8),
                  Text(
                    s.t('seats_warning'),
                    style: const TextStyle(
                        color: AppColors.amber600, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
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
                        setModalState(() => saving = true);
                        try {
                          await c.repo.createLink(
                            LicenseHardwareLink(
                              id: '',
                              organizationId: org.id,
                              licenseId: selectedLicId,
                              hardwareId: selectedHwId,
                              seatsAllocated:
                                  (int.tryParse(seatsCtrl.text.trim()) ?? 1)
                                      .clamp(1, 9999),
                              notes: notesCtrl.text.trim(),
                            ),
                          );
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
          );
        },
      ),
    );
  }

  Future<void> _unlink(LicenseHardwareLink link) async {
    final s = widget.controller.s;
    final ok = await showConfirmDeleteDialog(
      context,
      title: s.t('unlink'),
      message: s.t('confirm_delete_msg'),
      cancelLabel: s.t('cancel'),
      confirmLabel: s.t('unlink'),
    );
    if (!ok) return;
    try {
      await widget.controller.repo.deleteLink(link.id);
      await widget.controller.refreshOrgData();
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final compact = MediaQuery.sizeOf(context).width < 700;

    final filtered = c.links.where((lk) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      final licName = c.licenseById(lk.licenseId)?.softwareName.toLowerCase() ?? '';
      final hwName = c.hardwareById(lk.hardwareId)?.deviceName.toLowerCase() ?? '';
      return licName.contains(q) || hwName.contains(q);
    }).toList();

    return ListView(
      padding: responsivePagePadding(context),
      children: [
        SectionHeader(
          title: s.t('associations'),
          subtitle: '${filtered.length} ${s.t('associations').toLowerCase()}',
          actions: [
            if (c.canEdit)
              FilledButton.icon(
                onPressed: _openCreateDialog,
                icon: const Icon(Icons.add_link_rounded),
                label: Text(s.t('new_association')),
              ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: compact ? double.infinity : 320,
          child: TextField(
            decoration: InputDecoration(
              hintText: s.t('search_hint'),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _search = v.trim()),
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          EmptyStateCard(
            icon: Icons.link_off_rounded,
            message: s.t('no_data'),
            action: c.canEdit
                ? FilledButton.icon(
                    onPressed: _openCreateDialog,
                    icon: const Icon(Icons.add_link_rounded),
                    label: Text(s.t('new_association')),
                  )
                : null,
          )
        else
          ...filtered.map((lk) {
            final lic = c.licenseById(lk.licenseId);
            final hw = c.hardwareById(lk.hardwareId);
            final client = c.clientById(lic?.clientId ?? hw?.clientId);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(compact ? 14 : 16),
                  child: compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.vpn_key_outlined,
                                    color: AppColors.indigo600, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        lic?.softwareName ?? lk.licenseId,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15),
                                      ),
                                      if (lic != null &&
                                          lic.publisher.isNotEmpty)
                                        Text(lic.publisher,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall),
                                    ],
                                  ),
                                ),
                                if (c.canEdit)
                                  IconButton(
                                    tooltip: s.t('unlink'),
                                    icon: const Icon(Icons.link_off_rounded,
                                        color: AppColors.rose600),
                                    onPressed: () => _unlink(lk),
                                  ),
                              ],
                            ),
                            const Divider(height: 16),
                            Row(
                              children: [
                                const Icon(Icons.devices_outlined,
                                    color: AppColors.emerald600, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        hw?.deviceName ?? lk.hardwareId,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15),
                                      ),
                                      if ((hw != null &&
                                              hw.serialNumber.isNotEmpty) ||
                                          client != null)
                                        Text(
                                          [
                                            if (hw != null &&
                                                hw.serialNumber.isNotEmpty)
                                              'S/N: ${hw.serialNumber}',
                                            if (client != null) client.name,
                                          ].join(' • '),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                    ],
                                  ),
                                ),
                                Chip(
                                  label: Text('${lk.seatsAllocated} poste(s)'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            const Icon(Icons.vpn_key_outlined,
                                color: AppColors.indigo600),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    lic?.softwareName ?? lk.licenseId,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                  if (lic != null && lic.publisher.isNotEmpty)
                                    Text(lic.publisher,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall),
                                ],
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Icon(Icons.compare_arrows_rounded,
                                  color: AppColors.sky500),
                            ),
                            const Icon(Icons.devices_outlined,
                                color: AppColors.emerald600),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hw?.deviceName ?? lk.hardwareId,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    [
                                      if (hw != null &&
                                          hw.serialNumber.isNotEmpty)
                                        'S/N: ${hw.serialNumber}',
                                      if (client != null) client.name,
                                    ].join(' • '),
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Chip(
                              label: Text('${lk.seatsAllocated} poste(s)'),
                              visualDensity: VisualDensity.compact,
                            ),
                            if (c.canEdit) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: s.t('unlink'),
                                icon: const Icon(Icons.link_off_rounded,
                                    color: AppColors.rose600),
                                onPressed: () => _unlink(lk),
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
