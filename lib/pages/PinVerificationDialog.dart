import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PinVerificationDialog extends StatefulWidget {
  const PinVerificationDialog({super.key});

  @override
  State<PinVerificationDialog> createState() => _PinVerificationDialogState();
}

class _PinVerificationDialogState extends State<PinVerificationDialog> {
  final TextEditingController pinController = TextEditingController();
  String? errorText;
  bool isLoading = false;

  Future<bool> verifyPin(String enteredPin) async {
    setState(() => isLoading = true);

    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      setState(() {
        isLoading = false;
        errorText = 'User not logged in.';
      });
      return false;
    }

    try {
      final response = await Supabase.instance.client
          .from('profiles')
          .select('pin')
          .eq('id', userId)
          .single();

      final storedPin = response['pin']?.toString();

      setState(() => isLoading = false);

      return storedPin == enteredPin;
    } catch (e) {
      setState(() {
        isLoading = false;
        errorText = 'Error verifying PIN';
      });
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enter PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: pinController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            decoration: InputDecoration(
              hintText: 'Enter your 4-digit PIN',
              errorText: errorText,
            ),
          ),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: CircularProgressIndicator(),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () async {
            final isValid = await verifyPin(pinController.text.trim());
            if (isValid) {
              Navigator.pop(context, true);
            } else {
              setState(() {
                errorText = 'Incorrect PIN';
              });
            }
          },
          child: const Text('Verify'),
        ),
      ],
    );
  }
}
