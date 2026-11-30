import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

enum _AuthMode { signIn, signUp, inviteCode }

class AuthScreen extends StatefulWidget {
  final AppController controller;
  const AuthScreen({super.key, required this.controller});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final s = widget.controller.s;
    try {
      switch (_mode) {
        case _AuthMode.signIn:
          await widget.controller.repo.signIn(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
          );
          break;
        case _AuthMode.signUp:
          final res = await widget.controller.repo.signUp(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
            fullName: _nameCtrl.text.trim(),
          );
          if (mounted && res.session == null) {
            showAppSnackBar(context, s.t('signup_check_email'));
          }
          break;
        case _AuthMode.inviteCode:
          await widget.controller.repo.acceptInviteWithOtp(
            email: _emailCtrl.text.trim(),
            token: _codeCtrl.text.trim(),
            newPassword: _passwordCtrl.text,
          );
          break;
      }
    } on AuthException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      showAppSnackBar(context, widget.controller.s.t('email'), isError: true);
      return;
    }
    try {
      await widget.controller.repo.sendPasswordReset(email);
      if (mounted) {
        showAppSnackBar(context, widget.controller.s.t('reset_sent'));
      }
    } on AuthException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final theme = Theme.of(context);
    final compact = isCompactScreen(context);

    final title = switch (_mode) {
      _AuthMode.signIn => s.t('welcome_back'),
      _AuthMode.signUp => s.t('sign_up'),
      _AuthMode.inviteCode => s.t('accept_invite_code'),
    };
    final desc = switch (_mode) {
      _AuthMode.signIn => s.t('login_desc'),
      _AuthMode.signUp => s.t('create_account_desc'),
      _AuthMode.inviteCode => s.t('invite_code_desc'),
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 16 : 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(compact ? 20 : 28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                'assets/icon/ylicence_icon.png',
                                width: 42,
                                height: 42,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'YLicence',
                                    style: TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  Text(
                                    'Gestion centralisée Supabase',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Text(
                          title,
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          desc,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (_mode == _AuthMode.signUp) ...[
                          TextFormField(
                            controller: _nameCtrl,
                            decoration: InputDecoration(
                              labelText: s.t('full_name'),
                              prefixIcon: const Icon(Icons.person_outline),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? s.t('full_name')
                                : null,
                          ),
                          const SizedBox(height: 14),
                        ],
                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: s.t('email'),
                            prefixIcon: const Icon(Icons.mail_outline),
                          ),
                          validator: (v) =>
                              (v == null || !v.contains('@')) ? s.t('email') : null,
                        ),
                        if (_mode == _AuthMode.inviteCode) ...[
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _codeCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: s.t('otp_code'),
                              prefixIcon: const Icon(Icons.pin_outlined),
                            ),
                            validator: (v) => (v == null || v.trim().length < 6)
                                ? s.t('otp_code')
                                : null,
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _passwordCtrl,
                          obscureText: _obscure,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: _mode == _AuthMode.inviteCode
                                ? s.t('new_password')
                                : s.t('password'),
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(_obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: (v) => (v == null || v.length < 6)
                              ? '${s.t('password')} (min 6)'
                              : null,
                        ),
                        if (_mode == _AuthMode.signIn)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _loading ? null : _forgotPassword,
                              child: Text(s.t('forgot_password')),
                            ),
                          )
                        else
                          const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _loading ? null : _submit,
                          child: _loading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Text(
                                  switch (_mode) {
                                    _AuthMode.signIn => s.t('sign_in'),
                                    _AuthMode.signUp => s.t('sign_up'),
                                    _AuthMode.inviteCode =>
                                      s.t('validate_invite'),
                                  },
                                ),
                        ),
                        const SizedBox(height: 10),
                        if (_mode != _AuthMode.inviteCode)
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => setState(() =>
                                    _mode = _AuthMode.inviteCode),
                            child: Text(s.t('accept_invite_code')),
                          ),
                        TextButton(
                          onPressed: _loading
                              ? null
                              : () => setState(() {
                                    _mode = _mode == _AuthMode.signIn
                                        ? _AuthMode.signUp
                                        : _AuthMode.signIn;
                                  }),
                          child: Text(
                            _mode == _AuthMode.signIn
                                ? s.t('sign_up')
                                : s.t('sign_in'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SetPasswordScreen extends StatefulWidget {
  final AppController controller;
  const SetPasswordScreen({super.key, required this.controller});

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _saving = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _nameCtrl.text = widget.controller.profile?.fullName ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final s = widget.controller.s;
    try {
      await widget.controller.completePasswordSetup(
        fullName: _nameCtrl.text,
        newPassword: _passwordCtrl.text,
      );
      if (mounted) {
        showAppSnackBar(context, s.t('password_updated'));
      }
    } on AuthException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final theme = Theme.of(context);
    final compact = isCompactScreen(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 16 : 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(compact ? 20 : 28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.t('define_password_title'),
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          s.t('define_password_desc'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: _nameCtrl,
                          decoration: InputDecoration(
                            labelText: s.t('full_name_optional'),
                            prefixIcon: const Icon(Icons.person_outline),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _passwordCtrl,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            labelText: s.t('new_password'),
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(_obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: (v) => (v == null || v.length < 6)
                              ? '${s.t('password')} (min 6)'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _confirmCtrl,
                          obscureText: _obscure,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: s.t('confirm_password'),
                            prefixIcon: const Icon(Icons.lock_outline),
                          ),
                          validator: (v) => v != _passwordCtrl.text
                              ? s.t('passwords_mismatch')
                              : null,
                        ),
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: _saving ? null : _submit,
                          child: _saving
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Text(s.t('save')),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _saving ? null : () => c.repo.signOut(),
                          child: Text(s.t('sign_out')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
