import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/api_config.dart';
import '../network/api_client.dart';

class ReceptionistsScreen extends StatefulWidget {
  const ReceptionistsScreen({super.key});

  @override
  State<ReceptionistsScreen> createState() => _ReceptionistsScreenState();
}

class _ReceptionistsScreenState extends State<ReceptionistsScreen> {
  static const green = Color(0xFF0B5F4A);
  static const background = Color(0xFFF7F9F8);
  final url = '${ApiConfig.baseUrl}/api/receptionists';
  Map<String, dynamic>? data;
  String? error;
  bool saving = false;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (!mounted) return;
    setState(() { loading = true; error = null; });
    try {
      final response = await ApiClient.get(Uri.parse(url));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(body['message'] ?? 'Could not load accounts');
      if (mounted) setState(() => data = body);
    } catch (e) {
      if (mounted) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> showCredentials(Map<String, dynamic> result) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Temporary login'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Share these credentials securely. The password will not be shown again.'),
          const SizedBox(height: 12),
          SelectableText(result['email'].toString()),
          const SizedBox(height: 6),
          SelectableText(result['temporaryPassword'].toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        actions: [
          TextButton(onPressed: () async {
            await Clipboard.setData(ClipboardData(text: "${result['email']}\n${result['temporaryPassword']}"));
            if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Credentials copied')));
          }, child: const Text('Copy')),
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Done')),
        ],
      ),
    );
  }

  Future<void> mutate(Map<String, dynamic> payload, {int? id}) async {
    if (saving) return;
    setState(() { saving = true; error = null; });
    try {
      final response = id == null
          ? await ApiClient.post(Uri.parse(url), body: jsonEncode(payload))
          : await ApiClient.patch(Uri.parse('$url/$id'), body: jsonEncode(payload));
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(result['message'] ?? 'Request failed');
      }
      if (!mounted) return;
      if (result['temporaryPassword'] != null) await showCredentials(result);
      await load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> create() async {
    final form = GlobalKey<FormState>();
    final values = <String, String>{};
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add receptionist'),
        content: SingleChildScrollView(
          child: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final field in const [
              ('firstName', 'First name', true, 100),
              ('lastName', 'Last name', false, 100),
              ('email', 'Login email', true, 150),
              ('phone', 'Phone (optional)', false, 30),
            ])
              TextFormField(
                decoration: InputDecoration(labelText: field.$2),
                maxLength: field.$4,
                keyboardType: field.$1 == 'email' ? TextInputType.emailAddress : (field.$1 == 'phone' ? TextInputType.phone : TextInputType.text),
                validator: (value) {
                  if (field.$3 && (value ?? '').trim().isEmpty) return 'Required';
                  if (field.$1 == 'email' && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch((value ?? '').trim())) return 'Enter a valid email';
                  return null;
                },
                onSaved: (value) => values[field.$1] = (value ?? '').trim(),
              ),
          ])),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            if (!form.currentState!.validate()) return;
            form.currentState!.save();
            Navigator.pop(dialogContext, Map<String, dynamic>.from(values));
          }, child: const Text('Create')),
        ],
      ),
    );
    if (result != null && mounted) await mutate(result);
  }

  Future<void> change(Map<String, dynamic> account, String action) async {
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(action == 'RESET_PASSWORD' ? 'Reset password?' : action == 'DEACTIVATE' ? 'Deactivate account?' : 'Reactivate account?'),
      content: Text(action == 'ACTIVATE' ? 'Restore scheduling access for ${account['email']}?' : 'Existing sessions for ${account['email']} will be revoked.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Confirm')),
      ],
    ));
    if (confirmed == true && mounted) await mutate({'action': action}, id: (account['id'] as num).toInt());
  }

  @override
  Widget build(BuildContext context) {
    final remaining = (data?['remaining'] as num?)?.toInt() ?? 0;
    final accounts = (data?['accounts'] as List?) ?? [];
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(title: const Text('Receptionists')),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Receptionists manage your appointments and customers without access to finances or business settings.'),
            const SizedBox(height: 16),
            if (data != null) ...[
              Text("${data!['active']} / ${data!['limit']} active accounts", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: green)),
              Text('$remaining accounts available'),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: saving || loading || remaining == 0 ? null : create,
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Add receptionist'),
              ),
              if (remaining == 0) const Text('Contact Tanzeem to increase your receptionist allowance.'),
              const SizedBox(height: 16),
              for (final raw in accounts) ...[
                Builder(builder: (context) {
                  final account = Map<String, dynamic>.from(raw as Map);
                  final isActive = account['is_active'] == 1 || account['is_active'] == true;
                  return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text("${account['first_name']} ${account['last_name'] ?? ''}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    Text(account['email'].toString()),
                    Text(isActive ? 'Active' : 'Inactive'),
                    Wrap(spacing: 8, children: [
                      if (isActive) TextButton(onPressed: saving || loading ? null : () => change(account, 'RESET_PASSWORD'), child: const Text('Reset password')),
                      TextButton(onPressed: saving || loading || (!isActive && remaining == 0) ? null : () => change(account, isActive ? 'DEACTIVATE' : 'ACTIVATE'), child: Text(isActive ? 'Deactivate' : 'Reactivate')),
                    ]),
                  ])));
                }),
              ],
              if (accounts.isEmpty) const Text('No receptionist accounts yet.'),
            ],
            if (loading || saving) const LinearProgressIndicator(),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              TextButton(onPressed: saving || loading ? null : load, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
  }
}
