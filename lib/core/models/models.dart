enum OrgRole {
  owner('owner'),
  admin('admin'),
  editor('editor'),
  viewer('viewer');

  final String value;
  const OrgRole(this.value);

  static OrgRole fromString(String? raw) {
    return OrgRole.values.firstWhere(
      (r) => r.value == raw,
      orElse: () => OrgRole.viewer,
    );
  }

  bool get canEdit =>
      this == OrgRole.owner || this == OrgRole.admin || this == OrgRole.editor;
  bool get canAdmin => this == OrgRole.owner || this == OrgRole.admin;
  bool get isOwner => this == OrgRole.owner;
}

DateTime? parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  final s = value.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

String? formatSqlDate(DateTime? dt) {
  if (dt == null) return null;
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

double? parseDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().replaceAll(',', '.'));
}

class UserProfile {
  final String id;
  final String email;
  final String fullName;
  final String preferredLocale;

  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    this.preferredLocale = 'fr',
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
        id: map['id']?.toString() ?? '',
        email: map['email']?.toString() ?? '',
        fullName: map['full_name']?.toString() ?? '',
        preferredLocale: map['preferred_locale']?.toString() ?? 'fr',
      );
}

class Organization {
  final String id;
  final String name;
  final String defaultCurrency;
  final int alertDaysBefore;
  final OrgRole myRole;

  const Organization({
    required this.id,
    required this.name,
    required this.defaultCurrency,
    required this.alertDaysBefore,
    required this.myRole,
  });

  factory Organization.fromMembershipMap(Map<String, dynamic> map) {
    final org = (map['organizations'] as Map<String, dynamic>?) ?? {};
    return Organization(
      id: org['id']?.toString() ?? map['organization_id']?.toString() ?? '',
      name: org['name']?.toString() ?? 'Organisation',
      defaultCurrency: org['default_currency']?.toString() ?? 'EUR',
      alertDaysBefore: (org['alert_days_before'] as num?)?.toInt() ?? 30,
      myRole: OrgRole.fromString(map['role']?.toString()),
    );
  }
}

class OrganizationMember {
  final String id;
  final String organizationId;
  final String userId;
  final OrgRole role;
  final bool isActive;
  final String email;
  final String fullName;
  final DateTime? createdAt;

  const OrganizationMember({
    required this.id,
    required this.organizationId,
    required this.userId,
    required this.role,
    this.isActive = true,
    required this.email,
    required this.fullName,
    this.createdAt,
  });

  factory OrganizationMember.fromMap(Map<String, dynamic> map) {
    final profile = (map['profiles'] as Map<String, dynamic>?) ?? {};
    return OrganizationMember(
      id: map['id']?.toString() ?? '',
      organizationId: map['organization_id']?.toString() ?? '',
      userId: map['user_id']?.toString() ?? '',
      role: OrgRole.fromString(map['role']?.toString()),
      isActive: (map['is_active'] as bool?) ?? true,
      email: profile['email']?.toString() ?? '',
      fullName: profile['full_name']?.toString() ?? '',
      createdAt: parseDate(map['created_at']),
    );
  }
}

class OrganizationInvitation {
  final String id;
  final String organizationId;
  final String email;
  final OrgRole role;
  final String status;
  final DateTime? expiresAt;

  const OrganizationInvitation({
    required this.id,
    required this.organizationId,
    required this.email,
    required this.role,
    required this.status,
    this.expiresAt,
  });

  factory OrganizationInvitation.fromMap(Map<String, dynamic> map) =>
      OrganizationInvitation(
        id: map['id']?.toString() ?? '',
        organizationId: map['organization_id']?.toString() ?? '',
        email: map['email']?.toString() ?? '',
        role: OrgRole.fromString(map['role']?.toString()),
        status: map['status']?.toString() ?? 'pending',
        expiresAt: parseDate(map['expires_at']),
      );
}

class ClientModel {
  final String id;
  final String organizationId;
  final String name;
  final String companyCode;
  final String contactName;
  final String email;
  final String phone;
  final String address;
  final String notes;
  final DateTime? createdAt;

  const ClientModel({
    required this.id,
    required this.organizationId,
    required this.name,
    this.companyCode = '',
    this.contactName = '',
    this.email = '',
    this.phone = '',
    this.address = '',
    this.notes = '',
    this.createdAt,
  });

  factory ClientModel.fromMap(Map<String, dynamic> map) => ClientModel(
        id: map['id']?.toString() ?? '',
        organizationId: map['organization_id']?.toString() ?? '',
        name: map['name']?.toString() ?? '',
        companyCode: map['company_code']?.toString() ?? '',
        contactName: map['contact_name']?.toString() ?? '',
        email: map['email']?.toString() ?? '',
        phone: map['phone']?.toString() ?? '',
        address: map['address']?.toString() ?? '',
        notes: map['notes']?.toString() ?? '',
        createdAt: parseDate(map['created_at']),
      );

  Map<String, dynamic> toMap() => {
        'organization_id': organizationId,
        'name': name,
        'company_code': companyCode,
        'contact_name': contactName,
        'email': email,
        'phone': phone,
        'address': address,
        'notes': notes,
      };

  Map<String, dynamic> toExportJson() => {'id': id, ...toMap()};
}

class SoftwareLicense {
  final String id;
  final String organizationId;
  final String? clientId;
  final String softwareName;
  final String publisher;
  final String licenseKey;
  final String licenseType;
  final String status;
  final int seatsTotal;
  final int seatsUsed;
  final DateTime? activationDate;
  final DateTime? purchaseDate;
  final DateTime? renewalDate;
  final DateTime? expirationDate;
  final bool autoRenew;
  final String billingCycle;
  final double? cost;
  final String currency;
  final String vendor;
  final String notes;

  const SoftwareLicense({
    required this.id,
    required this.organizationId,
    this.clientId,
    required this.softwareName,
    this.publisher = '',
    this.licenseKey = '',
    this.licenseType = 'subscription',
    this.status = 'active',
    this.seatsTotal = 1,
    this.seatsUsed = 0,
    this.activationDate,
    this.purchaseDate,
    this.renewalDate,
    this.expirationDate,
    this.autoRenew = false,
    this.billingCycle = 'yearly',
    this.cost,
    this.currency = 'EUR',
    this.vendor = '',
    this.notes = '',
  });

  factory SoftwareLicense.fromMap(Map<String, dynamic> map) => SoftwareLicense(
        id: map['id']?.toString() ?? '',
        organizationId: map['organization_id']?.toString() ?? '',
        clientId: map['client_id']?.toString(),
        softwareName: map['software_name']?.toString() ?? '',
        publisher: map['publisher']?.toString() ?? '',
        licenseKey: map['license_key']?.toString() ?? '',
        licenseType: map['license_type']?.toString() ?? 'subscription',
        status: map['status']?.toString() ?? 'active',
        seatsTotal: (map['seats_total'] as num?)?.toInt() ?? 1,
        seatsUsed: (map['seats_used'] as num?)?.toInt() ?? 0,
        activationDate: parseDate(map['activation_date']),
        purchaseDate: parseDate(map['purchase_date']),
        renewalDate: parseDate(map['renewal_date']),
        expirationDate: parseDate(map['expiration_date']),
        autoRenew: (map['auto_renew'] as bool?) ?? false,
        billingCycle: map['billing_cycle']?.toString() ?? 'yearly',
        cost: parseDouble(map['cost']),
        currency: map['currency']?.toString() ?? 'EUR',
        vendor: map['vendor']?.toString() ?? '',
        notes: map['notes']?.toString() ?? '',
      );

  Map<String, dynamic> toMap() => {
        'organization_id': organizationId,
        'client_id': clientId,
        'software_name': softwareName,
        'publisher': publisher,
        'license_key': licenseKey,
        'license_type': licenseType,
        'status': status,
        'seats_total': seatsTotal,
        'activation_date': formatSqlDate(activationDate),
        'purchase_date': formatSqlDate(purchaseDate),
        'renewal_date': formatSqlDate(renewalDate),
        'expiration_date': formatSqlDate(expirationDate),
        'auto_renew': autoRenew,
        'billing_cycle': billingCycle,
        'cost': cost,
        'currency': currency,
        'vendor': vendor,
        'notes': notes,
      };

  Map<String, dynamic> toExportJson() =>
      {'id': id, 'seats_used': seatsUsed, ...toMap()};

  int get seatsAvailable => (seatsTotal - seatsUsed).clamp(0, seatsTotal);

  String effectiveStatus(int alertDays) {
    if (status == 'suspended' || status == 'revoked') return status;
    if (expirationDate == null) return status;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final exp =
        DateTime(expirationDate!.year, expirationDate!.month, expirationDate!.day);
    final diff = exp.difference(today).inDays;
    if (diff < 0) return 'expired';
    if (diff <= alertDays) return 'expiring_soon';
    return 'active';
  }

  double get annualizedCost {
    final c = cost ?? 0;
    if (c <= 0) return 0;
    switch (billingCycle) {
      case 'monthly':
        return c * 12;
      case 'yearly':
        return c;
      case 'one_time':
        return 0;
      default:
        return c;
    }
  }
}

class HardwareAsset {
  final String id;
  final String organizationId;
  final String? clientId;
  final String deviceName;
  final String deviceType;
  final String manufacturer;
  final String model;
  final String serialNumber;
  final String assetTag;
  final String assignedTo;
  final String status;
  final DateTime? purchaseDate;
  final double? purchasePrice;
  final String currency;
  final String supplier;
  final DateTime? warrantyExpiration;
  final String notes;

  const HardwareAsset({
    required this.id,
    required this.organizationId,
    this.clientId,
    required this.deviceName,
    this.deviceType = 'workstation',
    this.manufacturer = '',
    this.model = '',
    this.serialNumber = '',
    this.assetTag = '',
    this.assignedTo = '',
    this.status = 'active',
    this.purchaseDate,
    this.purchasePrice,
    this.currency = 'EUR',
    this.supplier = '',
    this.warrantyExpiration,
    this.notes = '',
  });

  factory HardwareAsset.fromMap(Map<String, dynamic> map) => HardwareAsset(
        id: map['id']?.toString() ?? '',
        organizationId: map['organization_id']?.toString() ?? '',
        clientId: map['client_id']?.toString(),
        deviceName: map['device_name']?.toString() ?? '',
        deviceType: map['device_type']?.toString() ?? 'workstation',
        manufacturer: map['manufacturer']?.toString() ?? '',
        model: map['model']?.toString() ?? '',
        serialNumber: map['serial_number']?.toString() ?? '',
        assetTag: map['asset_tag']?.toString() ?? '',
        assignedTo: map['assigned_to']?.toString() ?? '',
        status: map['status']?.toString() ?? 'active',
        purchaseDate: parseDate(map['purchase_date']),
        purchasePrice: parseDouble(map['purchase_price']),
        currency: map['currency']?.toString() ?? 'EUR',
        supplier: map['supplier']?.toString() ?? '',
        warrantyExpiration: parseDate(map['warranty_expiration']),
        notes: map['notes']?.toString() ?? '',
      );

  Map<String, dynamic> toMap() => {
        'organization_id': organizationId,
        'client_id': clientId,
        'device_name': deviceName,
        'device_type': deviceType,
        'manufacturer': manufacturer,
        'model': model,
        'serial_number': serialNumber,
        'asset_tag': assetTag,
        'assigned_to': assignedTo,
        'status': status,
        'purchase_date': formatSqlDate(purchaseDate),
        'purchase_price': purchasePrice,
        'currency': currency,
        'supplier': supplier,
        'warranty_expiration': formatSqlDate(warrantyExpiration),
        'notes': notes,
      };

  Map<String, dynamic> toExportJson() => {'id': id, ...toMap()};
}

class LicenseHardwareLink {
  final String id;
  final String organizationId;
  final String licenseId;
  final String hardwareId;
  final int seatsAllocated;
  final DateTime? assignedAt;
  final String notes;

  const LicenseHardwareLink({
    required this.id,
    required this.organizationId,
    required this.licenseId,
    required this.hardwareId,
    this.seatsAllocated = 1,
    this.assignedAt,
    this.notes = '',
  });

  factory LicenseHardwareLink.fromMap(Map<String, dynamic> map) =>
      LicenseHardwareLink(
        id: map['id']?.toString() ?? '',
        organizationId: map['organization_id']?.toString() ?? '',
        licenseId: map['license_id']?.toString() ?? '',
        hardwareId: map['hardware_id']?.toString() ?? '',
        seatsAllocated: (map['seats_allocated'] as num?)?.toInt() ?? 1,
        assignedAt: parseDate(map['assigned_at']),
        notes: map['notes']?.toString() ?? '',
      );

  Map<String, dynamic> toMap() => {
        'organization_id': organizationId,
        'license_id': licenseId,
        'hardware_id': hardwareId,
        'seats_allocated': seatsAllocated,
        'notes': notes,
      };

  Map<String, dynamic> toExportJson() => {'id': id, ...toMap()};
}

class DocumentRecord {
  final String id;
  final String organizationId;
  final String title;
  final String docType;
  final String? clientId;
  final String? licenseId;
  final String? hardwareId;
  final String fileName;
  final String storagePath;
  final String mimeType;
  final int fileSize;
  final DateTime? documentDate;
  final double? amount;
  final String currency;
  final String notes;
  final DateTime? createdAt;

  const DocumentRecord({
    required this.id,
    required this.organizationId,
    required this.title,
    this.docType = 'invoice',
    this.clientId,
    this.licenseId,
    this.hardwareId,
    required this.fileName,
    required this.storagePath,
    this.mimeType = 'application/octet-stream',
    this.fileSize = 0,
    this.documentDate,
    this.amount,
    this.currency = 'EUR',
    this.notes = '',
    this.createdAt,
  });

  factory DocumentRecord.fromMap(Map<String, dynamic> map) => DocumentRecord(
        id: map['id']?.toString() ?? '',
        organizationId: map['organization_id']?.toString() ?? '',
        title: map['title']?.toString() ?? '',
        docType: map['doc_type']?.toString() ?? 'invoice',
        clientId: map['client_id']?.toString(),
        licenseId: map['license_id']?.toString(),
        hardwareId: map['hardware_id']?.toString(),
        fileName: map['file_name']?.toString() ?? '',
        storagePath: map['storage_path']?.toString() ?? '',
        mimeType: map['mime_type']?.toString() ?? 'application/octet-stream',
        fileSize: (map['file_size'] as num?)?.toInt() ?? 0,
        documentDate: parseDate(map['document_date']),
        amount: parseDouble(map['amount']),
        currency: map['currency']?.toString() ?? 'EUR',
        notes: map['notes']?.toString() ?? '',
        createdAt: parseDate(map['created_at']),
      );
}

class AlertAcknowledgement {
  final String id;
  final String organizationId;
  final String entityType;
  final String entityId;
  final String alertKind;
  final DateTime? acknowledgedUntil;
  final String note;

  const AlertAcknowledgement({
    required this.id,
    required this.organizationId,
    required this.entityType,
    required this.entityId,
    required this.alertKind,
    this.acknowledgedUntil,
    this.note = '',
  });

  factory AlertAcknowledgement.fromMap(Map<String, dynamic> map) =>
      AlertAcknowledgement(
        id: map['id']?.toString() ?? '',
        organizationId: map['organization_id']?.toString() ?? '',
        entityType: map['entity_type']?.toString() ?? '',
        entityId: map['entity_id']?.toString() ?? '',
        alertKind: map['alert_kind']?.toString() ?? '',
        acknowledgedUntil: parseDate(map['acknowledged_until']),
        note: map['note']?.toString() ?? '',
      );
}

enum AlertSeverity { critical, warning }

class AlertItem {
  final String entityType; // 'license' | 'hardware'
  final String entityId;
  final String alertKind; // 'expiration' | 'renewal' | 'warranty'
  final String title;
  final String subtitle;
  final DateTime targetDate;
  final int daysRemaining;
  final AlertSeverity severity;
  final bool isAcknowledged;
  final String? clientId;

  const AlertItem({
    required this.entityType,
    required this.entityId,
    required this.alertKind,
    required this.title,
    required this.subtitle,
    required this.targetDate,
    required this.daysRemaining,
    required this.severity,
    required this.isAcknowledged,
    this.clientId,
  });
}

class BackupLog {
  final String id;
  final String organizationId;
  final String backupType;
  final Map<String, dynamic> recordCounts;
  final DateTime? createdAt;

  const BackupLog({
    required this.id,
    required this.organizationId,
    required this.backupType,
    required this.recordCounts,
    this.createdAt,
  });

  factory BackupLog.fromMap(Map<String, dynamic> map) => BackupLog(
        id: map['id']?.toString() ?? '',
        organizationId: map['organization_id']?.toString() ?? '',
        backupType: map['backup_type']?.toString() ?? '',
        recordCounts: (map['record_counts'] as Map<String, dynamic>?) ?? {},
        createdAt: parseDate(map['created_at']),
      );
}
