import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/models/models.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class ClientsScreen extends StatefulWidget {
  final AppController controller;
  const ClientsScreen({super.key, required this.controller});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  String _search = '';

  Future<void> _openEditor([ClientModel? existing]) async {
    final c = widget.controller;
    final s = c.s;
    final org = c.activeOrg;
    if (org == null) return;

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final codeCtrl = TextEditingController(text: existing?.companyCode ?? '');
    final contactCtrl =
        TextEditingController(text: existing?.contactName ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => ResponsiveFormDialog(
          title: existing == null ? s.t('new_client') : s.t('edit_client'),
          desktopWidth: 500,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration:
                    InputDecoration(labelText: '${s.t('client_name')} *'),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: TextField(
                  controller: codeCtrl,
                  decoration: InputDecoration(labelText: s.t('company_code')),
                ),
                second: TextField(
                  controller: contactCtrl,
                  decoration: InputDecoration(labelText: s.t('contact_name')),
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(labelText: s.t('email')),
                ),
                second: TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: s.t('phone')),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addrCtrl,
                decoration: InputDecoration(labelText: s.t('address')),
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
                        final item = ClientModel(
                          id: existing?.id ?? '',
                          organizationId: org.id,
                          name: nameCtrl.text.trim(),
                          companyCode: codeCtrl.text.trim(),
                          contactName: contactCtrl.text.trim(),
                          email: emailCtrl.text.trim(),
                          phone: phoneCtrl.text.trim(),
                          address: addrCtrl.text.trim(),
                          notes: notesCtrl.text.trim(),
                        );
                        await c.repo.saveClient(item, isNew: existing == null);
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

  Future<void> _showClientDetails(ClientModel client) async {
    final c = widget.controller;
    final s = c.s;
    final clientLicenses =
        c.licenses.where((l) => l.clientId == client.id).toList();
    final clientHw =
        c.hardware.where((h) => h.clientId == client.id).toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => ResponsiveFormDialog(
        title: client.name,
        desktopWidth: 560,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (client.contactName.isNotEmpty ||
                client.email.isNotEmpty ||
                client.phone.isNotEmpty)
              Text([
                if (client.contactName.isNotEmpty) client.contactName,
                if (client.email.isNotEmpty) client.email,
                if (client.phone.isNotEmpty) client.phone,
              ].join(' • ')),
            if (client.address.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(client.address),
            ],
            const Divider(height: 24),
            Text(
              '${s.t('linked_licenses')} (${clientLicenses.length})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            if (clientLicenses.isEmpty)
              Text(s.t('no_data'))
            else
              ...clientLicenses.map((l) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.vpn_key_outlined, size: 18),
                    title: Text(l.softwareName),
                    subtitle: Text(
                        '${l.publisher} • ${formatDisplayDate(l.expirationDate)}'),
                  )),
            const Divider(height: 24),
            Text(
              '${s.t('linked_hardware')} (${clientHw.length})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            if (clientHw.isEmpty)
              Text(s.t('no_data'))
            else
              ...clientHw.map((h) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.devices_outlined, size: 18),
                    title: Text(h.deviceName),
                    subtitle: Text(
                        '${h.manufacturer} ${h.model} • ${h.serialNumber}'),
                  )),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.t('close')),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteClient(ClientModel client) async {
    final s = widget.controller.s;
    final ok = await showConfirmDeleteDialog(
      context,
      title: s.t('confirm_delete'),
      message: '${client.name} — ${s.t('confirm_delete_msg')}',
      cancelLabel: s.t('cancel'),
      confirmLabel: s.t('delete'),
    );
    if (!ok) return;
    try {
      await widget.controller.repo.deleteClient(client.id);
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

    final filtered = c.clients.where((cl) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      return cl.name.toLowerCase().contains(q) ||
          cl.contactName.toLowerCase().contains(q) ||
          cl.email.toLowerCase().contains(q) ||
          cl.companyCode.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: responsivePagePadding(context),
      children: [
        SectionHeader(
          title: s.t('clients'),
          subtitle: '${filtered.length} / ${c.clients.length}',
          actions: [
            if (c.canEdit)
              FilledButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add_rounded),
                label: Text(s.t('new_client')),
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
            icon: Icons.business_outlined,
            message: s.t('no_data'),
            action: c.canEdit
                ? FilledButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add),
                    label: Text(s.t('new_client')),
                  )
                : null,
          )
        else
          ...filtered.map((cl) {
            final licCount =
                c.licenses.where((l) => l.clientId == cl.id).length;
            final hwCount =
                c.hardware.where((h) => h.clientId == cl.id).length;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _showClientDetails(cl),
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 14 : 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.indigo600.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  cl.name.isNotEmpty
                                      ? cl.name.substring(0, 1).toUpperCase()
                                      : 'C',
                                  style: const TextStyle(
                                    color: AppColors.indigo600,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cl.name,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (cl.companyCode.isNotEmpty ||
                                      cl.contactName.isNotEmpty ||
                                      cl.email.isNotEmpty ||
                                      cl.phone.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      [
                                        if (cl.companyCode.isNotEmpty)
                                          cl.companyCode,
                                        if (cl.contactName.isNotEmpty)
                                          cl.contactName,
                                        if (cl.email.isNotEmpty) cl.email,
                                        if (cl.phone.isNotEmpty) cl.phone,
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
                                        if (v == 'edit') _openEditor(cl);
                                        if (v == 'delete') _deleteClient(cl);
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
                                          onPressed: () => _openEditor(cl),
                                        ),
                                        IconButton(
                                          tooltip: s.t('delete'),
                                          icon: const Icon(Icons.delete_outline,
                                              color: AppColors.rose600),
                                          onPressed: () => _deleteClient(cl),
                                        ),
                                      ],
                                    ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Chip(
                              avatar: const Icon(Icons.vpn_key_outlined, size: 15),
                              label: Text('$licCount ${s.t('licenses')}'),
                              visualDensity: VisualDensity.compact,
                            ),
                            Chip(
                              avatar: const Icon(Icons.devices_outlined, size: 15),
                              label: Text('$hwCount ${s.t('hardware')}'),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
