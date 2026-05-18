import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../widgets/funds_text_field.dart';
import 'login_user.dart';
import 'dart:io' show Platform;            // ⬅️  add this import

/// ---------------------------------------------------------------------------
/// RegisterPage – minimal register screen with a link back to LoginPage.
/// ---------------------------------------------------------------------------
// RegisterPage & LoginPage with system-aware themes and custom styling
class RegisterPage extends StatefulWidget {
  const RegisterPage({Key? key}) : super(key: key);

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _pinController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _pinController.dispose();
    super.dispose();
  }


  Future<void> _saveFcmToken() async {
    /* 1️⃣  ASK PERMISSION (Android 13 + or iOS) */
    await FirebaseMessaging.instance.requestPermission();

    /* 2️⃣  GET TOKEN */
    final fcmToken = await FirebaseMessaging.instance.getToken();

    /* 3️⃣  YOUR EXISTING USER‑CREATION LOGIC (email+pwd / Supabase signUp) */
    // await Supabase.instance.client.auth.signUp(...);

    /* 4️⃣  SAVE TOKEN IN user_devices TABLE */
    final supa = Supabase.instance.client;
    final uid  = supa.auth.currentUser?.id;

    if (uid != null && fcmToken != null) {
      await supa.from('user_devices').upsert(
          {
            'user_id':   uid,
            'fcm_token': fcmToken,
            'device_os': Platform.isAndroid ? 'android' : 'ios',
          },
          onConflict: 'fcm_token'   // avoids duplicates if you re‑register
      );
    }
  }


  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final supa = Supabase.instance.client;

      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final name = _nameController.text.trim();
      final pin = _pinController.text;

      // Step 1: Register user
      await supa.auth.signUp(email: email, password: password);

      // Step 2: Immediately sign in (to activate session)
      final loginResponse = await supa.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final user = loginResponse.user;
      if (user == null) throw Exception("Login after signup failed");

      /* 🔑 — save / upsert the FCM token */
      await _saveFcmToken();

      // Step 3: Now that session is active, insert into profiles
      await supa.from('profiles').insert({
        'id': user.id,
        'full_name': name,
        'pin': pin,
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registration successful!')),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
    } on AuthException catch (e) {
      // Supabase auth errors are user-friendly already
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      // Any other error (like DB insert issues etc.)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Something went wrong. Please try again.')),
      );
      debugPrint('Unexpected error: $e'); // developer log
    } finally {
      setState(() => _isLoading = false);
    }
  }



  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'F U N D S',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Register',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 32),
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    children: [
                      FundsTextField(
                        label: 'Full Name',
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        labelColor: isDark ? Colors.white : Colors.black,
                        borderColor: isDark ? Colors.white : Colors.black,
                        validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Please enter your name' : null,
                      ),
                      const SizedBox(height: 16),
                      FundsTextField(
                        label: 'Email',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        labelColor: isDark ? Colors.white : Colors.black,
                        borderColor: isDark ? Colors.white : Colors.black,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Please enter your email';
                          final emailRegex = RegExp(r'^\S+@\S+\.\S+$');
                          return emailRegex.hasMatch(v.trim()) ? null : 'Enter a valid email';
                        },
                      ),
                      const SizedBox(height: 16),
                      FundsTextField(
                        label: 'Password',
                        controller: _passwordController,
                        obscureText: true,
                        textInputAction: TextInputAction.next,
                        labelColor: isDark ? Colors.white : Colors.black,
                        borderColor: isDark ? Colors.white : Colors.black,
                        validator: (v) =>
                        (v != null && v.length < 6) ? 'Minimum 6 characters required' : null,
                      ),
                      const SizedBox(height: 16),
                      FundsTextField(
                        label: '4‑Digit PIN',
                        controller: _pinController,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        labelColor: isDark ? Colors.white : Colors.black,
                        borderColor: isDark ? Colors.white : Colors.black,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        validator: (v) =>
                        (v != null && v.length != 4) ? 'Enter exactly 4 digits' : null,
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDark ? Colors.white : Colors.black,
                            foregroundColor: isDark ? Colors.black : Colors.white,
                          ),
                          onPressed: _isLoading ? null : _register,
                          child: _isLoading
                              ? const CircularProgressIndicator(strokeWidth: 2)
                              : const Text('Register'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(builder: (_) => const LoginPage()),
                            );
                          },
                          child: Text(
                            'Login Here',
                            style: TextStyle(
                              fontSize: 14,
                              color: isDark ? Colors.white : Colors.black,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
