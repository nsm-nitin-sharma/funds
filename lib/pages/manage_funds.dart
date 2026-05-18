import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/funds_text_field.dart';

class ManageFundsPage extends StatefulWidget {
  const ManageFundsPage({Key? key}) : super(key: key);

  @override
  State<ManageFundsPage> createState() => _ManageFundsPageState();
}

class _ManageFundsPageState extends State<ManageFundsPage> {
  bool _isCredit = true; // true = credit, false = debit
  bool _isOnline = true; // true = online, false = cash

  final _amountController = TextEditingController();
  final _toFromController = TextEditingController();
  final _purposeController = TextEditingController();
  final _noteController = TextEditingController();
  final _tagController = TextEditingController();

  String? _selectedCategory;
  final _categories = [
    'Food',
    'Transport',
    'Rent',
    'Shopping',
    'Entertainment',
    'Other'
  ];

  bool _saving = false;

  // ──────────────────────────────────────────────────────────────────────────
  //  Helpers for dark / light toggle styling
  // ──────────────────────────────────────────────────────────────────────────
  Color _bg(bool selected, bool dark) => selected
      ? (dark ? Colors.white : Colors.black)
      : (dark ? Colors.black : Colors.white);

  Color _fg(bool selected, bool dark) => selected
      ? (dark ? Colors.black : Colors.white)
      : (dark ? Colors.white : Colors.black);

  // ──────────────────────────────────────────────────────────────────────────
  //  Confirmation dialog then save
  // ──────────────────────────────────────────────────────────────────────────
  Future<void> _confirmAndSave() async {
    final amount = num.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a valid amount')));
      return;
    }

    final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Confirm'),
            content: Text(
                'Are you sure you want to ${_isCredit ? 'credit' : 'debit'} ₹$amount?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Yes')),
            ],
          ),
        ) ??
        false;

    if (confirm) _save(amount);
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  Save to Supabase
  // ──────────────────────────────────────────────────────────────────────────
  Future<void> _save(num amount) async {
    setState(() => _saving = true);
    final supa = Supabase.instance.client;
    final uid = supa.auth.currentUser!.id;

    final tags = _tagController.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    try {
      // insert transaction
      await supa.from('funds_transactions').insert({
        'user_id': uid,
        'amount': amount,
        'type': _isCredit ? 'credit' : 'debit',
        'mode': _isOnline ? 'bank' : 'cash',
        'from': _isCredit ? _toFromController.text.trim() : null,
        'to': !_isCredit ? _toFromController.text.trim() : null,
        'purpose': _purposeController.text.trim().isEmpty
            ? null
            : _purposeController.text.trim(),
        'category': _selectedCategory,
        'tags': tags.isEmpty ? null : tags,
        'note': _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
      });

      // update balances
      final bal = await supa
          .from('funds_balances')
          .select('bank_balance, cash_balance')
          .eq('user_id', uid)
          .maybeSingle();

      num bank = (bal?['bank_balance'] ?? 0) as num;
      num cash = (bal?['cash_balance'] ?? 0) as num;

      if (_isOnline) {
        bank = _isCredit ? bank + amount : bank - amount;
      } else {
        cash = _isCredit ? cash + amount : cash - amount;
      }

      await supa.from('funds_balances').upsert(
        {
          'user_id': uid,
          'bank_balance': bank,
          'cash_balance': cash,
        },
        onConflict: 'user_id',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              '${_isCredit ? 'Credited' : 'Debited'} ₹$amount successfully!'),
        ));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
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
        title: Text('Manage Funds', style: TextStyle(color: labelColor)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // CREDIT / DEBIT toggle
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _isCredit = true),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _bg(_isCredit, dark),
                        border: Border.all(color: borderColor, width: 1,),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      alignment: Alignment.center,
                      child: Text('Credit',
                          style: TextStyle(
                              color: _fg(_isCredit, dark),
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _isCredit = false),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _bg(!_isCredit, dark),
                        border: Border.all(color: borderColor, width: 1,),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      alignment: Alignment.center,
                      child: Text('Debit',
                          style: TextStyle(
                              color: _fg(!_isCredit, dark),
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Amount
            FundsTextField(
              controller: _amountController,
              label: 'Amount',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            // ONLINE / CASH toggle with switch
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
                    // left(off)=online, right(on)=cash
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
            // To / From field
            FundsTextField(controller: _toFromController, label: _isCredit ? 'From (optional)' : 'To (optional)'),
            const SizedBox(height: 16),
            // Purpose field
            FundsTextField(controller: _purposeController, label: 'Purpose (optional)'),
            const SizedBox(height: 16),
            // Category dropdown
            InputDecorator(
              decoration: InputDecoration(
                labelText: 'Category',
                labelStyle: TextStyle(color: labelColor),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: labelColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: labelColor, width: 2),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCategory,
                  isExpanded: true,
                  dropdownColor: dark ? Colors.black : Colors.white,
                  iconEnabledColor: labelColor,
                  style: TextStyle(color: labelColor),
                  items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (val) => setState(() => _selectedCategory = val),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Tags
            FundsTextField(controller: _tagController, label: 'Tags (comma separated) – optional'),
            const SizedBox(height: 16),
            // Note
            FundsTextField(controller: _noteController, label: 'Note (optional)'),
            const SizedBox(height: 24),
            // Final Button
            SizedBox(
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isCredit ? Colors.green.withOpacity(0.9) : Colors.redAccent.withOpacity(0.9),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                ),
                onPressed: _saving ? null : _confirmAndSave,
                child: _saving
                    ? const CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2)
                    : Text(_isCredit ? 'Credit' : 'Debit'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _toFromController.dispose();
    _purposeController.dispose();
    _noteController.dispose();
    _tagController.dispose();
    super.dispose();
  }
}
