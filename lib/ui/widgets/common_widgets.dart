import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:ylicence/core/services/scanner_service.dart';
import 'package:ylicence/core/theme/app_theme.dart';

bool isCompactScreen(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 600;

EdgeInsets responsivePagePadding(BuildContext context) => isCompactScreen(context)
    ? const EdgeInsets.fromLTRB(14, 14, 14, 24)
    : const EdgeInsets.all(24);

String formatDisplayDate(DateTime? dt) {
  if (dt == null) return '—';
  return DateFormat('dd/MM/yyyy').format(dt);
}

String formatMoney(double? amount, String currency) {
  if (amount == null) return '—';
  final f = NumberFormat('#,##0.##', 'fr_FR');
  return '${f.format(amount)} $currency';
}

void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: isError ? AppColors.rose600 : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

Future<bool> showConfirmDeleteDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.rose600),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return res == true;
}

/// Stacks [first] and [second] vertically on narrow mobile screens, or side by side on wider screens.
class ResponsiveFieldPair extends StatelessWidget {
  final Widget first;
  final Widget second;
  final double spacing;

  const ResponsiveFieldPair({
    super.key,
    required this.first,
    required this.second,
    this.spacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    if (isCompactScreen(context)) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          first,
          SizedBox(height: spacing),
          second,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        SizedBox(width: spacing),
        Expanded(child: second),
      ],
    );
  }
}

/// Dialog that renders full-screen on compact mobile viewports and centered modal on desktop.
class ResponsiveFormDialog extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget> actions;
  final double desktopWidth;

  const ResponsiveFormDialog({
    super.key,
    required this.title,
    required this.body,
    required this.actions,
    this.desktopWidth = 560,
  });

  @override
  Widget build(BuildContext context) {
    if (isCompactScreen(context)) {
      return Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text(title,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            leading: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: body,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                          color: Theme.of(context).dividerTheme.color ??
                              AppColors.slate200),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (int i = 0; i < actions.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        actions[i],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: desktopWidth,
        child: SingleChildScrollView(child: body),
      ),
      actions: actions,
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const StatusBadge({super.key, required this.label, required this.color});

  factory StatusBadge.forLicenseStatus(String status, String label) {
    switch (status) {
      case 'active':
        return StatusBadge(label: label, color: AppColors.emerald600);
      case 'expiring_soon':
        return StatusBadge(label: label, color: AppColors.amber600);
      case 'expired':
      case 'revoked':
        return StatusBadge(label: label, color: AppColors.rose600);
      default:
        return StatusBadge(label: label, color: AppColors.slate500);
    }
  }

  factory StatusBadge.forHardwareStatus(String status, String label) {
    switch (status) {
      case 'active':
        return StatusBadge(label: label, color: AppColors.emerald600);
      case 'in_stock':
        return StatusBadge(label: label, color: AppColors.sky500);
      case 'maintenance':
        return StatusBadge(label: label, color: AppColors.amber600);
      default:
        return StatusBadge(label: label, color: AppColors.slate500);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback? onTap;

  const KpiCard({
    super.key,
    required this.title,
    required this.value,
    this.subtitle,
    required this.icon,
    required this.accent,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = isCompactScreen(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: EdgeInsets.all(compact ? 14 : 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(compact ? 7 : 9),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: compact ? 18 : 20, color: accent),
                  ),
                  const Spacer(),
                  if (onTap != null)
                    Icon(
                      Icons.arrow_outward_rounded,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: (compact
                              ? theme.textTheme.titleLarge
                              : theme.textTheme.headlineSmall)
                          ?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                      fontSize: compact ? 13 : 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    (subtitle != null && subtitle!.isNotEmpty)
                        ? subtitle!
                        : ' ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final compact = constraints.maxWidth < 600;
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: actions),
              ],
            ],
          );
        }
        return Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Wrap(spacing: 10, runSpacing: 8, children: actions),
          ],
        );
      },
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String message;
  final Widget? action;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 42, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 16),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class LicenseKeyChip extends StatefulWidget {
  final String licenseKey;
  final String copiedMessage;

  const LicenseKeyChip({
    super.key,
    required this.licenseKey,
    required this.copiedMessage,
  });

  @override
  State<LicenseKeyChip> createState() => _LicenseKeyChipState();
}

class _LicenseKeyChipState extends State<LicenseKeyChip> {
  bool _revealed = false;

  String get _masked {
    final k = widget.licenseKey.trim();
    if (k.isEmpty) return '—';
    if (k.length <= 6) return '••••••';
    return '${k.substring(0, 4)} •••• ${k.substring(k.length - 4)}';
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.licenseKey.trim();
    if (k.isEmpty) return const Text('—');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SelectableText(
              _revealed ? k : _masked,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(
              _revealed
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 16,
            ),
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _revealed = !_revealed),
          ),
          IconButton(
            icon: const Icon(Icons.copy_rounded, size: 15),
            visualDensity: VisualDensity.compact,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: k));
              showAppSnackBar(context, widget.copiedMessage);
            },
          ),
        ],
      ),
    );
  }
}

class DatePickerField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  const DatePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: value != null
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => onChanged(null),
                )
              : const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(formatDisplayDate(value)),
      ),
    );
  }
}

Widget? buildScanSuffixIcon({
  required BuildContext context,
  required TextEditingController controller,
  required String title,
  String initialMode = 'barcode',
  String? tooltip,
  VoidCallback? onScanned,
}) {
  if (!ScannerService.instance.isSupportedAndroid) return null;
  return IconButton(
    tooltip: tooltip ?? title,
    icon: const Icon(Icons.qr_code_scanner_rounded),
    onPressed: () async {
      final scanned = await ScannerService.instance.scan(
        title: title,
        mode: initialMode,
      );
      if (scanned == null) return;
      controller.value = TextEditingValue(
        text: scanned,
        selection: TextSelection.collapsed(offset: scanned.length),
      );
      onScanned?.call();
    },
  );
}
