import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class OrgOnboardingScreen extends StatefulWidget {
  final AppController controller;
  const OrgOnboardingScreen({super.key, required this.controller});

  @override
  State<OrgOnboardingScreen> createState() => _OrgOnboardingScreenState();
}

class _OrgOnboardingScreenState extends State<OrgOnboardingScreen> {
  final _nameCtrl = TextEditingController();
  final _daysCtrl = TextEditingController(text: '30');
  String _currency = 'EUR';
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _daysCtrl.dispose();
    super.dispose();
  }

  Future<void> _createOrg() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      showAppSnackBar(context, widget.controller.s.t('org_name'),
          isError: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await widget.controller.createOrganization(
        name: name,
        currency: _currency,
        alertDaysBefore: int.tryParse(_daysCtrl.text.trim()) ?? 30,
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _checkInvites() async {
    setState(() => _loading = true);
    final s = widget.controller.s;
    try {
      final count = await widget.controller.checkInvitations();
      if (mounted) {
        showAppSnackBar(
          context,
          count > 0 ? s.t('invites_accepted') : s.t('no_invites_found'),
        );
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final theme = Theme.of(context);
    final compact = isCompactScreen(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('YLicence'),
        actions: [
          IconButton(
            tooltip: s.t('sign_out'),
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => c.repo.signOut(),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(compact ? 20 : 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset('assets/icon/ylicence_icon.png',
                              width: 40, height: 40),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            s.t('create_org_title'),
                            style: theme.textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.t('create_org_subtitle'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: s.t('org_name'),
                        prefixIcon: const Icon(Icons.apartment_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ResponsiveFieldPair(
                      first: DropdownButtonFormField<String>(
                        initialValue: _currency,
                        decoration: InputDecoration(
                          labelText: s.t('default_currency'),
                        ),
                        items: const ['EUR', 'USD', 'MAD', 'CHF', 'GBP', 'CAD']
                            .map((cur) => DropdownMenuItem(
                                value: cur, child: Text(cur)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _currency = v);
                        },
                      ),
                      second: TextField(
                        controller: _daysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.t('alert_days'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: _loading ? null : _createOrg,
                      icon: const Icon(Icons.add_business_rounded),
                      label: Text(s.t('create_org_btn')),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _loading ? null : _checkInvites,
                      icon: const Icon(Icons.mark_email_read_outlined),
                      label: Text(s.t('check_invites_btn')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
