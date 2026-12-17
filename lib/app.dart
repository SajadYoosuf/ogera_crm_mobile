import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme.dart';
import 'features/auth/models/auth_state.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/attendance/providers/attendance_provider.dart';
import 'features/attendance/providers/location_queue_provider.dart';
import 'main_shell.dart';
import 'core/permissions/location_permission_provider.dart';
import 'features/leads/providers/lead_list_provider.dart';
import 'features/leads/providers/lead_form_provider.dart';

class OgeraCrmApp extends StatelessWidget {
  const OgeraCrmApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..init()),
        ChangeNotifierProvider(create: (_) => AttendanceProvider()),
        ChangeNotifierProvider(create: (_) => LocationQueueProvider()),
        ChangeNotifierProvider(create: (_) => LocationPermissionProvider()),
        ChangeNotifierProvider(create: (_) => LeadListProvider()),
        ChangeNotifierProvider(create: (_) => LeadFormProvider()),
      ],
      child: MaterialApp(
        title: 'Ogera CRM',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const _AppGate(),
      ),
    );
  }
}

class _AppGate extends StatelessWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>().state;

    switch (auth.status) {
      case AuthStatus.unknown:
        return const _SplashScreen();
      case AuthStatus.unauthenticated:
        return const LoginScreen();
      case AuthStatus.authenticated:
        return const MainShell();
    }
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(26),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.groups_rounded,
                  color: Colors.white, size: 36),
            ),
            const SizedBox(height: 20),
            Text(
              'Ogera CRM',
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    color: Colors.white,
                  ),
            ),
            const SizedBox(height: 32),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(Colors.white54),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


