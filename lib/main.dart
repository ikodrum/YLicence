import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ylicence/core/config/supabase_config.dart';
import 'package:ylicence/core/services/supabase_repository.dart';
import 'package:ylicence/core/state/app_controller.dart';
import 'package:ylicence/core/theme/app_theme.dart';
import 'package:ylicence/ui/screens/auth_screen.dart';
import 'package:ylicence/ui/screens/org_onboarding_screen.dart';
import 'package:ylicence/ui/widgets/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );
  final controller = AppController(SupabaseRepository(Supabase.instance.client));
  await controller.init();
  runApp(YLicenceApp(controller: controller));
}

class YLicenceApp extends StatelessWidget {
  final AppController controller;
  const YLicenceApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (ctx, _) {
        return MaterialApp(
          title: 'YLicence',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: controller.themeMode,
          home: _buildRoot(),
        );
      },
    );
  }

  Widget _buildRoot() {
    if (controller.initializing) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!controller.isAuthenticated) {
      return AuthScreen(controller: controller);
    }
    if (controller.needsPasswordSetup) {
      return SetPasswordScreen(controller: controller);
    }
    if (controller.organizations.isEmpty && !controller.loadingOrgData) {
      return OrgOnboardingScreen(controller: controller);
    }
    return AppShell(controller: controller);
  }
}
