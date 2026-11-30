import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ylicence/core/models/models.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class DocumentsScreen extends StatefulWidget {
  final AppController controller;
  const DocumentsScreen({super.key, required this.controller});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  String _search = '';
  String _typeFilter = 'all';

  String _guessMime(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'txt':
        return 'text/plain';
      case 'csv':
        return 'text/csv';
      case 'json':
        return 'application/json';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      default:
        return 'application/octet-stream';
    }
  }

  Future<Uint8List?> _readPickedBytes(PlatformFile file) async {
    return file.readAsBytes();
  }

  Future<void> _openUploadDialog() async {
    final c = widget.controller;
    final s = c.s;
    final org = c.activeOrg;
    if (org == null) return;

    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String docType = 'invoice';
    String? clientId;
    String? licenseId;
    String? hardwareId;
    DateTime? docDate = DateTime.now();
    PlatformFile? pickedFile;
    Uint8List? pickedBytes;
    bool uploading = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => ResponsiveFormDialog(
          title: s.t('upload_document'),
          desktopWidth: 520,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final f = await FilePicker.pickFile();
                  if (f == null) return;
                  final bytes = await _readPickedBytes(f);
                  if (bytes == null) return;
                  setModalState(() {
                    pickedFile = f;
                    pickedBytes = bytes;
                    if (titleCtrl.text.trim().isEmpty) {
                      titleCtrl.text = f.name;
                    }
                  });
                },
                icon: const Icon(Icons.attach_file_rounded),
                label: Text(
                  pickedFile?.name ?? s.t('pick_file'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(labelText: '${s.t('doc_title')} *'),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: DropdownButtonFormField<String>(
                  initialValue: docType,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('doc_type')),
                  items: const [
                    'invoice',
                    'contract',
                    'receipt',
                    'certificate',
                    'other',
                  ]
                      .map((v) =>
                          DropdownMenuItem(value: v, child: Text(s.t(v))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => docType = v);
                  },
                ),
                second: DatePickerField(
                  label: s.t('document_date'),
                  value: docDate,
                  onChanged: (d) => setModalState(() => docDate = d),
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveFieldPair(
                first: TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: '${s.t('amount')} (${org.defaultCurrency})'),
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
              ResponsiveFieldPair(
                first: DropdownButtonFormField<String?>(
                  initialValue: licenseId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('licenses')),
                  items: [
                    DropdownMenuItem<String?>(
                        value: null, child: Text(s.t('all'))),
                    ...c.licenses.map((l) => DropdownMenuItem<String?>(
                        value: l.id, child: Text(l.softwareName))),
                  ],
                  onChanged: (v) => setModalState(() => licenseId = v),
                ),
                second: DropdownButtonFormField<String?>(
                  initialValue: hardwareId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('hardware')),
                  items: [
                    DropdownMenuItem<String?>(
                        value: null, child: Text(s.t('all'))),
                    ...c.hardware.map((h) => DropdownMenuItem<String?>(
                        value: h.id, child: Text(h.deviceName))),
                  ],
                  onChanged: (v) => setModalState(() => hardwareId = v),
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
              onPressed: uploading ? null : () => Navigator.of(ctx).pop(),
              child: Text(s.t('cancel')),
            ),
            FilledButton(
              onPressed: uploading ||
                      pickedFile == null ||
                      pickedBytes == null ||
                      titleCtrl.text.trim().isEmpty
                  ? null
                  : () async {
                      setModalState(() => uploading = true);
                      try {
                        await c.repo.uploadDocument(
                          orgId: org.id,
                          title: titleCtrl.text.trim(),
                          docType: docType,
                          fileName: pickedFile!.name,
                          bytes: pickedBytes!,
                          mimeType: _guessMime(pickedFile!.name),
                          clientId: clientId,
                          licenseId: licenseId,
                          hardwareId: hardwareId,
                          documentDate: docDate,
                          amount: parseDouble(amountCtrl.text.trim()),
                          currency: org.defaultCurrency,
                          notes: notesCtrl.text.trim(),
                        );
                        await c.refreshOrgData();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        if (ctx.mounted) {
                          showAppSnackBar(ctx, e.toString(), isError: true);
                        }
                      } finally {
                        if (ctx.mounted) setModalState(() => uploading = false);
                      }
                    },
              child: Text(s.t('save')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openDocument(DocumentRecord doc) async {
    try {
      final url =
          await widget.controller.repo.getDocumentSignedUrl(doc.storagePath);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _downloadDocument(DocumentRecord doc) async {
    try {
      final bytes =
          await widget.controller.repo.downloadDocumentBytes(doc.storagePath);
      final uri = await FilePicker.saveFile(
        fileName: doc.fileName,
        bytes: bytes,
        mimeType: doc.mimeType,
      );
      if (uri != null && mounted) {
        showAppSnackBar(context, widget.controller.s.t('export_success'));
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _deleteDocument(DocumentRecord doc) async {
    final s = widget.controller.s;
    final ok = await showConfirmDeleteDialog(
      context,
      title: s.t('confirm_delete'),
      message: '${doc.title} — ${s.t('confirm_delete_msg')}',
      cancelLabel: s.t('cancel'),
      confirmLabel: s.t('delete'),
    );
    if (!ok) return;
    try {
      await widget.controller.repo.deleteDocument(doc);
      await widget.controller.refreshOrgData();
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final compact = MediaQuery.sizeOf(context).width < 650;

    final filtered = c.documents.where((d) {
      if (_typeFilter != 'all' && d.docType != _typeFilter) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        return d.title.toLowerCase().contains(q) ||
            d.fileName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return ListView(
      padding: responsivePagePadding(context),
      children: [
        SectionHeader(
          title: s.t('documents'),
          subtitle: '${filtered.length} / ${c.documents.length}',
          actions: [
            if (c.canEdit)
              FilledButton.icon(
                onPressed: _openUploadDialog,
                icon: const Icon(Icons.upload_file_rounded),
                label: Text(s.t('upload_document')),
              ),
          ],
        ),
        const SizedBox(height: 14),
        ResponsiveFieldPair(
          first: TextField(
            decoration: InputDecoration(
              hintText: s.t('search_hint'),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _search = v.trim()),
          ),
          second: DropdownButtonFormField<String>(
            initialValue: _typeFilter,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.t('doc_type')),
            items: [
              'all',
              'invoice',
              'contract',
              'receipt',
              'certificate',
              'other',
            ]
                .map((v) => DropdownMenuItem(value: v, child: Text(s.t(v))))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _typeFilter = v);
            },
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          EmptyStateCard(
            icon: Icons.folder_open_outlined,
            message: s.t('no_data'),
            action: c.canEdit
                ? FilledButton.icon(
                    onPressed: _openUploadDialog,
                    icon: const Icon(Icons.upload_file_rounded),
                    label: Text(s.t('upload_document')),
                  )
                : null,
          )
        else
          ...filtered.map((doc) {
            final client = c.clientById(doc.clientId);
            final lic = c.licenseById(doc.licenseId);
            final hw = c.hardwareById(doc.hardwareId);

            final actions = <Widget>[
              IconButton(
                tooltip: s.t('open_file'),
                icon: const Icon(Icons.open_in_new_rounded),
                onPressed: () => _openDocument(doc),
              ),
              IconButton(
                tooltip: s.t('download_file'),
                icon: const Icon(Icons.download_rounded),
                onPressed: () => _downloadDocument(doc),
              ),
              if (c.canEdit)
                IconButton(
                  tooltip: s.t('delete'),
                  icon: const Icon(Icons.delete_outline,
                      color: AppColors.rose600),
                  onPressed: () => _deleteDocument(doc),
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
                              color: AppColors.indigo600.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.description_outlined,
                                color: AppColors.indigo600),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  doc.title,
                                  style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Chip(
                                      label: Text(s.t(doc.docType),
                                          style: const TextStyle(fontSize: 11)),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  [
                                    doc.fileName,
                                    _formatSize(doc.fileSize),
                                    if (doc.documentDate != null)
                                      formatDisplayDate(doc.documentDate),
                                    if (doc.amount != null)
                                      formatMoney(doc.amount, doc.currency),
                                    if (client != null) client.name,
                                    if (lic != null) lic.softwareName,
                                    if (hw != null) hw.deviceName,
                                  ].join(' • '),
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!compact) ...actions,
                        ],
                      ),
                      if (compact) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: actions,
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
