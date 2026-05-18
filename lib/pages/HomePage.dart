import 'package:Funds/pages/calculator.dart';
import 'package:Funds/pages/passwords_page.dart';
import 'package:Funds/pages/profile.dart';
import 'package:Funds/pages/transactions.dart';
import 'package:Funds/pages/view_friend_loans_page.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'PinVerificationDialog.dart';
import 'add_friend_loan_page.dart';
import 'login_user.dart';
import 'manage_funds.dart';

/// HomePage – greeting • total pill • drawer • funds popup • analysis cards
class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // ─────────────────── user/funds state ───────────────────
  String _userName = 'User';
  bool _loadingName = true;

  bool _checkingFunds = true; // Are we deciding to show funds popup?
  bool _loadingTotal = true; // Fetching total funds?
  num _totalFunds = 0; // bank + cash

  final _bankController = TextEditingController();
  final _cashController = TextEditingController();

  // ─────────────────── analysis state ───────────────────
  int _selectedPeriod = 0; // 0 = week, 1 = month, 2 = year
  int _periodOffset = 0; // 0 = current, 1 = previous, …
  double _totalCredit = 0;
  double _totalDebit = 0;

  //-----------------bank/cash balance stat------------
  num _bankBalance = 0;
  num _cashBalance = 0;

  //-----------------------------------------

  // ─────────────────── init ───────────────────
  @override
  void initState() {
    super.initState();
    // // Foreground messages
    // FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    //   print("📲 Foreground message: ${message.notification?.title}");
    //   if (message.notification != null && mounted) {
    //     final snackBar = SnackBar(
    //       content: Text("🔔 ${message.notification!.title!}"),
    //       duration: const Duration(seconds: 3),
    //     );
    //     ScaffoldMessenger.of(context).showSnackBar(snackBar);
    //   }
    // });
    //
    // // App opened from background
    // FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    //   print("🚪 App opened from notification");
    // });
    //
    // // App opened from terminated
    // FirebaseMessaging.instance.getInitialMessage().then((
    //     RemoteMessage? message) {
    //   if (message != null) {
    //     print("💀 App launched from killed state via notification");
    //   }
    // });
    _init();
  }

  Future<void> _init() async {
    await _fetchUserName();
    await _fetchBalances();
    await _checkInitialFunds();
    await _loadAnalysis();
  }

  String formatAmount(num amount) {
    if (amount >= 10000000000)
      return '₹${(amount / 10000000000).toStringAsFixed(1)}L Cr'; // Lakh Crore
    if (amount >= 10000000)
      return '₹${(amount / 10000000).toStringAsFixed(1)}Cr'; // Crores
    if (amount >= 100000)
      return '₹${(amount / 100000).toStringAsFixed(1)}L'; // Lakhs
    if (amount >= 1000)
      return '₹${(amount / 1000).toStringAsFixed(1)}K'; // Thousands
    return '₹${amount.toStringAsFixed(0)}';
  }

  //-------------fetch bank/cash balance-------------------
  Future<void> _fetchBalances() async {
    final supa = Supabase.instance.client;
    final uid = supa.auth.currentUser!.id;

    final bal = await supa
        .from('funds_balances')
        .select('bank_balance, cash_balance')
        .eq('user_id', uid)
        .maybeSingle();

    if (mounted && bal != null) {
      setState(() {
        _bankBalance = (bal['bank_balance'] ?? 0) as num;
        _cashBalance = (bal['cash_balance'] ?? 0) as num;
      });
    }
  }

  //-------------------------------------------------

  // ───────── fetch username ─────────
  Future<void> _fetchUserName() async {
    final supa = Supabase.instance.client;
    final uid = supa.auth.currentUser?.id;
    if (uid == null) return setState(() => _loadingName = false);

    // try userMetadata first
    final metaName = supa.auth.currentUser?.userMetadata?['name'];
    if (metaName != null && metaName.toString().trim().isNotEmpty) {
      return setState(() {
        _userName = metaName;
        _loadingName = false;
      });
    }

    // fall back to profiles table
    final row = await supa
        .from('profiles')
        .select('full_name')
        .eq('id', uid)
        .maybeSingle();
    setState(() {
      _userName = row?['full_name'] ?? 'User';
      _loadingName = false;
    });
  }

  // ───────── initial funds check ─────────
  Future<void> _checkInitialFunds() async {
    final supa = Supabase.instance.client;
    final uid = supa.auth.currentUser?.id;
    if (uid == null) {
      setState(() {
        _checkingFunds = false;
        _loadingTotal = false;
      });
      return;
    }

    final tx = await supa
        .from('funds_transactions')
        .select('id')
        .eq('user_id', uid)
        .limit(1)
        .maybeSingle();
    final bal = await supa
        .from('funds_balances')
        .select('bank_balance,cash_balance')
        .eq('user_id', uid)
        .maybeSingle();

    final bank = (bal?['bank_balance'] ?? 0) as num;
    final cash = (bal?['cash_balance'] ?? 0) as num;

    setState(() {
      _totalFunds = bank + cash;
      _loadingTotal = false;
      _checkingFunds = false;
    });

    final needPopup = tx == null && bank == 0 && cash == 0;
    if (needPopup) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showFundsDialog());
    }
  }

  // ───────── show initial funds popup ─────────
  void _showFundsDialog() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final txt = dark ? Colors.white : Colors.black;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: dark ? Colors.grey[900] : Colors.white,
        title: Text('Set Your Initial Funds',
            style: TextStyle(color: txt, fontWeight: FontWeight.w600)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _bankController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Bank Balance'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cashController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Cash in Hand'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await _fetchBalances();
              Navigator.pop(context);
            },
            child: Text('Cancel', style: TextStyle(color: txt)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: txt,
              foregroundColor: dark ? Colors.black : Colors.white,
            ),
            onPressed: _saveInitialFunds,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveInitialFunds() async {
    final bank = num.tryParse(_bankController.text) ?? 0;
    final cash = num.tryParse(_cashController.text) ?? 0;
    final uid = Supabase.instance.client.auth.currentUser!.id;

    await Supabase.instance.client.from('funds_balances').upsert({
      'user_id': uid,
      'bank_balance': bank,
      'cash_balance': cash,
    });

    await _fetchBalances();

    setState(() {
      _totalFunds = bank + cash;
      _loadingTotal = false;
    });

    _bankController.clear();
    _cashController.clear();
    if (mounted) Navigator.pop(context);
  }

  // ───────── load analysis (credit / debit per period) ─────────
  Future<void> _loadAnalysis() async {
    final supa = Supabase.instance.client;
    final uid = supa.auth.currentUser!.id;

    // ── Pick start & end date based on selected period ──
    final now = DateTime.now();
    late DateTime start, end;
    if (_selectedPeriod == 0) {
      // ===== Weekly (Mon‑Sun, full days) =====
      final nowLocal = DateTime.now();
      // Monday of the current week at 00:00
      final thisMon = DateTime(
          nowLocal.year, nowLocal.month, nowLocal.day - (nowLocal.weekday - 1));

      // Apply offset (0 = current, 1 = previous, …)
      start = thisMon.subtract(Duration(days: 7 * _periodOffset));

      // End = Sun 23:59:59
      end = start
          .add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
    } else if (_selectedPeriod == 1) {
      final monthStart = DateTime(now.year, now.month);
      start = DateTime(monthStart.year, monthStart.month - _periodOffset);
      end = DateTime(start.year, start.month + 1)
          .subtract(const Duration(days: 1));
    } else {
      start = DateTime(now.year - _periodOffset, 1, 1);
      end = DateTime(start.year, 12, 31);
    }

    // ── 1. regular funds_transactions ──
    final tx = await supa
        .from('funds_transactions')
        .select('amount,type')
        .eq('user_id', uid)
        .gte('created_at', start.toIso8601String())
        .lte('created_at', end.toIso8601String());

    double credit = 0, debit = 0;
    for (var t in tx) {
      (t['type'] == 'credit') ? credit += t['amount'] : debit += t['amount'];
    }

    // ── 2. friend_loans (Split & Settle) ──
    final loans = await supa
        .from('friend_loans')
        .select('amount,direction')
        .eq('user_id', uid)
        .gte('created_at', start.toIso8601String())
        .lte('created_at', end.toIso8601String());

    for (var l in loans) {
      (l['direction'] == 'take') ? credit += l['amount'] : debit += l['amount'];
    }

    setState(() {
      _totalCredit = credit;
      _totalDebit = debit;
    });
  }

  // ───────── logout ─────────
  Future<void> _logout() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  // ─────────────────── UI ───────────────────
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textColor = dark ? Colors.white : Colors.black;

    final hour = DateTime.now().hour;
    final greet = hour < 12
        ? 'Good Morning'
        : hour < 17
            ? 'Good Afternoon'
            : hour < 21
                ? 'Good Evening'
                : 'Good Night';

    return Scaffold(
      backgroundColor: dark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        title: Text(greet,
            style: TextStyle(
                color: textColor, fontSize: 24, fontWeight: FontWeight.bold)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: GestureDetector(
              onTap: () {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ProfilePage()));
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: dark ? Colors.blueGrey : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _loadingTotal ? '...' : formatAmount(_totalFunds),
                  style: TextStyle(
                      color: dark ? Colors.white : Colors.black,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
      drawer: _buildDrawer(dark, textColor),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.indigoAccent.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Bank Balance',
                          style: TextStyle(fontSize: 12, color: Colors.grey)),
                      const SizedBox(height: 4),
                      Text(formatAmount(_bankBalance),
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.indigo)),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orangeAccent.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Cash Balance',
                          style: TextStyle(fontSize: 12, color: Colors.grey)),
                      const SizedBox(height: 4),
                      Text(formatAmount(_cashBalance),
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.deepOrange)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16.0, right: 16, top: 16,),
            child: Text(
              'Analysis',
              style: TextStyle(
                color: Theme.of(context).textTheme.bodyLarge!.color,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16.0, right: 16, top: 16,),
            child: _buildPeriodSelector(dark, textColor),
          ),
          const SizedBox(height: 12),
          _buildPeriodNavigator(textColor),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 8.0, right: 8, top: 16,),
            child: _buildAnalysisCard(dark),
          ),
        ],
      ),
    );
  }

  // ───────── Period selector (3 boxes) ─────────
  Widget _buildPeriodSelector(bool dark, Color label) {
    const labels = ['Weekly', 'Monthly', 'Yearly'];
    return Row(
      children: List.generate(3, (i) {
        final selected = i == _selectedPeriod;
        return Expanded(
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedPeriod = i;
                _periodOffset = 0;
              });
              _loadAnalysis();
            },
            child: Container(
              margin: const EdgeInsets.all(6),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: selected
                    ? (dark ? Colors.white : Colors.black)
                    : Colors.transparent,
                border: Border.all(color: label),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  labels[i],
                  style: TextStyle(
                    color:
                        selected ? (dark ? Colors.black : Colors.white) : label,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // ───────── Period navigator (prev / next) ─────────
  Widget _buildPeriodNavigator(Color label) {
    const names = ['Week', 'Month', 'Year'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          color: label,
          onPressed: () {
            setState(() => _periodOffset++);
            _loadAnalysis();
          },
        ),
        Text(
          _periodOffset == 0
              ? 'Current ${names[_selectedPeriod]}'
              : '${names[_selectedPeriod]} -$_periodOffset',
          style: TextStyle(color: label, fontWeight: FontWeight.w600),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          color: label,
          onPressed: _periodOffset == 0
              ? null
              : () {
                  setState(() => _periodOffset--);
                  _loadAnalysis();
                },
        ),
      ],
    );
  }

  // ───────── Analysis card ─────────
  Widget _buildAnalysisCard(bool dark) {
    final net = _totalCredit - _totalDebit;
    return Card(
      color: dark ? Colors.grey[850] : Colors.grey[200],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Total Credit: ₹${_totalCredit.toStringAsFixed(2)}',
                style: const TextStyle(
                    color: Colors.green, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Total Debit:  ₹${_totalDebit.toStringAsFixed(2)}',
                style: const TextStyle(
                    color: Colors.red, fontWeight: FontWeight.bold)),
            const Divider(height: 24),
            Text('Net: ₹${net.toStringAsFixed(2)}',
                style: TextStyle(
                    color: net >= 0 ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  // ───────── Drawer ─────────
  Widget _buildDrawer(bool dark, Color txt) {
    return Drawer(
      backgroundColor: dark ? Colors.grey[900] : Colors.white,
      child: Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
                color: dark ? Colors.grey[850] : Colors.grey[200]),
            child: Align(
              alignment: Alignment.center,
              child: Text('F U N D S',
                  style: TextStyle(
                      color: txt, fontSize: 34, fontWeight: FontWeight.w600)),
            ),
          ),
          ListTile(
            leading: Icon(Icons.dashboard, color: txt),
            title: Text('Dashboard', style: TextStyle(color: txt)),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: Icon(Icons.person, color: txt),
            title: Text('Profile', style: TextStyle(color: txt)),
            onTap: () async {
              Navigator.pop(context);
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ProfilePage()));
              _fetchBalances();
              _checkInitialFunds();
              _loadAnalysis();
            },
          ),
          ListTile(
            leading: Icon(Icons.account_balance_wallet, color: txt),
            title: Text('Manage Funds', style: TextStyle(color: txt)),
            onTap: () async {
              Navigator.pop(context);
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ManageFundsPage()));
              _fetchBalances();
              _checkInitialFunds();
              _loadAnalysis();
            },
          ),
          ListTile(
            leading: Icon(Icons.history, color: txt),
            title: Text('Transactions', style: TextStyle(color: txt)),
            onTap: () async {
              Navigator.pop(context);
              await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const TransactionHistoryPage()));
              _fetchBalances();
              _checkInitialFunds();
              _loadAnalysis();
            },
          ),
          ListTile(
            leading: Icon(Icons.call_split, color: txt),
            title: Text('Split & Share', style: TextStyle(color: txt)),
            onTap: () async {
              Navigator.pop(context);
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AddFriendLoanPage()));
              _fetchBalances();
              _checkInitialFunds();
              _loadAnalysis();
            },
          ),
          ListTile(
            leading: Icon(Icons.view_agenda, color: txt),
            title: Text('View Splits', style: TextStyle(color: txt)),
            onTap: () async {
              Navigator.pop(context);
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const FriendLoansPage()));
              _fetchBalances();
              _checkInitialFunds();
              _loadAnalysis();
            },
          ),
          const Spacer(),
          // Row(
          //   children: [
          //     Padding(
          //       padding: const EdgeInsets.only(left: 15),
          //       child: Text(
          //         'Miscellaneous',
          //         style: TextStyle(
          //           fontSize: 13,
          //           color: Colors.grey,
          //           fontWeight: FontWeight.w600,
          //           letterSpacing: 0.5,
          //         ),
          //       ),
          //     ),
          //     SizedBox(width: 8), // optional spacing between text and line
          //     Expanded(
          //       child: Container(
          //         height: 1,
          //         color: Colors.grey,
          //       ),
          //     ),
          //   ],
          // ),
          ListTile(
            leading: Icon(Icons.password, color: txt),
            title: Text('Passwords', style: TextStyle(color: txt)),
            onTap: () async {
              Navigator.pop(context);
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const PasswordsPage()));
              _fetchBalances();
              _checkInitialFunds();
              _loadAnalysis();
            },
          ),
          ListTile(
            leading: Icon(Icons.calculate, color: txt),
            title: Text('Calculator', style: TextStyle(color: txt)),
            onTap: () async {
              Navigator.pop(context);
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const CalculatorPage()));
              _checkInitialFunds();
              _loadAnalysis();
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12),
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: dark ? Colors.white : Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12), // rounded corners
                ),
                padding:
                    const EdgeInsets.symmetric(vertical: 8), // button height
              ),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Confirm Logout'),
                    content: const Text('Are you sure you want to log out?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Logout'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) _logout();
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.logout,
                    color: dark ? Colors.black : Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Logout',
                    style: TextStyle(
                      color: dark ? Colors.black : Colors.white,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────── dispose ─────────
  @override
  void dispose() {
    _bankController.dispose();
    _cashController.dispose();
    super.dispose();
  }
}
