import 'package:flutter/material.dart';

import 'auth/auth_session.dart';
import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'network/api_client.dart';
import 'screens/business_setup_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
void main() {
  runApp(const TanzeemApp());
}

class TanzeemApp extends StatefulWidget {
  const TanzeemApp({super.key});

  @override
  State<TanzeemApp> createState() => _TanzeemAppState();
}

class _TanzeemAppState extends State<TanzeemApp> {
  @override
  void initState() {
    super.initState();

    AuthSession.sessionExpired.addListener(handleSessionExpiration);
  }

  void handleSessionExpiration() {
    if (!AuthSession.sessionExpired.value) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !AuthSession.sessionExpired.value) {
        return;
      }

      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    });
  }

  @override
  void dispose() {
    AuthSession.sessionExpired.removeListener(handleSessionExpiration);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Tanzeem',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0B5F4A),
          primary: const Color(0xFF0B5F4A),
          surface: Colors.white,
        ),
      ),

      home: const SessionGate(),
    );
  }
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  bool isLoading = true;
  bool isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    restoreSession();
  }

  Future<void> restoreSession() async {
    bool restored = await AuthSession.restoreSession();

    if (restored && AuthSession.isAccessTokenExpired) {
      restored = await ApiClient.refreshSession();
    }

    if (!mounted) return;

    setState(() {
      isLoggedIn = restored;
      isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF7F9F8),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF0B5F4A)),
        ),
      );
    }

    if (isLoggedIn && AuthSession.userId != null) {
      if (AuthSession.businessId == null) {
        return BusinessSetupScreen(userId: AuthSession.userId!);
      }

      return const MainScreen();
    }

    return const LoginScreen();
  }
}
