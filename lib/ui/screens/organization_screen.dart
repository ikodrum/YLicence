import 'package:material_ui/material_ui.dart';
import 'package:ylicence/core/models/models.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class OrganizationScreen extends StatefulWidget {
  final AppController controller;
  final bool embedded;
  const OrganizationScreen({
    super.key,
    required this.controller,
    this.embedded = false,
  });

  @override
  State<OrganizationScreen> createState() => _OrganizationScreenState();
}

class _OrganizationScreenState extends State<OrganizationScreen> {
  final _orgNameCtrl = TextEditingController();
  final _alertDaysCtrl = TextEditingController();
  String _currency = 'EUR';
  String? _loadedOrgId;
  bool _savingSettings = false;
  String? _resendingInvId;

  @override
  void dispose() {
    _orgNameCtrl.dispose();
    _alertDaysCtrl.dispose();
    super.dispose();
  }

  void _syncOrgFields() {
    final org = widget.controller.activeOrg;
    if (org != null && _loadedOrgId != org.id) {
      _loadedOrgId = org.id;
      _orgNameCtrl.text = org.name;
      _alertDaysCtrl.text = '${org.alertDaysBefore}';
      _currency = org.defaultCurrency;
    }
  }

  Future<void> _saveSettings() async {
    final c = widget.controller;
    final org = c.activeOrg;
    if (org == null) return;
    setState(() => _savingSettings = true);
    try {
      await c.repo.updateOrganization(
        organizationId: org.id,
        name: _orgNameCtrl.text.trim(),
        defaultCurrency: _currency,
        alertDaysBefore:
            (int.tryParse(_alertDaysCtrl.text.trim()) ?? 30).clamp(1, 365),
      );
      await c.loadUserAndOrganizations();
      if (mounted) showAppSnackBar(context, c.s.t('save'));
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _savingSettings = false);
    }
  }

  Future<void> _inviteMember() async {
    final c = widget.controller;
    final s = c.s;
    final org = c.activeOrg;
    if (org == null) return;

    final emailCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    OrgRole role = OrgRole.editor;
    bool obscurePassword = true;
    bool sending = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => ResponsiveFormDialog(
          title: s.t('invite_member'),
          desktopWidth: 440,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: s.t('email')),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(labelText: s.t('full_name_optional')),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<OrgRole>(
                initialValue: role,
                isExpanded: true,
                decoration: InputDecoration(labelText: s.t('role')),
                items: [OrgRole.admin, OrgRole.editor, OrgRole.viewer]
                    .map((r) => DropdownMenuItem(
                          value: r,
                          child: Text(s.t('role_${r.value}')),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => role = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passwordCtrl,
                obscureText: obscurePassword,
                decoration: InputDecoration(
                  labelText: s.t('initial_password_optional'),
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () =>
                        setModalState(() => obscurePassword = !obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.t('invite_password_hint'),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.of(ctx).pop(),
              child: Text(s.t('cancel')),
            ),
            FilledButton(
              onPressed: sending
                  ? null
                  : () async {
                      final email = emailCtrl.text.trim();
                      if (!email.contains('@')) return;
                      final pwd = passwordCtrl.text;
                      if (pwd.isNotEmpty && pwd.length < 6) {
                        showAppSnackBar(
                          ctx,
                          '${s.t('password')} (min 6)',
                          isError: true,
                        );
                        return;
                      }
                      setModalState(() => sending = true);
                      try {
                        final emailSent = await c.repo.inviteMember(
                          orgId: org.id,
                          email: email,
                          role: role,
                          initialPassword: pwd.isEmpty ? null : pwd,
                          fullName: nameCtrl.text.trim(),
                        );
                        await c.refreshOrgData();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          showAppSnackBar(
                            context,
                            pwd.isNotEmpty
                                ? '${s.t('member_created_with_password')} ($email)'
                                : emailSent
                                    ? '${s.t('invitation_sent')} ($email)'
                                    : '${s.t('save')} ($email)',
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          showAppSnackBar(ctx, e.toString(), isError: true);
                        }
                      } finally {
                        if (ctx.mounted) setModalState(() => sending = false);
                      }
                    },
              child: Text(s.t('save')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditMemberDialog(OrganizationMember m) async {
    final c = widget.controller;
    final s = c.s;
    final isMe = m.userId == c.repo.currentUserId;
    final nameCtrl = TextEditingController(text: m.fullName);
    final passwordCtrl = TextEditingController();
    OrgRole role = m.role;
    bool isActive = m.isActive;
    bool obscurePassword = true;
    bool saving = false;

    final roleItems = <OrgRole>[
      if (c.isOwner || m.role == OrgRole.owner) OrgRole.owner,
      OrgRole.admin,
      OrgRole.editor,
      OrgRole.viewer,
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => ResponsiveFormDialog(
          title: s.t('edit_member'),
          desktopWidth: 440,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                m.email,
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(labelText: s.t('full_name')),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<OrgRole>(
                initialValue: role,
                isExpanded: true,
                decoration: InputDecoration(labelText: s.t('role')),
                items: roleItems
                    .map((r) => DropdownMenuItem(
                          value: r,
                          child: Text(s.t('role_${r.value}')),
                        ))
                    .toList(),
                onChanged: isMe
                    ? null
                    : (v) {
                        if (v != null) setModalState(() => role = v);
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passwordCtrl,
                obscureText: obscurePassword,
                decoration: InputDecoration(
                  labelText: s.t('optional_new_password'),
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () =>
                        setModalState(() => obscurePassword = !obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isActive ? s.t('member_active') : s.t('member_disabled'),
                ),
                value: isActive,
                onChanged:
                    isMe ? null : (v) => setModalState(() => isActive = v),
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
                      final newPwd = passwordCtrl.text;
                      if (newPwd.isNotEmpty && newPwd.length < 6) {
                        showAppSnackBar(
                          ctx,
                          '${s.t('password')} (min 6)',
                          isError: true,
                        );
                        return;
                      }
                      setModalState(() => saving = true);
                      try {
                        await c.repo.updateMember(
                          memberId: m.id,
                          fullName: nameCtrl.text.trim(),
                          role: role,
                          isActive: isActive,
                        );
                        if (newPwd.isNotEmpty) {
                          if (isMe) {
                            await c.repo.updatePassword(newPwd);
                          } else {
                            await c.repo.setMemberPassword(
                              memberId: m.id,
                              newPassword: newPwd,
                            );
                          }
                        }
                        await c.refreshOrgData();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) showAppSnackBar(context, s.t('save'));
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

  Future<void> _toggleMemberActive(OrganizationMember m) async {
    final c = widget.controller;
    final s = c.s;
    final nextActive = !m.isActive;
    try {
      await c.repo.setMemberActive(m.id, nextActive);
      await c.refreshOrgData();
      if (mounted) {
        showAppSnackBar(
          context,
          nextActive ? s.t('member_active') : s.t('member_disabled'),
        );
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _confirmRemoveMember(OrganizationMember m) async {
    final c = widget.controller;
    final s = c.s;
    final display = m.fullName.isNotEmpty ? m.fullName : m.email;
    final ok = await showConfirmDeleteDialog(
      context,
      title: s.t('remove_member'),
      message: '$display (${m.email})\n\n${s.t('remove_member_confirm')}',
      cancelLabel: s.t('cancel'),
      confirmLabel: s.t('delete'),
    );
    if (!ok) return;
    try {
      final accountDeleted = await c.repo.removeMember(m.id);
      await c.refreshOrgData();
      if (mounted) {
        showAppSnackBar(
          context,
          accountDeleted
              ? '${s.t('member_deleted_from_db')} (${m.email})'
              : '${s.t('member_removed_multi_org')} (${m.email})',
        );
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _cancelInvitation(OrganizationInvitation inv) async {
    final c = widget.controller;
    final s = c.s;
    try {
      await c.repo.revokeInvitation(inv.id);
      await c.refreshOrgData();
      if (mounted) {
        showAppSnackBar(
          context,
          '${s.t('invitation_cancelled')} (${inv.email})',
        );
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _deleteInvitation(OrganizationInvitation inv) async {
    final c = widget.controller;
    final s = c.s;
    final ok = await showConfirmDeleteDialog(
      context,
      title: s.t('delete_invitation'),
      message: inv.email,
      cancelLabel: s.t('cancel'),
      confirmLabel: s.t('delete'),
    );
    if (!ok) return;
    try {
      await c.repo.deleteInvitation(inv.id);
      await c.refreshOrgData();
      if (mounted) {
        showAppSnackBar(
          context,
          '${s.t('invitation_deleted')} (${inv.email})',
        );
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _createNewOrgDialog() async {
    final c = widget.controller;
    final s = c.s;
    final nameCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => ResponsiveFormDialog(
          title: s.t('new_org'),
          desktopWidth: 420,
          body: TextField(
            controller: nameCtrl,
            decoration: InputDecoration(labelText: s.t('org_name')),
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
                      if (nameCtrl.text.trim().length < 2) return;
                      setModalState(() => saving = true);
                      try {
                        await c.createOrganization(name: nameCtrl.text.trim());
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        if (ctx.mounted) {
                          showAppSnackBar(ctx, e.toString(), isError: true);
                        }
                      } finally {
                        if (ctx.mounted) setModalState(() => saving = false);
                      }
                    },
              child: Text(s.t('create_org_btn')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;
    final compact = isCompactScreen(context);
    _syncOrgFields();

    final children = <Widget>[
        if (!widget.embedded) ...[
          SectionHeader(
            title: s.t('organization'),
            subtitle: c.activeOrg?.name,
            actions: [
              OutlinedButton.icon(
                onPressed: _createNewOrgDialog,
                icon: const Icon(Icons.add_business_outlined),
                label: Text(s.t('new_org')),
              ),
              if (c.canAdmin)
                FilledButton.icon(
                  onPressed: _inviteMember,
                  icon: const Icon(Icons.person_add_outlined),
                  label: Text(s.t('invite_member')),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ] else ...[
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _createNewOrgDialog,
                icon: const Icon(Icons.add_business_outlined),
                label: Text(s.t('new_org')),
              ),
              if (c.canAdmin)
                FilledButton.icon(
                  onPressed: _inviteMember,
                  icon: const Icon(Icons.person_add_outlined),
                  label: Text(s.t('invite_member')),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        // Settings Card
        Card(
          child: Padding(
            padding: EdgeInsets.all(compact ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.t('org_settings'),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                if (compact) ...[
                  TextField(
                    controller: _orgNameCtrl,
                    enabled: c.canAdmin,
                    decoration: InputDecoration(labelText: s.t('org_name')),
                  ),
                  const SizedBox(height: 12),
                  ResponsiveFieldPair(
                    first: DropdownButtonFormField<String>(
                      initialValue: _currency,
                      isExpanded: true,
                      decoration:
                          InputDecoration(labelText: s.t('default_currency')),
                      items: const ['EUR', 'USD', 'MAD', 'CHF', 'GBP', 'CAD']
                          .map((cur) =>
                              DropdownMenuItem(value: cur, child: Text(cur)))
                          .toList(),
                      onChanged: c.canAdmin
                          ? (v) {
                              if (v != null) setState(() => _currency = v);
                            }
                          : null,
                    ),
                    second: TextField(
                      controller: _alertDaysCtrl,
                      enabled: c.canAdmin,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: s.t('alert_days')),
                    ),
                  ),
                  if (c.canAdmin) ...[
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _savingSettings ? null : _saveSettings,
                      child: Text(s.t('save')),
                    ),
                  ],
                ] else
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: 280,
                        child: TextField(
                          controller: _orgNameCtrl,
                          enabled: c.canAdmin,
                          decoration:
                              InputDecoration(labelText: s.t('org_name')),
                        ),
                      ),
                      SizedBox(
                        width: 150,
                        child: DropdownButtonFormField<String>(
                          initialValue: _currency,
                          decoration: InputDecoration(
                              labelText: s.t('default_currency')),
                          items: const [
                            'EUR',
                            'USD',
                            'MAD',
                            'CHF',
                            'GBP',
                            'CAD'
                          ]
                              .map((cur) => DropdownMenuItem(
                                  value: cur, child: Text(cur)))
                              .toList(),
                          onChanged: c.canAdmin
                              ? (v) {
                                  if (v != null) setState(() => _currency = v);
                                }
                              : null,
                        ),
                      ),
                      SizedBox(
                        width: 210,
                        child: TextField(
                          controller: _alertDaysCtrl,
                          enabled: c.canAdmin,
                          keyboardType: TextInputType.number,
                          decoration:
                              InputDecoration(labelText: s.t('alert_days')),
                        ),
                      ),
                      if (c.canAdmin)
                        FilledButton(
                          onPressed: _savingSettings ? null : _saveSettings,
                          child: Text(s.t('save')),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Members Card
        Card(
          child: Padding(
            padding: EdgeInsets.all(compact ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${s.t('members')} (${c.members.length})',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Divider(),
                ...c.members.map((m) {
                  final isMe = m.userId == c.repo.currentUserId;
                  final canModify = c.canAdmin &&
                      !isMe &&
                      (c.isOwner || m.role != OrgRole.owner);
                  final canEdit =
                      canModify || (c.canAdmin && isMe);

                  final roleControl = canModify
                      ? DropdownButton<OrgRole>(
                          value: m.role,
                          underline: const SizedBox.shrink(),
                          items: [
                            if (c.isOwner) OrgRole.owner,
                            OrgRole.admin,
                            OrgRole.editor,
                            OrgRole.viewer,
                          ]
                              .map((r) => DropdownMenuItem(
                                    value: r,
                                    child: Text(s.t('role_${r.value}')),
                                  ))
                              .toList(),
                          onChanged: (newRole) async {
                            if (newRole == null) return;
                            try {
                              await c.repo.updateMemberRole(m.id, newRole);
                              await c.refreshOrgData();
                            } catch (e) {
                              if (context.mounted) {
                                showAppSnackBar(context, e.toString(),
                                    isError: true);
                              }
                            }
                          },
                        )
                      : Chip(
                          label: Text(s.t('role_${m.role.value}')),
                          visualDensity: VisualDensity.compact,
                        );

                  final statusBadge = StatusBadge(
                    label: m.isActive
                        ? s.t('member_active')
                        : s.t('member_disabled'),
                    color: m.isActive
                        ? AppColors.emerald600
                        : AppColors.rose600,
                  );

                  final memberActions = <Widget>[
                    roleControl,
                    if (canEdit)
                      IconButton(
                        tooltip: s.t('edit_member'),
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: () => _openEditMemberDialog(m),
                      ),
                    if (canModify)
                      IconButton(
                        tooltip: m.isActive
                            ? s.t('disable_member')
                            : s.t('enable_member'),
                        icon: Icon(
                          m.isActive
                              ? Icons.person_off_outlined
                              : Icons.person_outline,
                          size: 20,
                          color: m.isActive
                              ? AppColors.amber600
                              : AppColors.emerald600,
                        ),
                        onPressed: () => _toggleMemberActive(m),
                      ),
                    if (canModify)
                      IconButton(
                        tooltip: s.t('remove_member'),
                        icon: const Icon(Icons.person_remove_outlined,
                            size: 20, color: AppColors.rose600),
                        onPressed: () => _confirmRemoveMember(m),
                      ),
                  ];

                  final avatarAndInfo = Row(
                    children: [
                      Opacity(
                        opacity: m.isActive ? 1.0 : 0.55,
                        child: CircleAvatar(
                          radius: compact ? 18 : 20,
                          child: Text(
                            (m.fullName.isNotEmpty ? m.fullName : m.email)
                                .substring(0, 1)
                                .toUpperCase(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  m.fullName.isNotEmpty ? m.fullName : m.email,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: m.isActive
                                        ? null
                                        : Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.color,
                                  ),
                                ),
                                statusBadge,
                              ],
                            ),
                            Text(
                              m.email,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );

                  if (compact) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          avatarAndInfo,
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: memberActions,
                            ),
                          ),
                          const Divider(height: 12),
                        ],
                      ),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: avatarAndInfo),
                            const SizedBox(width: 12),
                            Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: memberActions,
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),

        if (c.canAdmin && c.invitations.isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: EdgeInsets.all(compact ? 16 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.t('invitations')} (${c.invitations.length})',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const Divider(),
                  ...c.invitations.map((inv) {
                    final canResend = inv.status != 'accepted';
                    final isResending = _resendingInvId == inv.id;
                    final statusColor = inv.status == 'accepted'
                        ? AppColors.emerald600
                        : inv.status == 'revoked'
                            ? AppColors.slate500
                            : AppColors.amber600;
                    final statusLabel = s.t('invitation_${inv.status}');

                    Future<void> onResend() async {
                      setState(() => _resendingInvId = inv.id);
                      try {
                        await c.repo.resendInvitation(inv.id);
                        await c.refreshOrgData();
                        if (context.mounted) {
                          showAppSnackBar(
                            context,
                            '${s.t('invitation_resent')} (${inv.email})',
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          showAppSnackBar(context, e.toString(), isError: true);
                        }
                      } finally {
                        if (mounted) setState(() => _resendingInvId = null);
                      }
                    }

                    final actions = <Widget>[
                      if (canResend)
                        OutlinedButton.icon(
                          onPressed: isResending ? null : onResend,
                          icon: isResending
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.send_rounded, size: 15),
                          label: Text(s.t('resend_invitation')),
                        ),
                      if (inv.status == 'pending')
                        IconButton(
                          tooltip: s.t('cancel_invitation'),
                          icon: const Icon(Icons.block_outlined,
                              color: AppColors.amber600),
                          onPressed: () => _cancelInvitation(inv),
                        ),
                      IconButton(
                        tooltip: s.t('delete_invitation'),
                        icon: const Icon(Icons.delete_outline,
                            color: AppColors.rose600),
                        onPressed: () => _deleteInvitation(inv),
                      ),
                    ];

                    if (compact) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.mail_outline, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        inv.email,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          StatusBadge(
                                              label: statusLabel,
                                              color: statusColor),
                                          Text(
                                            '${s.t('role_${inv.role.value}')}'
                                            '${inv.expiresAt != null ? ' • ${s.t('expires_on')} ${formatDisplayDate(inv.expiresAt)}' : ''}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (actions.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: actions,
                                ),
                              ),
                            ],
                            const Divider(height: 12),
                          ],
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.mail_outline),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      inv.email,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 2),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        StatusBadge(
                                            label: statusLabel,
                                            color: statusColor),
                                        Text(
                                          '${s.t('role_${inv.role.value}')}'
                                          '${inv.expiresAt != null ? ' • ${s.t('expires_on')} ${formatDisplayDate(inv.expiresAt)}' : ''}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: actions,
                              ),
                            ],
                          ),
                          const Divider(height: 16),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],

        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: EdgeInsets.all(compact ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('role_permissions'),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Text(
                    '• ${s.t('role_owner')}: Tous droits + suppression organisation + gestion propriétaires'),
                const SizedBox(height: 4),
                Text(
                    '• ${s.t('role_admin')}: Paramètres, membres, invitations, export/restauration, CRUD complet'),
                const SizedBox(height: 4),
                Text(
                    '• ${s.t('role_editor')}: Ajout / modification / suppression licences, matériel, clients, documents'),
                const SizedBox(height: 4),
                Text(
                    '• ${s.t('role_viewer')}: Consultation et export uniquement (lecture seule)'),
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
