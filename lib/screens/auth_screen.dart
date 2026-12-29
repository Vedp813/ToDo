import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_canvas.dart';

/// Clean consumer Sign-In / Create Account screen.
/// - Enforces dark status-bar icons in Clean Light theme (`AppBar.systemOverlayStyle`)
/// - Validates Name before Email inline (`errorText`) without sequential guesswork
/// - Provides Forgot Password recovery & high-contrast cloud sync progress with Cancel CTA
class AuthScreen extends StatefulWidget {
  final bool initialRegister;

  const AuthScreen({super.key, this.initialRegister = false});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool _isRegister;
  bool _loading = false;
  int _activeRequestToken = 0;
  bool _obscurePassword = true;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  String? _nameError;
  String? _emailError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    _isRegister = widget.initialRegister;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _cancelActiveRequest() {
    setState(() {
      _activeRequestToken++;
      _loading = false;
    });
  }

  Future<void> _submitEmailAuth() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    // Validate Name BEFORE Email, surfacing all field errors inline simultaneously
    String? nameErr;
    String? emailErr;
    String? passwordErr;

    if (_isRegister && name.isEmpty) {
      nameErr = 'Please enter your name';
    }
    if (email.isEmpty || !email.contains('@')) {
      emailErr = 'Please enter a valid email address';
    }
    if (password.length < 6) {
      passwordErr = 'Password must be at least 6 characters';
    }

    if (nameErr != null || emailErr != null || passwordErr != null) {
      setState(() {
        _nameError = nameErr;
        _emailError = emailErr;
        _passwordError = passwordErr;
      });
      if (nameErr != null) {
        _nameFocus.requestFocus();
      } else if (emailErr != null) {
        _emailFocus.requestFocus();
      } else {
        _passwordFocus.requestFocus();
      }
      return;
    }

    setState(() {
      _nameError = null;
      _emailError = null;
      _passwordError = null;
      _loading = true;
    });
    final reqToken = ++_activeRequestToken;
    final store = HabitStoreScope.of(context);

    try {
      if (_isRegister) {
        await store.register(
          email: email,
          password: password,
          name: name,
        );
      } else {
        await store.login(email: email, password: password);
      }
      if (!mounted || reqToken != _activeRequestToken) return;
      _showMsg('Account connected — your progress is now backed up!');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted || reqToken != _activeRequestToken) return;
      _showMsg(e.toString());
    } finally {
      if (mounted && reqToken == _activeRequestToken) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _submitGoogleSignIn() async {
    final store = HabitStoreScope.of(context);
    setState(() => _loading = true);
    final reqToken = ++_activeRequestToken;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: ['email'],
      );
      final googleAuth = account.authentication;
      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );
      final userCred =
          await FirebaseAuth.instance.signInWithCredential(credential);
      final idToken = await userCred.user?.getIdToken();
      if (idToken == null || idToken.isEmpty) {
        throw Exception('Could not retrieve Google sign-in token');
      }
      await store.loginWithFirebaseToken(idToken);
      if (!mounted || reqToken != _activeRequestToken) return;
      _showMsg('Signed in with Google — progress backed up!');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted || reqToken != _activeRequestToken) return;
      _showMsg('Google Sign-In failed: $e');
    } finally {
      if (mounted && reqToken == _activeRequestToken) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openForgotPasswordDialog() async {
    final store = HabitStoreScope.of(context);
    await showDialog<void>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(
        store: store,
        initialEmail: _emailCtrl.text.trim(),
      ),
    );
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final overlayStyle = palette.isDark
        ? const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          )
        : const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          systemOverlayStyle: overlayStyle,
          foregroundColor: palette.textPrimary,
          iconTheme: IconThemeData(color: palette.textPrimary),
          title: Text(
            _isRegister ? 'Create Account' : 'Sign In',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        body: AmbientCanvas(
          seed: 5,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: palette.accent.withValues(alpha: 0.32),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          color: palette.accent,
                          size: 26,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Protect your streaks in the cloud so you never lose progress if you switch phones or reinstall.',
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Toggle Login vs Create Account
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      children: [
                        _AuthTab(
                          label: 'Create Account',
                          selected: _isRegister,
                          onTap: _loading
                              ? null
                              : () => setState(() {
                                    _isRegister = true;
                                    _nameError = null;
                                    _emailError = null;
                                    _passwordError = null;
                                  }),
                        ),
                        _AuthTab(
                          label: 'Sign In',
                          selected: !_isRegister,
                          onTap: _loading
                              ? null
                              : () => setState(() {
                                    _isRegister = false;
                                    _nameError = null;
                                    _emailError = null;
                                    _passwordError = null;
                                  }),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  if (_isRegister) ...[
                    TextField(
                      controller: _nameCtrl,
                      focusNode: _nameFocus,
                      enabled: !_loading,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) {
                        if (_nameError != null) {
                          setState(() => _nameError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Name',
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                        errorText: _nameError,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  TextField(
                    controller: _emailCtrl,
                    focusNode: _emailFocus,
                    enabled: !_loading,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    onChanged: (_) {
                      if (_emailError != null) {
                        setState(() => _emailError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Email',
                      prefixIcon: const Icon(Icons.mail_outline_rounded),
                      errorText: _emailError,
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: _passwordCtrl,
                    focusNode: _passwordFocus,
                    enabled: !_loading,
                    obscureText: _obscurePassword,
                    onChanged: (_) {
                      if (_passwordError != null) {
                        setState(() => _passwordError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      errorText: _passwordError,
                      suffixIcon: IconButton(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),

                  if (!_isRegister)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading ? null : _openForgotPasswordDialog,
                        child: Text(
                          'Forgot Password?',
                          style: TextStyle(
                            color: palette.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 20),

                  if (_loading)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.accent, width: 1.4),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: palette.accent,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Syncing with cloud...',
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Encrypting & backing up your habits',
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _cancelActiveRequest,
                            child: Text(
                              'Cancel',
                              style: TextStyle(
                                color: palette.danger,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 52),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _submitEmailAuth,
                        child: Text(
                          _isRegister
                              ? 'Create Account & Back Up'
                              : 'Sign In & Sync',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: Divider(color: palette.border)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'OR',
                          style:
                              TextStyle(color: palette.textMuted, fontSize: 11),
                        ),
                      ),
                      Expanded(child: Divider(color: palette.border)),
                    ],
                  ),
                  const SizedBox(height: 16),

                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 50),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: palette.border),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _loading ? null : _submitGoogleSignIn,
                      icon: Image.asset(
                        'assets/google_logo.png',
                        height: 18,
                        width: 18,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.g_mobiledata_rounded),
                      ),
                      label: Text(
                        'Continue with Google',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _AuthTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? palette.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : palette.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _ForgotPasswordDialog extends StatefulWidget {
  final HabitStore store;
  final String initialEmail;

  const _ForgotPasswordDialog({
    required this.store,
    required this.initialEmail,
  });

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _emailCtrl;
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _statusMsg = 'Enter a valid email address first.');
      return;
    }
    setState(() {
      _busy = true;
      _statusMsg = null;
    });
    try {
      final maybeDevToken = await widget.store.requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        if (maybeDevToken != null && maybeDevToken.isNotEmpty) {
          _codeCtrl.text = maybeDevToken;
        }
        _statusMsg = 'Reset code generated. Enter code & your new password.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _statusMsg = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmReset() async {
    final email = _emailCtrl.text.trim();
    final code = _codeCtrl.text.trim();
    final newPass = _newPassCtrl.text;
    if (code.isEmpty) {
      setState(() => _statusMsg = 'Enter your reset code.');
      return;
    }
    if (newPass.length < 6) {
      setState(() => _statusMsg = 'Password must be at least 6 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _statusMsg = null;
    });
    try {
      await widget.store.confirmPasswordReset(
        email: email,
        resetToken: code,
        newPassword: newPass,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated! You can now sign in.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _statusMsg = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return AlertDialog(
      backgroundColor: palette.bgMiddle,
      title: Text(
        'Reset Password',
        style: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Account Email'),
            ),
            if (_codeSent) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _codeCtrl,
                decoration: const InputDecoration(labelText: 'Reset Code'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _newPassCtrl,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'New Password (6+ chars)'),
              ),
            ],
            if (_statusMsg != null) ...[
              const SizedBox(height: 10),
              Text(
                _statusMsg!,
                style: TextStyle(color: palette.accent, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: _busy ? null : (_codeSent ? _confirmReset : _requestCode),
          child: Text(_codeSent ? 'Update Password' : 'Send Reset Code'),
        ),
      ],
    );
  }
}
