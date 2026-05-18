import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FriendLoansPage extends StatefulWidget {
  const FriendLoansPage({Key? key}) : super(key: key);

  @override
  State<FriendLoansPage> createState() => _FriendLoansPageState();
}

class _FriendLoansPageState extends State<FriendLoansPage> {
  bool _loading = true;
  List<dynamic> _loans = [];

  @override
  void initState() {
    super.initState();
    _loadData();
    checkFirstTime();
  }

  //----------------------------------guide--------------------------------------//
  void checkFirstTime() async {
    final prefs = await SharedPreferences.getInstance();
    bool seen = prefs.getBool('seen_delete_guide_loan') ?? false;

    if (!seen) {
      Future.delayed(Duration(milliseconds: 500), () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Tip: Hold item to settle")),
        );
      });

      prefs.setBool('seen_delete_guide_loan', true);
    }
  }

  Future<void> _loadData() async {
    final uid = Supabase.instance.client.auth.currentUser!.id;
    final data = await Supabase.instance.client
        .from('friend_loans')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false);

    setState(() {
      _loans = data;
      _loading = false;
    });
  }

  Future<void> _settleLoan(String id) async {
    await Supabase.instance.client
        .from('friend_loans')
        .delete()
        .eq('id', id);
    _loadData();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Settled ✔')));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final txt  = dark ? Colors.white : Colors.black;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Split & Settle'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
        itemCount: _loans.length,
        itemBuilder: (_, i) {
          final l = _loans[i];
          final isGive  = l['direction'] == 'give';
          final friend  = l['counterparty'] ?? '';
          final amount  = l['amount'];
          final mode    = l['mode'];
          final purpose = l['purpose'] ?? '';
          final tags    = (l['tags'] as List?) ?? [];
          final note    = l['note'] ?? '';
          return GestureDetector(
            onLongPress: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Confirm Settle'),
                  content: const Text('Mark this entry as settled?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Settle'),
                    ),
                  ],
                ),
              );
              if (ok == true) _settleLoan(l['id']);
            },
            child: Card(
              color: dark ? Colors.grey[900] : Colors.grey[100],
              margin:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // First row (direction & amount)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isGive ? 'Gave to $friend' : 'Borrowed from $friend',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isGive ? Colors.green : Colors.red,
                          ),
                        ),
                        Text(
                          '₹$amount',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isGive ? Colors.green : Colors.red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('Mode: $mode', style: TextStyle(color: txt)),
                    if (purpose.isNotEmpty)
                      Text('Purpose: $purpose', style: TextStyle(color: txt)),
                    if (tags.isNotEmpty) Wrap(
                      spacing: 6,
                      children: tags.map<Widget>((t) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: dark ? Colors.blueGrey : Colors.grey.shade300,
                        ),
                        child: Text(
                          t,
                          style: TextStyle(
                            fontSize: 12,
                            color: dark ? Colors.white : Colors.black,
                          ),
                        ),
                      )).toList(),
                    ),
                    if (note.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text('Note: $note', style: TextStyle(color: txt)),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}





