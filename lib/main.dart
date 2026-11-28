import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'core/auth_refresh.dart';
import 'core/local_emulator.dart';
import 'core/theme.dart';
import 'firebase_options.dart';
import 'screens/child_dashboard.dart';
import 'screens/parent_dashboard.dart';
import 'screens/verify_email_screen.dart';
import 'screens/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (useLocalEmulator) {
    await Firebase.initializeApp(options: localEmulatorOptions);
    await connectToLocalEmulator();
  } else {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
  runApp(const KidLinkApp());
}

class KidLinkApp extends StatelessWidget {
  const KidLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KidLink',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: const AuthGate(),
    );
  }
}

/// Родитель = аккаунт с подтверждённым email. Телефон ребёнка = анонимный аккаунт.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return ValueListenableBuilder<int>(
          valueListenable: authRefresh,
          builder: (context, _, _) {
            final user = FirebaseAuth.instance.currentUser;
            if (user == null) return const WelcomeScreen();
            if (user.isAnonymous) return const ChildDashboard();
            if (!user.emailVerified) return const VerifyEmailScreen();
            return const ParentDashboard();
          },
        );
      },
    );
  }
}
