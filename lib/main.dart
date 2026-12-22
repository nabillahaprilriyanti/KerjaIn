import 'package:flutter/material.dart';
import 'models/app_models.dart';
import 'screens/admin_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/local_storage_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();

  final storageService = LocalStorageService();
  final sessionRole = await storageService.getSessionRole();
  final savedProfile = await storageService.getProfile();

  runApp(
    LogKegiatanApp(
      storageService: storageService,
      sessionRole: sessionRole,
      initialProfile: savedProfile,
    ),
  );
}

class LogKegiatanApp extends StatelessWidget {
  final LocalStorageService storageService;
  final String? sessionRole;
  final OperatorProfile? initialProfile;

  const LogKegiatanApp({
    super.key,
    required this.storageService,
    required this.sessionRole,
    required this.initialProfile,
  });

  Widget _resolveInitialScreen() {
    if (sessionRole == 'admin') {
      return AdminScreen(storageService: storageService);
    }
    if (initialProfile != null) {
      return HomeScreen(
        profile: initialProfile!,
        storageService: storageService,
      );
    }
    return LoginScreen(storageService: storageService);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.fullAppTitle,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        final width = MediaQuery.sizeOf(context).width;
        if (width <= 480) return child;
        return Container(
          color: AppColors.softBlue,
          alignment: Alignment.center,
          child: Container(
            width: 420,
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border.all(color: AppColors.borderGray, width: 1.5),
            ),
            child: child,
          ),
        );
      },
      home: _resolveInitialScreen(),
    );
  }
}
