import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/login_service.dart';
import '../theme.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _loading = false;

  Future<void> _handleSignIn() async {
    setState(() => _loading = true);
    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: ['email'],
      );
      final googleAuth = account.authentication;

      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final userCredential = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      final firebaseUser = userCredential.user;
      if (firebaseUser == null) throw Exception('Firebase sign-in failed');

      final idToken = await firebaseUser.getIdToken();
      if (idToken == null || idToken.isEmpty)
        throw Exception('Failed to obtain Firebase ID token');

      final backendProfile = await ApiService.loginWithFirebaseToken(idToken);

      // Persist bearer token so other screens can access / copy it.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('bearer_token', idToken);
      await prefs.setString(
        'auth_profile',
        jsonEncode(backendProfile.toJson()),
      );

      // Successfully signed in and backend accepted token. Navigate to Home.
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sign in failed: ${e.toString()}')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 24),
              Text(
                'discipline',
                style: TextStyle(
                  fontSize: AppTextSize.s42,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Track habits. Build consistency.',
                style: TextStyle(color: colors.muted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 56),

              // Illustration / placeholder
              Container(
                width: 180,
                height: 140,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.hourglass_empty,
                  size: 72,
                  color: colors.muted,
                ),
              ),

              const SizedBox(height: 48),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Image.asset(
                    'assets/google_logo.png',
                    height: 20,
                    width: 20,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.g_mobiledata, size: 20),
                  ),
                  label: _loading
                      ? const CircularProgressIndicator.adaptive()
                      : const Text('Continue with Google'),
                  onPressed: _loading ? null : _handleSignIn,
                ),
              ),

              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const HomeScreen()),
                  );
                },
                child: Text(
                  'Continue as guest',
                  style: TextStyle(color: colors.low),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
