import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ylicence/core/models/models.dart';
import 'package:ylicence/core/services/supabase_repository.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/screens/alerts_screen.dart';
import 'package:ylicence/ui/screens/associations_screen.dart';
import 'package:ylicence/ui/screens/auth_screen.dart';
import 'package:ylicence/ui/screens/backup_screen.dart';
import 'package:ylicence/ui/screens/clients_screen.dart';
import 'package:ylicence/ui/screens/dashboard_screen.dart';
import 'package:ylicence/ui/screens/documents_screen.dart';
import 'package:ylicence/ui/screens/hardware_screen.dart';
import 'package:ylicence/ui/screens/licenses_screen.dart';
import 'package:ylicence/ui/screens/org_onboarding_screen.dart';
import 'package:ylicence/ui/screens/organization_screen.dart';
import 'package:ylicence/ui/screens/settings_screen.dart';
import 'package:ylicence/ui/widgets/app_shell.dart';
import 'package:ylicence/ui/widgets/common_widgets.dart';

class _FakeRepo implements SupabaseRepository {
  @override
  String? get currentUserId => 'user-1';

  @override
  String? get currentUserEmail => 'youssef@fouassi.com';

  @override
  Future<UserProfile?> fetchMyProfile() async => const UserProfile(
        id: 'user-1',
        email: 'youssef@fouassi.com',
        fullName: 'Youssef Fouassi',
      );

  @override
  Future<int> acceptPendingInvitations() async => 0;

  @override
  Future<List<Organization>> fetchMyOrganizations() async => const [
        Organization(
          id: 'org-1',
          name: 'Fouassi Consulting Group',
          defaultCurrency: 'EUR',
          alertDaysBefore: 30,
          myRole: OrgRole.owner,
        ),
      ];

  @override
  Future<List<ClientModel>> fetchClients(String orgId) async => const [
        ClientModel(
          id: 'cli-1',
          organizationId: 'org-1',
          name: 'Société Exemple & Partenaires SAS',
          companyCode: 'FR-882910',
          contactName: 'Claire Martin',
          email: 'claire.martin@exemple-entreprise.fr',
          phone: '+33 6 12 34 56 78',
        ),
      ];

  @override
  Future<List<SoftwareLicense>> fetchLicenses(String orgId) async => [
        SoftwareLicense(
          id: 'lic-1',
          organizationId: 'org-1',
          clientId: 'cli-1',
          softwareName: 'Microsoft 365 Business Premium',
          publisher: 'Microsoft Corporation',
          licenseKey: 'XXXXX-YYYYY-ZZZZZ-12345-67890',
          seatsTotal: 10,
          seatsUsed: 4,
          cost: 22.5,
          billingCycle: 'monthly',
          expirationDate: DateTime.now().add(const Duration(days: 5)),
          renewalDate: DateTime.now().add(const Duration(days: 5)),
        ),
      ];

  @override
  Future<List<HardwareAsset>> fetchHardware(String orgId) async => [
        HardwareAsset(
          id: 'hw-1',
          organizationId: 'org-1',
          clientId: 'cli-1',
          deviceName: 'MacBook Pro 16" Direction Technique',
          deviceType: 'laptop',
          manufacturer: 'Apple',
          model: 'M4 Pro',
          serialNumber: 'C02YM123JGH7',
          assignedTo: 'Claire Martin',
          purchasePrice: 3199,
          warrantyExpiration: DateTime.now().add(const Duration(days: 14)),
        ),
      ];

  @override
  Future<List<LicenseHardwareLink>> fetchLinks(String orgId) async => const [
        LicenseHardwareLink(
          id: 'lnk-1',
          organizationId: 'org-1',
          licenseId: 'lic-1',
          hardwareId: 'hw-1',
          seatsAllocated: 1,
        ),
      ];

  @override
  Future<List<DocumentRecord>> fetchDocuments(String orgId) async => [
        DocumentRecord(
          id: 'doc-1',
          organizationId: 'org-1',
          title: 'Facture renouvellement annuel Microsoft 365',
          docType: 'invoice',
          clientId: 'cli-1',
          licenseId: 'lic-1',
          fileName: 'facture_m365_2026_entreprise.pdf',
          storagePath: 'org-1/facture.pdf',
          fileSize: 245760,
          amount: 1490.00,
          currency: 'EUR',
          documentDate: DateTime.now(),
        ),
      ];

  @override
  Future<List<AlertAcknowledgement>> fetchAcknowledgements(String orgId) async =>
      const [];

  bool lastSetActiveValue = true;
  String? updatedMemberName;
  OrgRole? updatedMemberRole;
  bool? updatedMemberActive;
  String? revokedInvId;
  String? deletedInvId;

  @override
  Future<List<OrganizationMember>> fetchOrgMembers(String orgId) async =>
      const [
        OrganizationMember(
          id: 'mem-1',
          organizationId: 'org-1',
          userId: 'user-1',
          role: OrgRole.owner,
          email: 'youssef@fouassi.com',
          fullName: 'Youssef Fouassi',
        ),
        OrganizationMember(
          id: 'mem-2',
          organizationId: 'org-1',
          userId: 'user-2',
          role: OrgRole.editor,
          email: 'collaborateur.technique@fouassi.com',
          fullName: 'Amine Benali',
        ),
        OrganizationMember(
          id: 'mem-3',
          organizationId: 'org-1',
          userId: 'user-3',
          role: OrgRole.viewer,
          isActive: false,
          email: 'ancien.membre@fouassi.com',
          fullName: 'Sara Mansouri',
        ),
      ];

  @override
  Future<List<OrganizationInvitation>> fetchOrgInvitations(
          String orgId) async =>
      const [
        OrganizationInvitation(
          id: 'inv-1',
          organizationId: 'org-1',
          email: 'nouveau.membre@fouassi.com',
          role: OrgRole.viewer,
          status: 'pending',
        ),
        OrganizationInvitation(
          id: 'inv-2',
          organizationId: 'org-1',
          email: 'annule@fouassi.com',
          role: OrgRole.editor,
          status: 'revoked',
        ),
      ];

  @override
  Future<List<BackupLog>> fetchBackupLogs(String orgId) async => [
        BackupLog(
          id: 'bk-1',
          organizationId: 'org-1',
          backupType: 'json_full',
          recordCounts: const {'clients': 1, 'licenses': 1, 'hardware': 1},
          createdAt: DateTime.now(),
        ),
      ];

  @override
  Future<bool> resendInvitation(String invitationId) async => true;

  String? invitedEmail;
  String? invitedPassword;
  String? invitedFullName;
  String? memberPasswordSet;

  @override
  Future<bool> inviteMember({
    required String orgId,
    required String email,
    required OrgRole role,
    String? initialPassword,
    String? fullName,
  }) async {
    invitedEmail = email;
    invitedPassword = initialPassword;
    invitedFullName = fullName;
    return true;
  }

  @override
  Future<void> setMemberPassword({
    required String memberId,
    required String newPassword,
  }) async {
    memberPasswordSet = newPassword;
  }

  @override
  Future<void> updateMember({
    required String memberId,
    required String fullName,
    required OrgRole role,
    required bool isActive,
  }) async {
    updatedMemberName = fullName;
    updatedMemberRole = role;
    updatedMemberActive = isActive;
  }

  @override
  Future<void> setMemberActive(String memberId, bool isActive) async {
    lastSetActiveValue = isActive;
  }

  @override
  Future<void> revokeInvitation(String invitationId) async {
    revokedInvId = invitationId;
  }

  String? removedMemberId;

  @override
  Future<bool> removeMember(String memberId) async {
    removedMemberId = memberId;
    return true;
  }

  @override
  Future<void> deleteInvitation(String invitationId) async {
    deletedInvId = invitationId;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  group('Domain models & permissions', () {
    test('OrgRole permission flags match hierarchy', () {
      expect(OrgRole.owner.isOwner, isTrue);
      expect(OrgRole.owner.canAdmin, isTrue);
      expect(OrgRole.owner.canEdit, isTrue);

      expect(OrgRole.admin.isOwner, isFalse);
      expect(OrgRole.admin.canAdmin, isTrue);
      expect(OrgRole.admin.canEdit, isTrue);

      expect(OrgRole.editor.canAdmin, isFalse);
      expect(OrgRole.editor.canEdit, isTrue);

      expect(OrgRole.viewer.canAdmin, isFalse);
      expect(OrgRole.viewer.canEdit, isFalse);
    });

    test('SoftwareLicense computes effectiveStatus and annualizedCost', () {
      final now = DateTime.now();
      final soon = now.add(const Duration(days: 10));
      final past = now.subtract(const Duration(days: 2));

      final licSoon = SoftwareLicense(
        id: '1',
        organizationId: 'org',
        softwareName: 'Figma Org',
        billingCycle: 'monthly',
        cost: 45,
        expirationDate: soon,
      );
      expect(licSoon.effectiveStatus(30), 'expiring_soon');
      expect(licSoon.annualizedCost, 540);

      final licPast = SoftwareLicense(
        id: '2',
        organizationId: 'org',
        softwareName: 'JetBrains',
        billingCycle: 'yearly',
        cost: 200,
        expirationDate: past,
      );
      expect(licPast.effectiveStatus(30), 'expired');
      expect(licPast.annualizedCost, 200);
    });
  });

  group('Mobile 360x780 layout smoke tests', () {
    void setPhoneViewport(WidgetTester tester) {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets('AuthScreen and OrgOnboardingScreen render cleanly on 360px',
        (tester) async {
      setPhoneViewport(tester);
      final controller = AppController(_FakeRepo());

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: AuthScreen(controller: controller),
        ),
      );
      expect(find.text('YLicence'), findsOneWidget);
      expect(find.text('Accepter une invitation (code)'), findsOneWidget);
      await tester.tap(find.text('Accepter une invitation (code)'));
      await tester.pump();
      expect(find.text('Code à 6 chiffres'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: SetPasswordScreen(controller: controller),
        ),
      );
      expect(find.text('Définir votre mot de passe'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: OrgOnboardingScreen(controller: controller),
        ),
      );
      expect(find.text('Créer l’organisation'), findsOneWidget);
    });

    testWidgets('All 9 app screens render without overflow on 360x780 mobile',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      setPhoneViewport(tester);
      final controller = AppController(_FakeRepo());
      await controller.loadUserAndOrganizations();

      Future<void> pumpScreen(Widget child) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(body: child),
          ),
        );
        await tester.pump();
      }

      await pumpScreen(DashboardScreen(
        controller: controller,
        onNavigate: (_) {},
      ));
      final kpiSizes = tester
          .widgetList(find.byType(KpiCard))
          .map((w) => tester.getSize(find.byWidget(w)))
          .toList();
      expect(kpiSizes.length, 6);
      for (final sz in kpiSizes) {
        expect(sz, kpiSizes.first);
      }

      await pumpScreen(LicensesScreen(controller: controller));
      await pumpScreen(HardwareScreen(controller: controller));
      await pumpScreen(ClientsScreen(controller: controller));
      await pumpScreen(AssociationsScreen(controller: controller));
      await pumpScreen(AlertsScreen(
        controller: controller,
        onNavigate: (_) {},
      ));
      await pumpScreen(DocumentsScreen(controller: controller));
      await pumpScreen(OrganizationScreen(controller: controller));
      expect(find.text('Actif'), findsAtLeastNWidgets(1));
      expect(find.text('Désactivé'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Annulée'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Renvoyer'), findsNWidgets(2));
      expect(find.byTooltip('Annuler l’invitation'), findsOneWidget);
      expect(find.byTooltip('Supprimer l’invitation'), findsNWidgets(2));
      await pumpScreen(BackupScreen(controller: controller));
      await pumpScreen(SettingsScreen(controller: controller));
      expect(find.text('Langue'), findsNothing);
      await tester.tap(find.text('Sauvegarde'));
      await tester.pump();
      await tester.tap(find.text('Préférences'));
      await tester.pump();
      expect(find.text('Langue'), findsNothing);
      expect(find.text('Auto'), findsOneWidget);
      expect(find.text('Clair'), findsOneWidget);
      expect(find.text('Sombre'), findsOneWidget);
      await tester.tap(find.text('Sombre'));
      await tester.pump();
      expect(controller.themeMode, ThemeMode.dark);
      await tester.tap(find.text('Auto'));
      await tester.pump();
      expect(controller.themeMode, ThemeMode.system);
      await pumpScreen(AppShell(controller: controller));

      // Verify swipe navigation moves from Dashboard to Licenses on mobile
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 800);
      await tester.pumpAndSettle();
      expect(find.byType(LicensesScreen), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Desktop sidebar shows user name under YLicence without language toggle',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = AppController(_FakeRepo());
      await controller.loadUserAndOrganizations();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: AppShell(controller: controller),
        ),
      );
      await tester.pump();

      expect(find.text('YLicence'), findsOneWidget);
      expect(find.text('Youssef Fouassi'), findsAtLeastNWidgets(1));
      expect(find.text('com.fouassi.ylicence'), findsNothing);
      expect(find.text('EN'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Admin can edit member, toggle active, cancel & delete invitation',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeRepo();
      final controller = AppController(fakeRepo);
      await controller.loadUserAndOrganizations();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: OrganizationScreen(controller: controller)),
        ),
      );
      await tester.pump();

      // Edit second member (Amine Benali) + set new password
      final editButtons = find.byTooltip('Modifier le membre');
      expect(editButtons, findsNWidgets(3));
      await tester.tap(editButtons.at(1));
      await tester.pumpAndSettle();
      expect(find.text('Modifier le membre'), findsOneWidget);
      final editDialogFields = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(editDialogFields.at(0), 'Amine Benali Pro');
      await tester.enterText(editDialogFields.at(1), 'Secret2026');
      await tester.tap(find.text('Enregistrer').last);
      await tester.pumpAndSettle();
      expect(fakeRepo.updatedMemberName, 'Amine Benali Pro');
      expect(fakeRepo.updatedMemberRole, OrgRole.editor);
      expect(fakeRepo.updatedMemberActive, isTrue);
      expect(fakeRepo.memberPasswordSet, 'Secret2026');

      // Invite new user with initial password
      await tester.tap(find.text('Inviter un membre'));
      await tester.pumpAndSettle();
      final inviteDialogFields = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(inviteDialogFields.at(0), 'invite@fouassi.com');
      await tester.enterText(inviteDialogFields.at(1), 'Karim Haddad');
      await tester.enterText(inviteDialogFields.at(2), 'Pass1234!');
      await tester.tap(find.text('Enregistrer').last);
      await tester.pumpAndSettle();
      expect(fakeRepo.invitedEmail, 'invite@fouassi.com');
      expect(fakeRepo.invitedFullName, 'Karim Haddad');
      expect(fakeRepo.invitedPassword, 'Pass1234!');

      // Disable Amine Benali
      await tester.tap(find.byTooltip('Désactiver').first);
      await tester.pumpAndSettle();
      expect(fakeRepo.lastSetActiveValue, isFalse);

      // Enable Sara Mansouri (disabled member)
      await tester.tap(find.byTooltip('Activer').first);
      await tester.pumpAndSettle();
      expect(fakeRepo.lastSetActiveValue, isTrue);

      // Remove Amine Benali with confirmation (deletes membership + DB account)
      await tester.tap(find.byTooltip('Retirer de l’organisation').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer').last);
      await tester.pumpAndSettle();
      expect(fakeRepo.removedMemberId, 'mem-2');

      // Cancel pending invitation
      await tester.scrollUntilVisible(
        find.byTooltip('Annuler l’invitation'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('Annuler l’invitation'));
      await tester.pumpAndSettle();
      expect(fakeRepo.revokedInvId, 'inv-1');

      // Delete invitation with confirmation
      await tester.tap(find.byTooltip('Supprimer l’invitation').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer').last);
      await tester.pumpAndSettle();
      expect(fakeRepo.deletedInvId, 'inv-1');

      expect(tester.takeException(), isNull);
    });

    testWidgets('Android Preferences shows alert push notification controls on 360x780',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = AppController(_FakeRepo());
      await controller.loadUserAndOrganizations();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: SettingsScreen(controller: controller)),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Préférences'));
      await tester.pump();

      expect(find.text('Auto'), findsOneWidget);
      expect(find.text('Notifications push des alertes'), findsOneWidget);
      expect(find.text('Tester la notification'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Android scan buttons fill license key, serial number and asset tag',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      const scannerChannel = MethodChannel('com.fouassi.ylicence/scanner');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(scannerChannel, (call) async {
        final args = call.arguments as Map?;
        final title = args?['title']?.toString() ?? '';
        if (title.contains('clé')) return 'AAAA-BBBB-CCCC-DDDD';
        if (title.contains('série')) return 'SN-998877';
        if (title.contains('inventaire')) return 'INV-0042';
        return null;
      });
      addTearDown(() => TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger
          .setMockMethodCallHandler(scannerChannel, null));

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = AppController(_FakeRepo());
      await controller.loadUserAndOrganizations();

      // Test LicensesScreen scan button
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: LicensesScreen(controller: controller)),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Nouvelle licence'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Scanner la clé de licence'));
      await tester.pumpAndSettle();
      expect(find.text('AAAA-BBBB-CCCC-DDDD'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      // Test HardwareScreen scan buttons (serial + asset tag)
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: HardwareScreen(controller: controller)),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Nouvel appareil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Scanner le numéro de série'));
      await tester.pumpAndSettle();
      expect(find.text('SN-998877'), findsOneWidget);
      await tester.tap(find.byTooltip('Scanner le code inventaire'));
      await tester.pumpAndSettle();
      expect(find.text('INV-0042'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });
  });
}
