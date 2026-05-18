import 'package:flutter/material.dart';
import '../main.dart' show notificationsPlugin, themeNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'login_user.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({Key? key}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // ── user data ──
  String _name = '…';
  String _email = '…';
  num _total = 0;
  num _bank = 0;
  num _cash = 0;

  // ── local toggles ──
  bool _darkMode = false;
  bool _notifications = true;
  bool _parentalControl = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadLocalPrefs();
  }

  // ─────────  user & funds from Supabase  ─────────
  Future<void> _loadProfile() async {
    final supa = Supabase.instance.client;
    final u = supa.auth.currentUser!;
    final uid = u.id;

    // 1️⃣ fetch full_name from profiles table
    final row = await supa
        .from('profiles')
        .select('full_name')
        .eq('id', uid)
        .maybeSingle();
    final fullName = row?['full_name']?.toString().trim();

    // 2️⃣ fetch balances
    final bal = await supa
        .from('funds_balances')
        .select('bank_balance,cash_balance')
        .eq('user_id', uid)
        .maybeSingle();

    setState(() {
      if (!mounted) return;
      _name = (fullName != null && fullName.isNotEmpty)
          ? fullName
          : (u.userMetadata?['name'] ?? 'User').toString();
      _email = u.email ?? 'unknown';
      _bank = (bal?['bank_balance'] ?? 0) as num;
      _cash = (bal?['cash_balance'] ?? 0) as num;
      _total = _bank + _cash;
    });
  }

  // ─────────  load / save local prefs  ─────────
  Future<void> _loadLocalPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _darkMode = prefs.getBool('darkMode') ?? false;
      _notifications = prefs.getBool('notifications') ?? true;
      _parentalControl = prefs.getBool('parentalControl') ?? false;
    });
  }

  Future<void> _savePref(String key, bool val) async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setBool(key, val);
  }

  // ── Dialog UI ──
  void _showChangePasswordDialog() {
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      showDialog(
        context: context,
        builder: (_) => AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: StatefulBuilder(
            builder: (ctx, setStateDlg) => AlertDialog(
              scrollable: true,
              title: const Text('Change Password'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: curCtrl,
                      obscureText: true,
                      decoration:
                          const InputDecoration(labelText: 'Current Password'),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: newCtrl,
                      obscureText: true,
                      decoration:
                          const InputDecoration(labelText: 'New Password'),
                      validator: (v) =>
                          (v == null || v.length < 8) ? 'Min 8 chars' : null,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: confCtrl,
                      obscureText: true,
                      decoration:
                          const InputDecoration(labelText: 'Confirm New'),
                      validator: (v) =>
                          v != newCtrl.text ? 'Passwords don\'t match' : null,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setStateDlg(() => saving = true);
                          final ok = await _changePassword(
                              curCtrl.text.trim(), newCtrl.text.trim());
                          setStateDlg(() => saving = false);
                          if (ok && mounted) Navigator.pop(ctx);
                        },
                  child: saving
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : const Text('Save'),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

// ── Supabase password update ──
  Future<bool> _changePassword(String oldPwd, String newPwd) async {
    final supa = Supabase.instance.client;
    final email = supa.auth.currentUser!.email!;

    try {
      // Re‑authenticate to verify current password
      final res = await supa.auth.signInWithPassword(
        email: email,
        password: oldPwd,
      );
      if (res.session == null) throw AuthException('Wrong current password');

      // Update to new password
      await supa.auth.updateUser(UserAttributes(password: newPwd));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated ✔')),
        );
      }
      return true;
    } on AuthException catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
      return false;
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
      return false;
    }
  }

  // ── PIN change dialog ──
  void _showChangePinDialog() {
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Change PIN'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: curCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Current PIN'),
                  validator: (v) =>
                      (v == null || v.length != 4) ? 'Enter 4‑digit PIN' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: newCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New PIN'),
                  validator: (v) =>
                      (v == null || v.length != 4) ? 'Enter 4 digits' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: confCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirm PIN'),
                  validator: (v) => v != newCtrl.text ? 'Mismatch' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setStateDlg(() => saving = true);
                      final ok = await _changePin(
                          curCtrl.text.trim(), newCtrl.text.trim());
                      setStateDlg(() => saving = false);
                      if (ok && mounted) Navigator.pop(ctx);
                    },
              child: saving
                  ? const CircularProgressIndicator(strokeWidth: 2)
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

// ── Supabase update ──
  Future<bool> _changePin(String oldPin, String newPin) async {
    final supa = Supabase.instance.client;
    final uid = supa.auth.currentUser!.id;

    final prof =
        await supa.from('profiles').select('pin').eq('id', uid).maybeSingle();

    if (prof == null || prof['pin'] != oldPin) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Incorrect current PIN')));
      return false;
    }

    await supa.from('profiles').update({'pin': newPin}).eq('id', uid);

    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('PIN updated ✔')));
    return true;
  }

  //guide to settings----------------

  void _showOpenSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Permission needed'),
        content: Text(
            'Notification permission is permanently denied. Please enable it from app settings.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              openAppSettings(); // from permission_handler package
              Navigator.pop(context);
            },
            child: Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _showDeleteAccountDialog() {
    final pinController = TextEditingController();
    bool verifying = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: const Text('Delete Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter your 4-digit PIN to confirm.'),
              const SizedBox(height: 8),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: const InputDecoration(labelText: 'PIN'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: verifying
                  ? null
                  : () async {
                      setStateDlg(() => verifying = true);
                      final success =
                          await _verifyAndDelete(pinController.text.trim());
                      setStateDlg(() => verifying = false);
                      if (success && mounted) Navigator.pop(ctx);
                    },
              child: verifying
                  ? const CircularProgressIndicator(strokeWidth: 2)
                  : const Text('Proceed'),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _verifyAndDelete(String enteredPin) async {
    final supa = Supabase.instance.client;
    final user = supa.auth.currentUser!;
    final uid = user.id;

    final profile =
        await supa.from('profiles').select('pin').eq('id', uid).maybeSingle();

    if (profile == null || profile['pin'] != enteredPin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Incorrect PIN')),
      );
      return false;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Are you sure?'),
        content: const Text('This will delete all your account data.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes, delete')),
        ],
      ),
    );

    if (confirmed != true) return false;

    try {
      // Optional: delete user-related tables here before deleting user
      await supa.from('funds_balances').delete().eq('user_id', uid);
      await supa.from('funds_transactions').delete().eq('user_id', uid);
      await supa.from('user_devices').delete().eq('user_id', uid);
      await supa.from('friend_loans').delete().eq('user_id', uid);

      // 🧠 Navigate to LoginPage BEFORE signOut
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginPage()),
              (route) => false,
        );
      }

      // THEN sign out
      await supa.auth.signOut();

      return true;
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting account: $e')),
      );
      print(e);
      return false;
    }
  }

  // ───────── UI ─────────
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final txt = dark ? Colors.white : Colors.black;

    Widget box(String label, String value) => Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: dark ? Colors.grey[850] : Colors.grey[200],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(color: txt.withOpacity(.7), fontSize: 12)),
              const SizedBox(height: 4),
              Text(value,
                  style: TextStyle(
                      color: txt, fontSize: 16, fontWeight: FontWeight.w600))
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text('Profile', style: TextStyle(color: txt)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: txt),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              box('Name', _name),
              box('Email', _email),
              box('Bank Balance', '₹$_bank'),
              box('Cash Balance', '₹$_cash'),
              box('Total Funds', '₹$_total'),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.bottomLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.password),
                      title: const Text('Change Password'),
                      onTap: _showChangePasswordDialog,
                    ),

                    ListTile(
                      leading: const Icon(Icons.pin),
                      title: const Text('Change PIN'),
                      onTap: _showChangePinDialog,
                    ),

                    // SwitchListTile(
                    //   title: const Text('Parental Control'),
                    //   value: _parentalControl,
                    //   onChanged: (v) {
                    //     setState(() => _parentalControl = v);
                    //     _savePref('parentalControl', v);
                    //   },
                    // ),
                    SwitchListTile(
                      title: const Text('Dark Mode'),
                      value: _darkMode,
                      onChanged: (v) async {
                        setState(() => _darkMode = v);
                        await _savePref('darkMode', v); // keep local
                        themeNotifier.value = v // 🔥 flips app theme
                            ? ThemeMode.dark
                            : ThemeMode.light;
                      },
                    ),
                    SwitchListTile(
                      title: const Text('Notifications'),
                      value: _notifications,
                      onChanged: (v) async {
                        if (v) {
                          var status = await Permission.notification.status;
                          if (status.isDenied) {
                            var result =
                                await Permission.notification.request();
                            if (!result.isGranted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content:
                                        Text('Notification permission denied')),
                              );
                              return;
                            }
                          } else if (status.isPermanentlyDenied) {
                            _showOpenSettingsDialog();
                            return;
                          }
                        }

                        setState(() => _notifications = v);
                        _savePref('notifications', v);
                      },
                    ),
                    ListTile(
                      leading:
                          const Icon(Icons.delete_forever, color: Colors.red),
                      title: const Text('Delete Data',
                          style: TextStyle(color: Colors.red)),
                      onTap: _showDeleteAccountDialog,
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
