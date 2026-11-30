import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ylicence/core/config/supabase_config.dart';
import 'package:ylicence/core/models/models.dart';

class SupabaseRepository {
  final SupabaseClient client;
  const SupabaseRepository(this.client);

  String? get currentUserId => client.auth.currentUser?.id;
  String? get currentUserEmail => client.auth.currentUser?.email;

  // --------------------------------------------------------------------------
  // AUTH & PROFILE
  // --------------------------------------------------------------------------
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) =>
      client.auth.signInWithPassword(email: email, password: password);

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) =>
      client.auth.signUp(
        email: email,
        password: password,
        data: {'full_name': fullName},
        emailRedirectTo: SupabaseConfig.redirectScheme,
      );

  Future<void> sendPasswordReset(String email) =>
      client.auth.resetPasswordForEmail(
        email,
        redirectTo: SupabaseConfig.redirectScheme,
      );

  Future<void> acceptInviteWithOtp({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanToken = token.trim();
    AuthException? lastErr;
    for (final otpType in const [
      OtpType.invite,
      OtpType.magiclink,
      OtpType.recovery,
      OtpType.email,
    ]) {
      try {
        final res = await client.auth.verifyOTP(
          email: cleanEmail,
          token: cleanToken,
          type: otpType,
        );
        if (res.session != null) {
          await client.auth.updateUser(
            UserAttributes(
              password: newPassword,
              data: {'needs_password_setup': false},
            ),
          );
          return;
        }
      } on AuthException catch (e) {
        lastErr = e;
      }
    }
    if (lastErr != null) throw lastErr;
  }

  Future<void> updatePassword(String newPassword) async {
    await client.auth.updateUser(
      UserAttributes(
        password: newPassword,
        data: {'needs_password_setup': false},
      ),
    );
  }

  Future<void> completeInvitedAccountSetup({
    required String fullName,
    required String newPassword,
  }) async {
    final cleanName = fullName.trim();
    await client.auth.updateUser(
      UserAttributes(
        password: newPassword,
        data: {
          'needs_password_setup': false,
          if (cleanName.isNotEmpty) 'full_name': cleanName,
        },
      ),
    );
    final uid = currentUserId;
    if (cleanName.isNotEmpty && uid != null) {
      await client
          .from('profiles')
          .update({'full_name': cleanName})
          .eq('id', uid);
    }
  }

  Future<void> signOut() => client.auth.signOut();

  Future<UserProfile?> fetchMyProfile() async {
    final uid = currentUserId;
    if (uid == null) return null;
    final data = await client
        .from('profiles')
        .select()
        .eq('id', uid)
        .maybeSingle();
    if (data == null) return null;
    return UserProfile.fromMap(data);
  }

  Future<void> updateLocalePreference(String locale) async {
    final uid = currentUserId;
    if (uid == null) return;
    await client
        .from('profiles')
        .update({'preferred_locale': locale})
        .eq('id', uid);
  }

  // --------------------------------------------------------------------------
  // ORGANIZATIONS & MEMBERS
  // --------------------------------------------------------------------------
  Future<int> acceptPendingInvitations() async {
    final res = await client.rpc('accept_my_invitations');
    return (res as num?)?.toInt() ?? 0;
  }

  Future<List<Organization>> fetchMyOrganizations() async {
    final uid = currentUserId;
    if (uid == null) return [];
    final rows = await client
        .from('organization_members')
        .select('organization_id, role, organizations(id, name, default_currency, alert_days_before)')
        .eq('user_id', uid)
        .eq('is_active', true)
        .order('created_at');
    return (rows as List)
        .map((e) => Organization.fromMembershipMap(e as Map<String, dynamic>))
        .where((o) => o.id.isNotEmpty)
        .toList();
  }

  Future<String> createOrganization({
    required String name,
    String currency = 'EUR',
    int alertDaysBefore = 30,
  }) async {
    final res = await client.rpc(
      'create_organization_with_owner',
      params: {
        'p_name': name,
        'p_currency': currency,
        'p_alert_days': alertDaysBefore,
      },
    );
    return res.toString();
  }

  Future<void> updateOrganization({
    required String organizationId,
    required String name,
    required String defaultCurrency,
    required int alertDaysBefore,
  }) async {
    await client.from('organizations').update({
      'name': name,
      'default_currency': defaultCurrency,
      'alert_days_before': alertDaysBefore,
    }).eq('id', organizationId);
  }

  Future<List<OrganizationMember>> fetchOrgMembers(String orgId) async {
    final rows = await client
        .from('organization_members')
        .select('id, organization_id, user_id, role, is_active, created_at, profiles(email, full_name)')
        .eq('organization_id', orgId)
        .order('created_at');
    return (rows as List)
        .map((e) => OrganizationMember.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> updateMemberRole(String memberId, OrgRole role) async {
    await client
        .from('organization_members')
        .update({'role': role.value})
        .eq('id', memberId);
  }

  Future<void> updateMember({
    required String memberId,
    required String fullName,
    required OrgRole role,
    required bool isActive,
  }) async {
    await client.rpc(
      'admin_update_org_member',
      params: {
        'p_member_id': memberId,
        'p_full_name': fullName,
        'p_role': role.value,
        'p_is_active': isActive,
      },
    );
  }

  Future<void> setMemberActive(String memberId, bool isActive) async {
    await client
        .from('organization_members')
        .update({'is_active': isActive})
        .eq('id', memberId);
  }

  Future<Map<String, dynamic>> _invokeEdgeFunction(
    String functionName,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await client.functions.invoke(functionName, body: body);
      final data = res.data;
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        if (map['error'] != null) {
          throw Exception(map['error'].toString());
        }
        return map;
      }
      return const {};
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map && details['error'] != null) {
        throw Exception(details['error'].toString());
      }
      rethrow;
    }
  }

  Future<void> setMemberPassword({
    required String memberId,
    required String newPassword,
  }) async {
    await _invokeEdgeFunction(
      'admin-set-member-password',
      {'memberId': memberId, 'newPassword': newPassword},
    );
  }

  Future<bool> removeMember(String memberId) async {
    final data = await _invokeEdgeFunction(
      'admin-remove-member',
      {'memberId': memberId},
    );
    return data['accountDeleted'] == true;
  }

  Future<List<OrganizationInvitation>> fetchOrgInvitations(String orgId) async {
    final rows = await client
        .from('organization_invitations')
        .select()
        .eq('organization_id', orgId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((e) => OrganizationInvitation.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<bool> inviteMember({
    required String orgId,
    required String email,
    required OrgRole role,
    String? initialPassword,
    String? fullName,
  }) async {
    final inserted = await client
        .from('organization_invitations')
        .insert({
          'organization_id': orgId,
          'email': email.trim().toLowerCase(),
          'role': role.value,
          'invited_by': currentUserId,
        })
        .select('id')
        .single();
    return _triggerInvitationEmail(
      inserted['id'].toString(),
      initialPassword: initialPassword,
      fullName: fullName,
    );
  }

  Future<bool> resendInvitation(String invitationId) async {
    final newExpiry =
        DateTime.now().toUtc().add(const Duration(days: 14)).toIso8601String();
    await client.from('organization_invitations').update({
      'status': 'pending',
      'expires_at': newExpiry,
      'invited_by': currentUserId,
    }).eq('id', invitationId);
    return _triggerInvitationEmail(invitationId);
  }

  Future<bool> _triggerInvitationEmail(
    String invitationId, {
    String? initialPassword,
    String? fullName,
  }) async {
    final data = await _invokeEdgeFunction(
      'send-invitation-email',
      {
        'invitationId': invitationId,
        if (initialPassword != null && initialPassword.isNotEmpty)
          'password': initialPassword,
        if (fullName != null && fullName.trim().isNotEmpty)
          'fullName': fullName.trim(),
      },
    );
    return data['sent'] == true;
  }

  Future<void> revokeInvitation(String invitationId) async {
    await client
        .from('organization_invitations')
        .update({'status': 'revoked'})
        .eq('id', invitationId);
  }

  Future<void> deleteInvitation(String invitationId) async {
    await client
        .from('organization_invitations')
        .delete()
        .eq('id', invitationId);
  }

  // --------------------------------------------------------------------------
  // CLIENTS
  // --------------------------------------------------------------------------
  Future<List<ClientModel>> fetchClients(String orgId) async {
    final rows = await client
        .from('clients')
        .select()
        .eq('organization_id', orgId)
        .order('name');
    return (rows as List)
        .map((e) => ClientModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveClient(ClientModel item, {bool isNew = false}) async {
    final payload = item.toMap();
    if (isNew) {
      payload['created_by'] = currentUserId;
      await client.from('clients').insert(payload);
    } else {
      await client.from('clients').update(payload).eq('id', item.id);
    }
  }

  Future<void> deleteClient(String id) =>
      client.from('clients').delete().eq('id', id);

  // --------------------------------------------------------------------------
  // SOFTWARE LICENSES
  // --------------------------------------------------------------------------
  Future<List<SoftwareLicense>> fetchLicenses(String orgId) async {
    final rows = await client
        .from('software_licenses')
        .select()
        .eq('organization_id', orgId)
        .order('software_name');
    return (rows as List)
        .map((e) => SoftwareLicense.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveLicense(SoftwareLicense item, {bool isNew = false}) async {
    final payload = item.toMap();
    if (isNew) {
      payload['created_by'] = currentUserId;
      await client.from('software_licenses').insert(payload);
    } else {
      await client.from('software_licenses').update(payload).eq('id', item.id);
    }
  }

  Future<void> deleteLicense(String id) =>
      client.from('software_licenses').delete().eq('id', id);

  // --------------------------------------------------------------------------
  // HARDWARE ASSETS
  // --------------------------------------------------------------------------
  Future<List<HardwareAsset>> fetchHardware(String orgId) async {
    final rows = await client
        .from('hardware_assets')
        .select()
        .eq('organization_id', orgId)
        .order('device_name');
    return (rows as List)
        .map((e) => HardwareAsset.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveHardware(HardwareAsset item, {bool isNew = false}) async {
    final payload = item.toMap();
    if (isNew) {
      payload['created_by'] = currentUserId;
      await client.from('hardware_assets').insert(payload);
    } else {
      await client.from('hardware_assets').update(payload).eq('id', item.id);
    }
  }

  Future<void> deleteHardware(String id) =>
      client.from('hardware_assets').delete().eq('id', id);

  // --------------------------------------------------------------------------
  // LICENSE <-> HARDWARE ASSOCIATIONS
  // --------------------------------------------------------------------------
  Future<List<LicenseHardwareLink>> fetchLinks(String orgId) async {
    final rows = await client
        .from('license_hardware_links')
        .select()
        .eq('organization_id', orgId)
        .order('assigned_at', ascending: false);
    return (rows as List)
        .map((e) => LicenseHardwareLink.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> createLink(LicenseHardwareLink link) async {
    final payload = link.toMap();
    payload['created_by'] = currentUserId;
    await client.from('license_hardware_links').insert(payload);
  }

  Future<void> deleteLink(String id) =>
      client.from('license_hardware_links').delete().eq('id', id);

  // --------------------------------------------------------------------------
  // DOCUMENTS & SUPABASE STORAGE
  // --------------------------------------------------------------------------
  Future<List<DocumentRecord>> fetchDocuments(String orgId) async {
    final rows = await client
        .from('documents')
        .select()
        .eq('organization_id', orgId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((e) => DocumentRecord.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> uploadDocument({
    required String orgId,
    required String title,
    required String docType,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? clientId,
    String? licenseId,
    String? hardwareId,
    DateTime? documentDate,
    double? amount,
    required String currency,
    String notes = '',
  }) async {
    final sanitized = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath =
        '$orgId/${DateTime.now().millisecondsSinceEpoch}_$sanitized';

    await client.storage.from('documents').uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: mimeType, upsert: false),
        );

    await client.from('documents').insert({
      'organization_id': orgId,
      'title': title,
      'doc_type': docType,
      'client_id': clientId,
      'license_id': licenseId,
      'hardware_id': hardwareId,
      'file_name': fileName,
      'storage_path': storagePath,
      'mime_type': mimeType,
      'file_size': bytes.length,
      'document_date': formatSqlDate(documentDate),
      'amount': amount,
      'currency': currency,
      'notes': notes,
      'uploaded_by': currentUserId,
    });
  }

  Future<String> getDocumentSignedUrl(String storagePath) =>
      client.storage.from('documents').createSignedUrl(storagePath, 300);

  Future<Uint8List> downloadDocumentBytes(String storagePath) =>
      client.storage.from('documents').download(storagePath);

  Future<void> deleteDocument(DocumentRecord doc) async {
    await client.storage.from('documents').remove([doc.storagePath]);
    await client.from('documents').delete().eq('id', doc.id);
  }

  // --------------------------------------------------------------------------
  // ALERTS
  // --------------------------------------------------------------------------
  Future<List<AlertAcknowledgement>> fetchAcknowledgements(String orgId) async {
    final rows = await client
        .from('alert_acknowledgements')
        .select()
        .eq('organization_id', orgId);
    return (rows as List)
        .map((e) => AlertAcknowledgement.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> acknowledgeAlert({
    required String orgId,
    required String entityType,
    required String entityId,
    required String alertKind,
    int snoozeDays = 30,
  }) async {
    final until = DateTime.now().add(Duration(days: snoozeDays));
    await client.from('alert_acknowledgements').upsert(
      {
        'organization_id': orgId,
        'entity_type': entityType,
        'entity_id': entityId,
        'alert_kind': alertKind,
        'acknowledged_until': formatSqlDate(until),
        'acknowledged_by': currentUserId,
        'acknowledged_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'organization_id,entity_type,entity_id,alert_kind',
    );
  }

  Future<void> reopenAlert({
    required String orgId,
    required String entityType,
    required String entityId,
    required String alertKind,
  }) async {
    await client
        .from('alert_acknowledgements')
        .delete()
        .eq('organization_id', orgId)
        .eq('entity_type', entityType)
        .eq('entity_id', entityId)
        .eq('alert_kind', alertKind);
  }

  // --------------------------------------------------------------------------
  // BACKUP LOGS & RESTORE
  // --------------------------------------------------------------------------
  Future<List<BackupLog>> fetchBackupLogs(String orgId) async {
    final rows = await client
        .from('backup_logs')
        .select()
        .eq('organization_id', orgId)
        .order('created_at', ascending: false)
        .limit(20);
    return (rows as List)
        .map((e) => BackupLog.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> logBackup({
    required String orgId,
    required String backupType,
    required Map<String, int> recordCounts,
  }) async {
    await client.from('backup_logs').insert({
      'organization_id': orgId,
      'exported_by': currentUserId,
      'backup_type': backupType,
      'record_counts': recordCounts,
    });
  }

  Future<Map<String, int>> restoreFromJson({
    required String orgId,
    required Map<String, dynamic> payload,
  }) async {
    final clientMap = <String, String>{};
    final rawClients = (payload['clients'] as List?) ?? [];
    int cCount = 0;
    for (final raw in rawClients) {
      final m = Map<String, dynamic>.from(raw as Map);
      final oldId = m['id']?.toString();
      final name = m['name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      final inserted = await client
          .from('clients')
          .insert({
            'organization_id': orgId,
            'name': name,
            'company_code': m['company_code']?.toString() ?? '',
            'contact_name': m['contact_name']?.toString() ?? '',
            'email': m['email']?.toString() ?? '',
            'phone': m['phone']?.toString() ?? '',
            'address': m['address']?.toString() ?? '',
            'notes': m['notes']?.toString() ?? '',
            'created_by': currentUserId,
          })
          .select('id')
          .single();
      if (oldId != null) clientMap[oldId] = inserted['id'].toString();
      cCount++;
    }

    final licenseMap = <String, String>{};
    final rawLicenses = (payload['software_licenses'] as List?) ?? [];
    int lCount = 0;
    for (final raw in rawLicenses) {
      final m = Map<String, dynamic>.from(raw as Map);
      final oldId = m['id']?.toString();
      final softwareName = m['software_name']?.toString().trim() ?? '';
      if (softwareName.isEmpty) continue;
      final oldClientId = m['client_id']?.toString();
      final inserted = await client
          .from('software_licenses')
          .insert({
            'organization_id': orgId,
            'client_id': oldClientId != null ? clientMap[oldClientId] : null,
            'software_name': softwareName,
            'publisher': m['publisher']?.toString() ?? '',
            'license_key': m['license_key']?.toString() ?? '',
            'license_type': m['license_type']?.toString() ?? 'subscription',
            'status': m['status']?.toString() ?? 'active',
            'seats_total': (m['seats_total'] as num?)?.toInt() ?? 1,
            'activation_date': m['activation_date'],
            'purchase_date': m['purchase_date'],
            'renewal_date': m['renewal_date'],
            'expiration_date': m['expiration_date'],
            'auto_renew': (m['auto_renew'] as bool?) ?? false,
            'billing_cycle': m['billing_cycle']?.toString() ?? 'yearly',
            'cost': parseDouble(m['cost']),
            'currency': m['currency']?.toString() ?? 'EUR',
            'vendor': m['vendor']?.toString() ?? '',
            'notes': m['notes']?.toString() ?? '',
            'created_by': currentUserId,
          })
          .select('id')
          .single();
      if (oldId != null) licenseMap[oldId] = inserted['id'].toString();
      lCount++;
    }

    final hardwareMap = <String, String>{};
    final rawHardware = (payload['hardware_assets'] as List?) ?? [];
    int hCount = 0;
    for (final raw in rawHardware) {
      final m = Map<String, dynamic>.from(raw as Map);
      final oldId = m['id']?.toString();
      final deviceName = m['device_name']?.toString().trim() ?? '';
      if (deviceName.isEmpty) continue;
      final oldClientId = m['client_id']?.toString();
      final inserted = await client
          .from('hardware_assets')
          .insert({
            'organization_id': orgId,
            'client_id': oldClientId != null ? clientMap[oldClientId] : null,
            'device_name': deviceName,
            'device_type': m['device_type']?.toString() ?? 'workstation',
            'manufacturer': m['manufacturer']?.toString() ?? '',
            'model': m['model']?.toString() ?? '',
            'serial_number': m['serial_number']?.toString() ?? '',
            'asset_tag': m['asset_tag']?.toString() ?? '',
            'assigned_to': m['assigned_to']?.toString() ?? '',
            'status': m['status']?.toString() ?? 'active',
            'purchase_date': m['purchase_date'],
            'purchase_price': parseDouble(m['purchase_price']),
            'currency': m['currency']?.toString() ?? 'EUR',
            'supplier': m['supplier']?.toString() ?? '',
            'warranty_expiration': m['warranty_expiration'],
            'notes': m['notes']?.toString() ?? '',
            'created_by': currentUserId,
          })
          .select('id')
          .single();
      if (oldId != null) hardwareMap[oldId] = inserted['id'].toString();
      hCount++;
    }

    final rawLinks = (payload['license_hardware_links'] as List?) ?? [];
    int linkCount = 0;
    for (final raw in rawLinks) {
      final m = Map<String, dynamic>.from(raw as Map);
      final newLic = licenseMap[m['license_id']?.toString()];
      final newHw = hardwareMap[m['hardware_id']?.toString()];
      if (newLic == null || newHw == null) continue;
      await client.from('license_hardware_links').insert({
        'organization_id': orgId,
        'license_id': newLic,
        'hardware_id': newHw,
        'seats_allocated': (m['seats_allocated'] as num?)?.toInt() ?? 1,
        'notes': m['notes']?.toString() ?? '',
        'created_by': currentUserId,
      });
      linkCount++;
    }

    final counts = {
      'clients': cCount,
      'licenses': lCount,
      'hardware': hCount,
      'links': linkCount,
    };
    await logBackup(
      orgId: orgId,
      backupType: 'json_restore',
      recordCounts: counts,
    );
    return counts;
  }
}
