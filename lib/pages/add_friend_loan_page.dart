import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/funds_text_field.dart';

class AddFriendLoanPage extends StatefulWidget {
  const AddFriendLoanPage({Key? key}) : super(key: key);

  @override
  State<AddFriendLoanPage> createState() => _AddFriendLoanPageState();
}

class _AddFriendLoanPageState extends State<AddFriendLoanPage> {
  bool _isGive = true; // true = I gave, false = I took
  bool _isOnline = true; // true = online, false = cash
  bool _saving = false;

  final _amountCtrl = TextEditingController();
  final _partyCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();


  // ─── Helpers for dark / light styling ───
  Color _bg(bool selected, bool dark) => selected
      ? (dark ? Colors.white : Colors.black)
      : (dark ? Colors.black : Colors.white);

  Color _fg(bool selected, bool dark) => selected
      ? (dark ? Colors.black : Colors.white)
      : (dark ? Colors.white : Colors.black);

  @override
  void dispose() {
    _amountCtrl.dispose();
    _partyCtrl.dispose();
    _purposeCtrl.dispose();
    _tagsCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  // ─── Save to Supabase ───
  Future<void> _saveLoan() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = num.parse(_amountCtrl.text.trim());
    setState(() => _saving = true);

    final uid = Supabase.instance.client.auth.currentUser!.id;
    final tags = _tagsCtrl.text
        .split(RegExp(r'[ ,]+'))
        .where((e) => e.trim().isNotEmpty)
        .toList();

    await Supabase.instance.client.from('friend_loans').insert({
      'user_id': uid,
      'direction': _isGive ? 'give' : 'take',
      'amount': amount,
      'mode': _isOnline ? 'online' : 'cash',
      'counterparty': _partyCtrl.text.trim(),
      'purpose':
          _purposeCtrl.text.trim().isEmpty ? null : _purposeCtrl.text.trim(),
      'tags': tags.isEmpty ? null : tags,
      'note': _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Saved ${_isGive ? 'Gave' : 'Took'} ₹$amount ✔'),
      ));
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = dark ? Colors.white : Colors.black;
    final borderColor = dark ? Colors.white : Colors.black;


    return Scaffold(
      backgroundColor: dark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: labelColor),
        title: Text('Split & Settle', style: TextStyle(color: labelColor)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // GIVE / TAKE toggle (same style as Credit/Debit)
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _isGive = true),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _bg(_isGive, dark),
                          border: Border.all(
                            color: borderColor,
                            width: 1,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        alignment: Alignment.center,
                        child: Text('Give',
                            style: TextStyle(
                                color: _fg(_isGive, dark),
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _isGive = false),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _bg(!_isGive, dark),
                          border: Border.all(
                            color: borderColor,
                            width: 1,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        alignment: Alignment.center,
                        child: Text('Take',
                            style: TextStyle(
                                color: _fg(!_isGive, dark),
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Amount field
              FundsTextField(
                controller: _amountCtrl,
                label: 'Amount',
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Enter amount' : null,
              ),
              const SizedBox(height: 16),

              // ONLINE / CASH toggle with center switch (identical to ManageFundsPage)
              SizedBox(
                height: 48,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _isOnline = true),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.indigoAccent.withOpacity(0.9),
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(8),
                                  bottomLeft: Radius.circular(8),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const Text('Online',
                                  style: TextStyle(color: Colors.white)),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _isOnline = false),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withOpacity(0.9),
                                borderRadius: BorderRadius.only(
                                  topRight: Radius.circular(8),
                                  bottomRight: Radius.circular(8),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const Text('Cash',
                                  style: TextStyle(color: Colors.white)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Switch(
                      value: !_isOnline,
                      // off=online, on=cash
                      onChanged: (v) => setState(() => _isOnline = !v),
                      activeColor: Colors.redAccent.withOpacity(0.9),
                      activeTrackColor: Colors.white,
                      inactiveThumbColor: Colors.indigoAccent.withOpacity(0.9),
                      inactiveTrackColor: Colors.white,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Counterparty name
              FundsTextField(
                controller: _partyCtrl,
                label: _isGive ? 'To (Name)' : 'From (Name)',
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              // Purpose
              FundsTextField(
                  controller: _purposeCtrl, label: 'Purpose (optional)'),
              const SizedBox(height: 16),

              // Tags
              FundsTextField(
                  controller: _tagsCtrl,
                  label: 'Tags (comma/space separated) – optional'),
              const SizedBox(height: 16),

              // Note
              FundsTextField(controller: _noteCtrl, label: 'Note (optional)'),
              const SizedBox(height: 24),

              // Save button
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isGive
                        ? Colors.green.withOpacity(0.9)
                        : Colors.redAccent.withOpacity(0.9),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6)),
                  ),
                  onPressed: _saving ? null : _saveLoan,
                  child: _saving
                      ? const CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2)
                      : Text(_isGive ? 'Save as Gave' : 'Save as Took'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
