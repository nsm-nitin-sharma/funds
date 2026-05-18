import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../widgets/funds_text_field.dart';
import 'dart:async';

class TransactionHistoryPage extends StatefulWidget {
  const TransactionHistoryPage({Key? key}) : super(key: key);

  @override
  State<TransactionHistoryPage> createState() => _TransactionHistoryPageState();
}

class _TransactionHistoryPageState extends State<TransactionHistoryPage> {
  // ─── pagination ───
  static const int _pageSize = 10;
  int _offset = 0;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;

  // ─── data ───
  final List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _shown = [];

  // ─── filters / search ───
  String _search = '';
  String? _categoryFilter;
  DateTimeRange? _dateFilter;
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  // categories
  final _categories = [
    'Food',
    'Transport',
    'Rent',
    'Shopping',
    'Entertainment',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _fetchPage(reset: true);
    checkFirstTime();
  }

  //----------------------------------guide--------------------------------------//
  void checkFirstTime() async {
    final prefs = await SharedPreferences.getInstance();
    bool seen = prefs.getBool('seen_delete_guide') ?? false;

    if (!seen) {
      Future.delayed(Duration(milliseconds: 500), () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Tip: Hold item to edit")),
        );
      });

      prefs.setBool('seen_delete_guide', true);
    }
  }

  // ────────────────────────────────── DATA FETCH ──────────────────────────────────
  Future<void> _fetchPage({bool reset = false}) async {
    if (reset) {
      _offset = 0;
      _hasMore = true;
      _transactions.clear();
      setState(() => _loading = true);
    } else {
      setState(() => _loadingMore = true);
    }

    final uid = Supabase.instance.client.auth.currentUser!.id;
    final data = await Supabase.instance.client
        .from('funds_transactions')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .range(_offset, _offset + _pageSize - 1); // 0‑based inclusive

    if (reset) {
      _loading = false;
    } else {
      _loadingMore = false;
    }

    _offset += data.length;
    _hasMore = data.length == _pageSize;
    _transactions.addAll(List<Map<String, dynamic>>.from(data));

    _applyFilters();
  }

  // ────────────────────────────────── SEARCH (remote) ─────────────────────────────
  Future<void> _remoteSearch(String text) async {
    final uid = Supabase.instance.client.auth.currentUser!.id;
    final query = Supabase.instance.client
        .from('funds_transactions')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(200); // Limit to avoid heavy loads

    final data = await query;

    final results = List<Map<String, dynamic>>.from(data).where((t) {
      final lowerText = text.toLowerCase();
      return (t['purpose']?.toString().toLowerCase().contains(lowerText) ?? false) ||
          (t['to']?.toString().toLowerCase().contains(lowerText) ?? false) ||
          (t['from']?.toString().toLowerCase().contains(lowerText) ?? false) ||
          (t['tags']?.join(',').toLowerCase().contains(lowerText) ?? false) ||
          t['amount'].toString().contains(lowerText);
    }).toList();

    // Then apply filters
    _shown = results.where((t) {
      final inCat = _categoryFilter == null || _categoryFilter!.isEmpty || t['category'] == _categoryFilter;
      final created = DateTime.parse(t['created_at']).toLocal();
      final inDate = _dateFilter == null ||
          (created.isAfter(_dateFilter!.start.subtract(const Duration(seconds: 1))) &&
              created.isBefore(_dateFilter!.end.add(const Duration(days: 1))));
      return inCat && inDate;
    }).toList();

    setState(() {});
  }

  // ─────────────────────────── LOCAL FILTER (no search) ───────────────────────────
  void _applyFilters() {
    // Only called when _search is empty
    _shown = _transactions.where((t) {
      final inCat = _categoryFilter == null ||
          _categoryFilter!.isEmpty ||
          t['category'] == _categoryFilter;

      final created = DateTime.parse(t['created_at']).toLocal();
      final inDate = _dateFilter == null ||
          (created.isAfter(
              _dateFilter!.start.subtract(const Duration(seconds: 1))) &&
              created.isBefore(_dateFilter!.end.add(const Duration(days: 1))));

      return inCat && inDate;
    }).toList();

    setState(() {});
  }

  // ───────────────────────────── DATE PICKER ─────────────────────────────
  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _dateFilter = picked);
      _search.isEmpty ? _applyFilters() : _remoteSearch(_search);
    }
  }

  // ───────────────────────────── EDIT LOGIC ─────────────────────────────
  Future<void> _editTransaction(Map<String, dynamic> tx) async {
    if (!await _askPin()) return;

    await showDialog(
      context: context,
      builder: (_) =>
          _EditTransactionDialog(transaction: tx, categories: _categories),
    );
    _fetchPage(reset: true);
  }

  Future<bool> _askPin() async {
    final pinCtrl = TextEditingController();
    bool valid = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter PIN'),
        content: TextField(
          controller: pinCtrl,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          decoration: const InputDecoration(labelText: '4‑digit PIN'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final entered = pinCtrl.text.trim();
              if (entered.length != 4) return;
              final prof = await Supabase.instance.client
                  .from('profiles')
                  .select('pin')
                  .eq('id', Supabase.instance.client.auth.currentUser!.id)
                  .single();
              if (prof['pin'] == entered) {
                valid = true;
                Navigator.pop(ctx);
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    return valid;
  }

  // ───────────────────────────── UI ─────────────────────────────
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = dark ? Colors.white : Colors.black;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () async {
              await showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (ctx) => StatefulBuilder(
                  builder: (ctx, setSheetState) {
                    final isDark = Theme.of(ctx).brightness == Brightness.dark;
                    final col = isDark ? Colors.white : Colors.black;
                    return _buildFilterSheet(col, isDark, setSheetState);
                  },
                ),
              );
            },
          )
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                  labelText: 'Search', border: OutlineInputBorder()),
              onChanged: (v) {
                _search = v.trim().toLowerCase();
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), () {
                  if (_search.isEmpty) {
                    _applyFilters();
                  } else {
                    _remoteSearch(_search);
                  }
                });
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
              itemCount: _shown.length + (_hasMore && _search.isEmpty ? 1 : 0),
              itemBuilder: (ctx, i) {
                if (i == _shown.length) {
                  // Load‑more cell
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: _loadingMore
                          ? const CircularProgressIndicator()
                          : OutlinedButton(
                        onPressed: _fetchPage,
                        child: const Text('Load More'),
                      ),
                    ),
                  );
                }

                final t = _shown[i];
                final date = DateFormat('dd MMM, hh:mm a')
                    .format(DateTime.parse(t['created_at']).toLocal());
                final isCredit = t['type'] == 'credit';
                final amtColor = isCredit ? Colors.green : Colors.red;

                return GestureDetector(
                  onLongPress: () => _editTransaction(t),
                  child: Card(
                    color: dark ? Colors.grey[900] : Colors.white,
                    margin: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: amtColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isCredit ? 'Credit' : 'Debit',
                                  style: TextStyle(
                                    color: amtColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Text('₹${t['amount']}',
                                  style: TextStyle(
                                      color: amtColor,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (t['purpose'] != null)
                            Text('Purpose: ${t['purpose']}', style: TextStyle(color: labelColor)),
                          if (t['to'] != null)
                            Text('To: ${t['to']}', style: TextStyle(color: labelColor)),
                          if (t['from'] != null)
                            Text('From: ${t['from']}', style: TextStyle(color: labelColor)),
                          Text('Mode: ${t['mode']} | Category: ${t['category'] ?? 'N/A'}',
                              style: TextStyle(color: labelColor)),
                          const SizedBox(height: 8),
                          if (t['tags'] != null && (t['tags'] as List).isNotEmpty)
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: (t['tags'] as List).map<Widget>((tag) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    color: dark
                                        ? Colors.blueGrey
                                        : Colors.grey.shade300,
                                  ),
                                  child: Text(tag,
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: dark
                                              ? Colors.white
                                              : Colors.black)),
                                );
                              }).toList(),
                            ),
                          const SizedBox(height: 8),
                          Text('Date: $date',
                              style: TextStyle(color: labelColor)),
                          if (t['note'] != null)
                            Text('Note: ${t['note']}',
                                style: TextStyle(color: labelColor)),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────── Filter Sheet ─────────────────────────────
  Widget _buildFilterSheet(Color labelColor, bool dark,
      void Function(VoidCallback) setSheetState) {
    final borderColor = labelColor;

    return Padding(
      padding: const EdgeInsets.only(top: 24, left: 16, right: 16, bottom: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InputDecorator(
            decoration: InputDecoration(
              labelText: 'Category',
              labelStyle: TextStyle(color: labelColor),
              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: borderColor)),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: borderColor)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _categoryFilter?.isEmpty == true ? null : _categoryFilter,
                isExpanded: true,
                dropdownColor: dark ? Colors.black : Colors.white,
                iconEnabledColor: labelColor,
                style: TextStyle(color: labelColor),
                items: [
                  const DropdownMenuItem<String>(value: '', child: Text('All')),
                  ..._categories.map((c) =>
                      DropdownMenuItem<String>(value: c, child: Text(c))),
                ],
                onChanged: (v) {
                  setState(() => _categoryFilter = v);
                  setSheetState(() {});
                  _search.isEmpty ? _applyFilters() : _remoteSearch(_search);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: borderColor),
              borderRadius: BorderRadius.circular(8),
            ),
            child: ListTile(
              title: Text(
                _dateFilter == null
                    ? 'Any date'
                    : '${DateFormat('dd MMM').format(_dateFilter!.start)} - ${DateFormat('dd MMM').format(_dateFilter!.end)}',
                style: TextStyle(color: labelColor),
              ),
              trailing: Icon(Icons.calendar_month, color: labelColor),
              onTap: _pickDate,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

/* ───────────────────────── EDIT DIALOG (unchanged) ──────────────────────────
   paste your existing _EditTransactionDialog class here – no changes needed. */

// Edit dialog
class _EditTransactionDialog extends StatefulWidget {
  final Map<String, dynamic> transaction;
  final List<String> categories;
  const _EditTransactionDialog({required this.transaction, required this.categories});

  @override
  State<_EditTransactionDialog> createState() => _EditTransactionDialogState();
}

class _EditTransactionDialogState extends State<_EditTransactionDialog> {
  late bool _isOnline;
  late String? _selectedCategory;
  late TextEditingController _purpose;
  late TextEditingController _toFrom;
  late TextEditingController _tags;
  late TextEditingController _note;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _isOnline = widget.transaction['mode'] == 'bank';
    _selectedCategory = widget.transaction['category'];
    _purpose = TextEditingController(text: widget.transaction['purpose'] ?? '');
    _toFrom = TextEditingController(
        text: widget.transaction['type'] == 'credit' ? widget.transaction['from'] ?? '' : widget.transaction['to'] ?? '');
    _tags = TextEditingController(text: (widget.transaction['tags'] as List?)?.join(', ') ?? '');
    _note = TextEditingController(text: widget.transaction['note'] ?? '');
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final supa = Supabase.instance.client;
    final id = widget.transaction['id'];

    final tagList = _tags.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    await supa.from('funds_transactions').update({
      'mode': _isOnline ? 'bank' : 'cash',
      widget.transaction['type'] == 'credit' ? 'from' : 'to': _toFrom.text.trim(),
      'purpose': _purpose.text.trim(),
      'category': _selectedCategory?.isEmpty == true ? null : _selectedCategory,
      'tags': tagList.isEmpty ? null : tagList,
      'note': _note.text.trim(),
    }).eq('id', id);

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = dark ? Colors.white : Colors.black;
    return AlertDialog(
      title: const Text('Edit Transaction'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Online'),
                Switch(value: !_isOnline, onChanged: (v) => setState(() => _isOnline = !v)),
                const Text('Cash'),
              ],
            ),
            const SizedBox(height: 8),
            FundsTextField(controller: _toFrom, label: widget.transaction['type'] == 'credit' ? 'From' : 'To'),
            const SizedBox(height: 8),
            FundsTextField(controller: _purpose, label: 'Purpose'),
            const SizedBox(height: 8),
            InputDecorator(
              decoration: InputDecoration(
                labelText: 'Category',
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: labelColor)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCategory?.isEmpty == true ? null : _selectedCategory,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem<String>(value: '', child: Text('None')),
                    ...widget.categories
                        .map((c) => DropdownMenuItem<String>(value: c, child: Text(c)))
                  ],
                  onChanged: (v) => setState(() => _selectedCategory = v),
                ),
              ),
            ),
            const SizedBox(height: 8),
            FundsTextField(controller: _tags, label: 'Tags (comma separated)'),
            const SizedBox(height: 8),
            FundsTextField(controller: _note, label: 'Note'),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(onPressed: _saving ? null : _save, child: const Text('Save')),
      ],
    );
  }

  @override
  void dispose() {
    _purpose.dispose();
    _toFrom.dispose();
    _tags.dispose();
    _note.dispose();
    super.dispose();
  }
}
