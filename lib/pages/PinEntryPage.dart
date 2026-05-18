import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PinEntryPage extends StatefulWidget {
  const PinEntryPage({super.key});

  @override
  State<PinEntryPage> createState() => _PinEntryPageState();
}

class _PinEntryPageState extends State<PinEntryPage> {
  final _pinController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  Future<void> _verifyPin() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final supa = Supabase.instance.client;
      final user = supa.auth.currentUser;

      if (user == null) {
        setState(() => _error = 'User not logged in.');
        return;
      }

      final response = await supa
          .from('profiles')
          .select('pin')
          .eq('id', user.id)
          .maybeSingle();

      if (response == null) {
        setState(() => _error = 'No PIN found.');
        return;
      }

      if (response['pin'] == _pinController.text.trim()) {
        // ✅ PIN matches, go to homepage
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        setState(() => _error = 'Incorrect PIN');
      }
    } catch (e) {
      setState(() => _error = 'Something went wrong');
      print(e);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _pinController.addListener(() {
      if (_pinController.text.trim().length == 4 && !_isLoading) {
        _verifyPin();
      }
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter your PIN',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _pinController,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  counterText: '',
                  labelText: '4-digit PIN',
                  labelStyle: TextStyle(color: textColor),
                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: textColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: textColor),
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              // const SizedBox(height: 24),
              // SizedBox(
              //   width: double.infinity,
              //   height: 48,
              //   child: ElevatedButton(
              //     style: ElevatedButton.styleFrom(
              //       backgroundColor: textColor,
              //       foregroundColor: isDark ? Colors.black : Colors.white,
              //     ),
              //     onPressed: _isLoading ? null : _verifyPin,
              //     child: _isLoading
              //         ? const CircularProgressIndicator(strokeWidth: 2)
              //         : const Text('Confirm'),
              //   ),
              // ),
            ],
          ),
        ),
      ),
    );
  }
}
