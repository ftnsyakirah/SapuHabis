import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth/welcome_screen.dart';
import 'screens/main_shell.dart';
import 'theme/app_colors.dart';

/// Set to true to open the dashboard directly while you are designing it.
/// Set back to false so the app starts at the welcome screen again.
const bool kPreviewFoodCharityDashboard = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://wqiouwmewqxiigklqgfx.supabase.co',
    publishableKey: 'sb_publishable_TfO0h0v2bFBbOnL7wD4roQ_cgKFUNsH',
  );

  runApp(const SapuHabisApp());
}

class SapuHabisApp extends StatelessWidget {
  const SapuHabisApp({super.key});

  static const String foodCharityDashboardRoute = '/foodcharity-dashboard';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SapuHabis!',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.cream,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.green),
      ),
      // Stops very large / very small system font sizes from breaking layouts.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.25,
            ),
          ),
          // On Chrome / tablets / desktop, keep every screen phone-width and
          // centred instead of stretching across the whole window.
          child: ColoredBox(
            color: const Color(0xFFEFE8D6),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ClipRect(child: child!),
              ),
            ),
          ),
        );
      },
      home: kPreviewFoodCharityDashboard
          ? const MainShell()
          : const WelcomeScreen(),
      routes: {
        foodCharityDashboardRoute: (_) => const MainShell(),
      },
    );
  }
}
