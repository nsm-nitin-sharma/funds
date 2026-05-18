  import 'package:flutter/material.dart';
  import 'package:encrypt/encrypt.dart' as encrypt;
  import 'package:supabase_flutter/supabase_flutter.dart';
  import 'dart:convert';

import 'encryption_helper.dart';

  class PasswordsPage extends StatefulWidget {
    const PasswordsPage({super.key});

    @override
    State<PasswordsPage> createState() => _PasswordsPageState();
  }

  class _PasswordsPageState extends State<PasswordsPage> {
    final SupabaseClient supabase = Supabase.instance.client;
    List<Map<String, dynamic>> passwords = [];
    bool isLoading = true;
    @override
    void initState() {
      super.initState();
      fetchPasswords();
    }

    String encryptText(String text) {
      return EncryptionHelper.encryptText(text);
    }

    String decryptText(String base64Text) {
      return EncryptionHelper.decryptText(base64Text);
    }


    Future<void> fetchPasswords() async {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;

      final response = await supabase
          .from('passwords')
          .select()
          .eq('user_id', userId)
          .order('created_at');

      setState(() {
        passwords = List<Map<String, dynamic>>.from(response);
        isLoading = false;
      });
    }

    Future<void> addOrEditPassword({Map<String, dynamic>? existing}) async {
      final platformController = TextEditingController(text: existing?['platform']);
      final passwordController = TextEditingController(
          text: existing != null ? decryptText(existing['password']) : '');

      final isEditing = existing != null;

      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(isEditing ? 'Edit Password' : 'Add Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: platformController,
                decoration: const InputDecoration(labelText: 'Platform'),
              ),
              TextField(
                controller: passwordController,
                decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final userId = supabase.auth.currentUser?.id;
                if (userId == null) return;

                final encryptedPassword = encryptText(passwordController.text);

                if (isEditing) {
                  await supabase.from('passwords').update({
                    'platform': platformController.text,
                    'password': encryptedPassword,
                  }).eq('id', existing!['id']);
                } else {
                  await supabase.from('passwords').insert({
                    'user_id': userId,
                    'platform': platformController.text,
                    'password': encryptedPassword,
                  });
                }

                Navigator.pop(context);
                fetchPasswords();
              },
              child: Text(isEditing ? 'Update' : 'Save'),
            ),
          ],
        ),
      );
    }

    Future<void> confirmDelete(Map<String, dynamic> passwordItem) async {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete Password?'),
          content: Text('Are you sure you want to delete "${passwordItem['platform']}"?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes')),
          ],
        ),
      );

      if (confirm == true) {
        await supabase.from('passwords').delete().eq('id', passwordItem['id']);
        fetchPasswords();
      }
    }

    @override
    Widget build(BuildContext context) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('My Passwords'),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => addOrEditPassword(),
          child: const Icon(Icons.add),
        ),
        body: isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView.builder(
          itemCount: passwords.length,
          itemBuilder: (context, index) {
            final item = passwords[index];
            return GestureDetector(
              onLongPress: () async {
                showModalBottomSheet(
                  context: context,
                  builder: (_) => Wrap(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.edit),
                        title: const Text('Edit'),
                        onTap: () {
                          Navigator.pop(context);
                          addOrEditPassword(existing: item);
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.delete),
                        title: const Text('Delete'),
                        onTap: () {
                          Navigator.pop(context);
                          confirmDelete(item);
                        },
                      ),
                    ],
                  ),
                );
              },
              child: ListTile(
                leading: const Icon(Icons.vpn_key),
                title: Text(item['platform']),
                subtitle: Text(decryptText(item['password'])),
              ),
            );
          },
        ),
      );
    }
  }
