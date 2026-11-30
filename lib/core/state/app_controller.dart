import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ylicence/core/l10n/app_strings.dart';
import 'package:ylicence/core/models/models.dart';
import 'package:ylicence/core/services/alert_notification_service.dart';
import 'package:ylicence/core/services/supabase_repository.dart';

class AppController extends ChangeNotifier {
  final SupabaseRepository repo;
  StreamSubscription<AuthState>? _authSub;

  AppController(this.repo);

  bool _initializing = true;
  bool _loadingOrgData = false;
  bool _passwordRecoveryPending = false;
  String? _error;

  String _locale = 'fr';
  ThemeMode _themeMode = ThemeMode.system;
  bool _notificationsEnabled = true;

  Session? _session;
  UserProfile? _profile;
  List<Organization> _organizations = [];
  Organization? _activeOrg;

  List<ClientModel> _clients = [];
  List<SoftwareLicense> _licenses = [];
  List<HardwareAsset> _hardware = [];
  List<LicenseHardwareLink> _links = [];
  List<DocumentRecord> _documents = [];
  List<AlertAcknowledgement> _acknowledgements = [];
  List<OrganizationMember> _members = [];
  List<OrganizationInvitation> _invitations = [];
  List<BackupLog> _backupLogs = [];

  bool get initializing => _initializing;
  bool get loadingOrgData => _loadingOrgData;
  String? get error => _error;
  String get locale => _locale;
  AppStrings get s => AppStrings(_locale);
  ThemeMode get themeMode => _themeMode;
  bool get notificationsEnabled => _notificationsEnabled;

  Session? get session => _session;
  bool get isAuthenticated => _session != null;
  bool get needsPasswordSetup =>
      _passwordRecoveryPending ||
      (_session?.user.userMetadata?['needs_password_setup'] == true);
  UserProfile? get profile => _profile;
  List<Organization> get organizations => _organizations;
  Organization? get activeOrg => _activeOrg;
  OrgRole get myRole => _activeOrg?.myRole ?? OrgRole.viewer;
  bool get canEdit => myRole.canEdit;
  bool get canAdmin => myRole.canAdmin;
  bool get isOwner => myRole.isOwner;

  List<ClientModel> get clients => _clients;
  List<SoftwareLicense> get licenses => _licenses;
  List<HardwareAsset> get hardware => _hardware;
  List<LicenseHardwareLink> get links => _links;
  List<DocumentRecord> get documents => _documents;
  List<OrganizationMember> get members => _members;
  List<OrganizationInvitation> get invitations => _invitations;
  List<BackupLog> get backupLogs => _backupLogs;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _locale = 'fr';
    final savedTheme = prefs.getString('ylicence_theme_mode');
    if (savedTheme != null) {
      _themeMode = switch (savedTheme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } else if (prefs.containsKey('ylicence_dark_mode')) {
      final dark = prefs.getBool('ylicence_dark_mode') ?? false;
      _themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    } else {
      _themeMode = ThemeMode.system;
    }
    _notificationsEnabled =
        prefs.getBool('ylicence_android_alerts_enabled') ?? true;

    _session = repo.client.auth.currentSession;
    _authSub = repo.client.auth.onAuthStateChange.listen((data) async {
      final previousUid = _session?.user.id;
      _session = data.session;
      if (data.event == AuthChangeEvent.passwordRecovery) {
        _passwordRecoveryPending = true;
      }
      if (_session == null) {
        _passwordRecoveryPending = false;
        _clearUserState();
        notifyListeners();
      } else if (previousUid != _session?.user.id) {
        await loadUserAndOrganizations();
      } else if (data.event == AuthChangeEvent.userUpdated ||
          data.event == AuthChangeEvent.passwordRecovery) {
        notifyListeners();
      }
    });

    if (_session != null) {
      await loadUserAndOrganizations();
    }
    _initializing = false;
    notifyListeners();
  }

  Future<void> completePasswordSetup({
    required String fullName,
    required String newPassword,
  }) async {
    await repo.completeInvitedAccountSetup(
      fullName: fullName,
      newPassword: newPassword,
    );
    _passwordRecoveryPending = false;
    _session = repo.client.auth.currentSession;
    await loadUserAndOrganizations();
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> setLocale(String newLocale) async {
    if (_locale == newLocale) return;
    _locale = newLocale;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ylicence_locale', newLocale);
    try {
      await repo.updateLocalePreference(newLocale);
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final serialized = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'auto',
    };
    await prefs.setString('ylicence_theme_mode', serialized);
    await prefs.setBool('ylicence_dark_mode', mode == ThemeMode.dark);
  }

  Future<void> toggleTheme() async {
    final next = switch (_themeMode) {
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
      ThemeMode.system => ThemeMode.light,
    };
    await setThemeMode(next);
  }

  Future<bool> setNotificationsEnabled(bool enabled) async {
    var granted = true;
    if (enabled && AlertNotificationService.instance.isSupportedAndroid) {
      granted = await AlertNotificationService.instance.requestPermission();
    }
    _notificationsEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('ylicence_android_alerts_enabled', enabled);
    await _syncAlertNotifications();
    return granted;
  }

  Future<bool> sendTestNotification() =>
      AlertNotificationService.instance.showTestNotification(s);

  Future<void> _syncAlertNotifications() async {
    final org = _activeOrg;
    if (org == null) return;
    await AlertNotificationService.instance.syncAlerts(
      alerts: alerts,
      strings: s,
      orgName: org.name,
      enabled: _notificationsEnabled,
    );
  }

  void _clearUserState() {
    _profile = null;
    _organizations = [];
    _activeOrg = null;
    _clients = [];
    _licenses = [];
    _hardware = [];
    _links = [];
    _documents = [];
    _acknowledgements = [];
    _members = [];
    _invitations = [];
    _backupLogs = [];
  }

  Future<void> loadUserAndOrganizations() async {
    _loadingOrgData = true;
    _error = null;
    notifyListeners();
    try {
      try {
        await repo.acceptPendingInvitations();
      } catch (_) {}
      _profile = await repo.fetchMyProfile();
      _organizations = await repo.fetchMyOrganizations();

      if (_organizations.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final savedOrgId = prefs.getString('ylicence_active_org');
        _activeOrg = _organizations.firstWhere(
          (o) => o.id == savedOrgId,
          orElse: () => _organizations.first,
        );
        await refreshOrgData();
      } else {
        _activeOrg = null;
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _loadingOrgData = false;
      notifyListeners();
    }
  }

  Future<void> selectOrganization(Organization org) async {
    _activeOrg = org;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ylicence_active_org', org.id);
    notifyListeners();
    await refreshOrgData();
  }

  Future<void> refreshOrgData() async {
    final org = _activeOrg;
    if (org == null) return;
    _loadingOrgData = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        repo.fetchClients(org.id),
        repo.fetchLicenses(org.id),
        repo.fetchHardware(org.id),
        repo.fetchLinks(org.id),
        repo.fetchDocuments(org.id),
        repo.fetchAcknowledgements(org.id),
        repo.fetchOrgMembers(org.id),
        repo.fetchBackupLogs(org.id),
        if (org.myRole.canAdmin)
          repo.fetchOrgInvitations(org.id)
        else
          Future.value(<OrganizationInvitation>[]),
      ]);

      _clients = results[0] as List<ClientModel>;
      _licenses = results[1] as List<SoftwareLicense>;
      _hardware = results[2] as List<HardwareAsset>;
      _links = results[3] as List<LicenseHardwareLink>;
      _documents = results[4] as List<DocumentRecord>;
      _acknowledgements = results[5] as List<AlertAcknowledgement>;
      _members = results[6] as List<OrganizationMember>;
      _backupLogs = results[7] as List<BackupLog>;
      _invitations = results[8] as List<OrganizationInvitation>;
      unawaited(_syncAlertNotifications());
    } catch (e) {
      _error = e.toString();
    } finally {
      _loadingOrgData = false;
      notifyListeners();
    }
  }

  Future<void> createOrganization({
    required String name,
    String currency = 'EUR',
    int alertDaysBefore = 30,
  }) async {
    final orgId = await repo.createOrganization(
      name: name,
      currency: currency,
      alertDaysBefore: alertDaysBefore,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ylicence_active_org', orgId);
    await loadUserAndOrganizations();
  }

  Future<int> checkInvitations() async {
    final count = await repo.acceptPendingInvitations();
    if (count > 0) {
      await loadUserAndOrganizations();
    }
    return count;
  }

  // Lookup helpers
  ClientModel? clientById(String? id) {
    if (id == null) return null;
    for (final c in _clients) {
      if (c.id == id) return c;
    }
    return null;
  }

  SoftwareLicense? licenseById(String? id) {
    if (id == null) return null;
    for (final l in _licenses) {
      if (l.id == id) return l;
    }
    return null;
  }

  HardwareAsset? hardwareById(String? id) {
    if (id == null) return null;
    for (final h in _hardware) {
      if (h.id == id) return h;
    }
    return null;
  }

  List<AlertItem> get alerts {
    final org = _activeOrg;
    if (org == null) return [];
    final threshold = org.alertDaysBefore;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    bool isAcked(String entityType, String entityId, String kind) {
      for (final ack in _acknowledgements) {
        if (ack.entityType == entityType &&
            ack.entityId == entityId &&
            ack.alertKind == kind) {
          if (ack.acknowledgedUntil == null) return true;
          return !ack.acknowledgedUntil!.isBefore(today);
        }
      }
      return false;
    }

    final items = <AlertItem>[];
    for (final lic in _licenses) {
      if (lic.status == 'suspended' || lic.status == 'revoked') continue;
      if (lic.expirationDate != null) {
        final exp = DateTime(lic.expirationDate!.year,
            lic.expirationDate!.month, lic.expirationDate!.day);
        final diff = exp.difference(today).inDays;
        if (diff <= threshold) {
          items.add(AlertItem(
            entityType: 'license',
            entityId: lic.id,
            alertKind: 'expiration',
            title: lic.softwareName,
            subtitle: lic.publisher.isNotEmpty ? lic.publisher : lic.licenseType,
            targetDate: exp,
            daysRemaining: diff,
            severity: diff <= 7 ? AlertSeverity.critical : AlertSeverity.warning,
            isAcknowledged: isAcked('license', lic.id, 'expiration'),
            clientId: lic.clientId,
          ));
        }
      }
      if (lic.renewalDate != null &&
          lic.renewalDate != lic.expirationDate) {
        final ren = DateTime(
            lic.renewalDate!.year, lic.renewalDate!.month, lic.renewalDate!.day);
        final diff = ren.difference(today).inDays;
        if (diff <= threshold) {
          items.add(AlertItem(
            entityType: 'license',
            entityId: lic.id,
            alertKind: 'renewal',
            title: lic.softwareName,
            subtitle: lic.autoRenew ? 'Auto-renew' : lic.billingCycle,
            targetDate: ren,
            daysRemaining: diff,
            severity: diff <= 7 ? AlertSeverity.critical : AlertSeverity.warning,
            isAcknowledged: isAcked('license', lic.id, 'renewal'),
            clientId: lic.clientId,
          ));
        }
      }
    }

    for (final hw in _hardware) {
      if (hw.status == 'retired') continue;
      if (hw.warrantyExpiration != null) {
        final w = DateTime(hw.warrantyExpiration!.year,
            hw.warrantyExpiration!.month, hw.warrantyExpiration!.day);
        final diff = w.difference(today).inDays;
        if (diff <= threshold) {
          items.add(AlertItem(
            entityType: 'hardware',
            entityId: hw.id,
            alertKind: 'warranty',
            title: hw.deviceName,
            subtitle: [hw.manufacturer, hw.model]
                .where((e) => e.isNotEmpty)
                .join(' '),
            targetDate: w,
            daysRemaining: diff,
            severity: diff <= 7 ? AlertSeverity.critical : AlertSeverity.warning,
            isAcknowledged: isAcked('hardware', hw.id, 'warranty'),
            clientId: hw.clientId,
          ));
        }
      }
    }

    items.sort((a, b) {
      if (a.isAcknowledged != b.isAcknowledged) {
        return a.isAcknowledged ? 1 : -1;
      }
      return a.daysRemaining.compareTo(b.daysRemaining);
    });
    return items;
  }

  int get activeAlertsCount =>
      alerts.where((a) => !a.isAcknowledged).length;

  // Backup builders
  String buildFullJsonBackup() {
    final org = _activeOrg!;
    final data = {
      'schema_version': 1,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'organization': {
        'id': org.id,
        'name': org.name,
        'default_currency': org.defaultCurrency,
        'alert_days_before': org.alertDaysBefore,
      },
      'clients': _clients.map((e) => e.toExportJson()).toList(),
      'software_licenses': _licenses.map((e) => e.toExportJson()).toList(),
      'hardware_assets': _hardware.map((e) => e.toExportJson()).toList(),
      'license_hardware_links': _links.map((e) => e.toExportJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  String _csvEscape(String? v) {
    final s = (v ?? '').replaceAll('"', '""');
    return '"$s"';
  }

  String buildLicensesCsv() {
    final buf = StringBuffer();
    buf.writeln(
      'Software,Publisher,Type,Status,Key,SeatsUsed,SeatsTotal,Client,ActivationDate,RenewalDate,ExpirationDate,BillingCycle,Cost,Currency,Vendor',
    );
    for (final l in _licenses) {
      final clientName = clientById(l.clientId)?.name ?? '';
      buf.writeln([
        _csvEscape(l.softwareName),
        _csvEscape(l.publisher),
        _csvEscape(l.licenseType),
        _csvEscape(l.status),
        _csvEscape(l.licenseKey),
        l.seatsUsed,
        l.seatsTotal,
        _csvEscape(clientName),
        _csvEscape(formatSqlDate(l.activationDate)),
        _csvEscape(formatSqlDate(l.renewalDate)),
        _csvEscape(formatSqlDate(l.expirationDate)),
        _csvEscape(l.billingCycle),
        l.cost?.toStringAsFixed(2) ?? '',
        _csvEscape(l.currency),
        _csvEscape(l.vendor),
      ].join(','));
    }
    return buf.toString();
  }

  String buildHardwareCsv() {
    final buf = StringBuffer();
    buf.writeln(
      'DeviceName,Type,Manufacturer,Model,SerialNumber,AssetTag,AssignedTo,Status,Client,PurchaseDate,PurchasePrice,Currency,Supplier,WarrantyExpiration',
    );
    for (final h in _hardware) {
      final clientName = clientById(h.clientId)?.name ?? '';
      buf.writeln([
        _csvEscape(h.deviceName),
        _csvEscape(h.deviceType),
        _csvEscape(h.manufacturer),
        _csvEscape(h.model),
        _csvEscape(h.serialNumber),
        _csvEscape(h.assetTag),
        _csvEscape(h.assignedTo),
        _csvEscape(h.status),
        _csvEscape(clientName),
        _csvEscape(formatSqlDate(h.purchaseDate)),
        h.purchasePrice?.toStringAsFixed(2) ?? '',
        _csvEscape(h.currency),
        _csvEscape(h.supplier),
        _csvEscape(formatSqlDate(h.warrantyExpiration)),
      ].join(','));
    }
    return buf.toString();
  }

  String buildClientsCsv() {
    final buf = StringBuffer();
    buf.writeln('Name,CompanyCode,ContactName,Email,Phone,Address,Notes');
    for (final c in _clients) {
      buf.writeln([
        _csvEscape(c.name),
        _csvEscape(c.companyCode),
        _csvEscape(c.contactName),
        _csvEscape(c.email),
        _csvEscape(c.phone),
        _csvEscape(c.address),
        _csvEscape(c.notes),
      ].join(','));
    }
    return buf.toString();
  }
}
