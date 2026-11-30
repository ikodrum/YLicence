import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class BackupScreen extends StatefulWidget {
  final AppController controller;
  final bool embedded;
  const BackupScreen({
    super.key,
    required this.controller,
    this.embedded = false,
  });

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;

  Future<void> _exportFile({
    required String fileName,
    required String content,
    required String mimeType,
    required String backupType,
  }) async {
    final c = widget.controller;
    final org = c.activeOrg;
    if (org == null) return;
    setState(() => _busy = true);
    try {
      final bytes = Uint8List.fromList(utf8.encode(content));
      final uri = await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );
      if (uri == null) return;
      await c.repo.logBackup(
        orgId: org.id,
        backupType: backupType,
        recordCounts: {
          'clients': c.clients.length,
          'licenses': c.licenses.length,
          'hardware': c.hardware.length,
          'links': c.links.length,
        },
      );
      await c.refreshOrgData();
      if (mounted) showAppSnackBar(context, c.s.t('export_success'));
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreFromJson() async {
    final c = widget.controller;
    final org = c.activeOrg;
    if (org == null) return;
    setState(() => _busy = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null) return;
      final raw = utf8.decode(await file.readAsBytes());
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      await c.repo.restoreFromJson(orgId: org.id, payload: decoded);
      await c.refreshOrgData();
      if (mounted) showAppSnackBar(context, c.s.t('restore_success'));
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final compact = isCompactScreen(context);
    final slug = (c.activeOrg?.name ?? 'ylicence')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    final stamp = DateTime.now().toIso8601String().substring(0, 10);

    final cards = [
      _ExportCard(
        width: compact ? double.infinity : 270,
        icon: Icons.data_object_rounded,
        color: AppColors.indigo600,
        title: s.t('export_json'),
        subtitle:
            '${c.clients.length} clients • ${c.licenses.length} licences • ${c.hardware.length} matériel',
        onTap: _busy
            ? null
            : () => _exportFile(
                  fileName: '${slug}_backup_$stamp.json',
                  content: c.buildFullJsonBackup(),
                  mimeType: 'application/json',
                  backupType: 'json_full',
                ),
      ),
      _ExportCard(
        width: compact ? double.infinity : 270,
        icon: Icons.table_chart_outlined,
        color: AppColors.sky500,
        title: s.t('export_csv_licenses'),
        subtitle: '${c.licenses.length} ${s.t('licenses').toLowerCase()}',
        onTap: _busy
            ? null
            : () => _exportFile(
                  fileName: '${slug}_licenses_$stamp.csv',
                  content: c.buildLicensesCsv(),
                  mimeType: 'text/csv',
                  backupType: 'csv_licenses',
                ),
      ),
      _ExportCard(
        width: compact ? double.infinity : 270,
        icon: Icons.devices_outlined,
        color: AppColors.emerald600,
        title: s.t('export_csv_hardware'),
        subtitle: '${c.hardware.length} ${s.t('hardware').toLowerCase()}',
        onTap: _busy
            ? null
            : () => _exportFile(
                  fileName: '${slug}_hardware_$stamp.csv',
                  content: c.buildHardwareCsv(),
                  mimeType: 'text/csv',
                  backupType: 'csv_hardware',
                ),
      ),
      _ExportCard(
        width: compact ? double.infinity : 270,
        icon: Icons.business_outlined,
        color: AppColors.slate700,
        title: s.t('export_csv_clients'),
        subtitle: '${c.clients.length} ${s.t('clients').toLowerCase()}',
        onTap: _busy
            ? null
            : () => _exportFile(
                  fileName: '${slug}_clients_$stamp.csv',
                  content: c.buildClientsCsv(),
                  mimeType: 'text/csv',
                  backupType: 'csv_clients',
                ),
      ),
      if (c.canAdmin)
        _ExportCard(
          width: compact ? double.infinity : 270,
          icon: Icons.restore_page_outlined,
          color: AppColors.amber600,
          title: s.t('restore_json'),
          subtitle: 'JSON → ${c.activeOrg?.name ?? ''}',
          onTap: _busy ? null : _restoreFromJson,
        ),
    ];

    final children = <Widget>[
      if (!widget.embedded) ...[
        SectionHeader(
          title: s.t('backup'),
          subtitle: s.t('backup_subtitle'),
        ),
        const SizedBox(height: 16),
      ] else ...[
        Text(
          s.t('backup_subtitle'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
      ],
      if (_busy) const LinearProgressIndicator(),
      const SizedBox(height: 8),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: cards,
      ),
      const SizedBox(height: 20),
      Card(
        child: Padding(
          padding: EdgeInsets.all(compact ? 16 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('backup_history'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const Divider(),
              if (c.backupLogs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(s.t('no_data')),
                )
              else
                ...c.backupLogs.map((log) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history_rounded),
                      title: Text(log.backupType),
                      subtitle: Text(log.recordCounts.entries
                          .map((e) => '${e.key}: ${e.value}')
                          .join(' • ')),
                      trailing: Text(formatDisplayDate(log.createdAt)),
                    )),
            ],
          ),
        ),
      ),
    ];

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    return ListView(
      padding: responsivePagePadding(context),
      children: children,
    );
  }
}

class _ExportCard extends StatelessWidget {
  final double width;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _ExportCard({
    required this.width,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 15.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
