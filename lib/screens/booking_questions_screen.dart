import 'dart:convert';

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../network/api_client.dart';

class _QuestionDraft {
  String? id;
  String label;
  String type;
  bool required;
  String optionsText;
  Set<int> serviceIds;

  _QuestionDraft({
    this.id,
    this.label = '',
    this.type = 'SHORT_TEXT',
    this.required = false,
    this.optionsText = '',
    Set<int>? serviceIds,
  }) : serviceIds = serviceIds ?? {};

  factory _QuestionDraft.fromJson(Map<String, dynamic> data) {
    return _QuestionDraft(
      id: data['id'] as String,
      label: data['label'] as String,
      type: data['type'] as String,
      required: data['required'] == true,
      optionsText: (data['options'] as List).join('\n'),
      serviceIds: (data['serviceIds'] as List).map((v) => (v as num).toInt()).toSet(),
    );
  }

  bool get isChoice => type == 'SINGLE_CHOICE' || type == 'MULTI_CHOICE';

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label.trim(),
    'type': type,
    'required': required,
    'options': isChoice ? optionsText.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList() : <String>[],
    'serviceIds': serviceIds.toList(),
  };
}

class BookingQuestionsScreen extends StatefulWidget {
  const BookingQuestionsScreen({super.key});

  @override
  State<BookingQuestionsScreen> createState() => _BookingQuestionsScreenState();
}

class _BookingQuestionsScreenState extends State<BookingQuestionsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _questions = <_QuestionDraft>[];
  final _services = <int, String>{};
  bool _loading = true;
  bool _saving = false;
  bool _enabled = false;
  bool _loaded = false;
  String? _error;
  int _version = 0;

  static const _types = {
    'SHORT_TEXT': 'Short text',
    'LONG_TEXT': 'Long text',
    'SINGLE_CHOICE': 'One choice',
    'MULTI_CHOICE': 'Multiple choices',
    'YES_NO': 'Yes or no',
  };

  Uri get _endpoint => Uri.parse('${ApiConfig.baseUrl}/api/business/booking-questions');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final response = await ApiClient.get(_endpoint);
      if (response.statusCode != 200) {
        throw Exception('Could not load booking questions. Please try again.');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final drafts = (data['questions'] as List).map((q) =>
          _QuestionDraft.fromJson(Map<String, dynamic>.from(q as Map))).toList();
      final services = <int, String>{};
      for (final entry in data['services'] as List) {
        services[int.parse(entry['id'].toString())] = entry['name'].toString();
      }
      if (!mounted) return;
      setState(() {
        _enabled = data['enabled'] == true;
        _version = (data['version'] as num).toInt();
        _questions..clear()..addAll(drafts);
        _services..clear()..addAll(services);
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load booking questions. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_enabled || _saving || !(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() { _saving = true; _error = null; });
    try {
      final response = await ApiClient.put(_endpoint, body: jsonEncode({
        'version': _version,
        'questions': _questions.map((q) => q.toJson()).toList(),
      }));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() => _error = data['message']?.toString() ?? 'Could not save booking questions.');
        return;
      }
      final drafts = (data['questions'] as List).map((q) =>
          _QuestionDraft.fromJson(Map<String, dynamic>.from(q as Map))).toList();
      setState(() {
        _version = (data['version'] as num).toInt();
        _questions..clear()..addAll(drafts);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Booking questions saved.')));
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save. Check your connection, then reload before trying again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chooseServices(_QuestionDraft q) async {
    final selected = Set<int>.from(q.serviceIds);
    final result = await showDialog<Set<int>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Apply to services'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CheckboxListTile(
                  title: const Text('All services'),
                  value: selected.isEmpty,
                  onChanged: (_) => refresh(selected.clear),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                ..._services.entries.map((entry) => CheckboxListTile(
                  title: Text(entry.value),
                  value: selected.contains(entry.key),
                  onChanged: (checked) => refresh(() {
                    if (checked == true) {
                      selected.add(entry.key);
                    } else {
                      selected.remove(entry.key);
                    }
                  }),
                  controlAffinity: ListTileControlAffinity.leading,
                )),
              ],
            )),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, selected), child: const Text('Apply')),
          ],
        ),
      ),
    );
    if (result != null && mounted) setState(() => q.serviceIds = result);
  }

  Future<void> _reload() async {
    if (_enabled && _loaded) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Reload questions?'),
          content: const Text('Unsaved edits will be discarded.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reload')),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await _load();
  }

  Widget _questionCard(_QuestionDraft q, int index) {
    return Card(
      key: ObjectKey(q),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE8ECEA)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('Question ${index + 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
            IconButton(tooltip: 'Move up', onPressed: _saving || index == 0 ? null : () => setState(() {
              _questions.removeAt(index); _questions.insert(index - 1, q);
            }), icon: const Icon(Icons.arrow_upward)),
            IconButton(tooltip: 'Move down', onPressed: _saving || index == _questions.length - 1 ? null : () => setState(() {
              _questions.removeAt(index); _questions.insert(index + 1, q);
            }), icon: const Icon(Icons.arrow_downward)),
            IconButton(tooltip: 'Remove question', onPressed: _saving ? null : () => setState(() => _questions.remove(q)), icon: const Icon(Icons.delete_outline)),
          ]),
          TextFormField(
            initialValue: q.label,
            enabled: !_saving,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Question'),
            onChanged: (v) => q.label = v,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your question' : null,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: q.type,
            decoration: const InputDecoration(labelText: 'Answer type'),
            items: _types.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
            onChanged: _saving ? null : (value) {
              if (value != null) setState(() => q.type = value);
            },
          ),
          if (q.isChoice) ...[
            const SizedBox(height: 12),
            TextFormField(
              initialValue: q.optionsText,
              enabled: !_saving,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Answer choices', helperText: 'Enter 2–10 choices, one per line'),
              onChanged: (v) => q.optionsText = v,
              validator: (value) {
                final options = (value ?? '').split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
                if (options.length < 2 || options.length > 10 || options.any((s) => s.length > 100)) return 'Use 2–10 choices, up to 100 characters each';
                if (options.map((s) => s.toLowerCase()).toSet().length != options.length) return 'Choices must be different';
                return null;
              },
            ),
          ],
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Required answer'),
            value: q.required,
            onChanged: _saving ? null : (v) => setState(() => q.required = v),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.design_services_outlined),
            onPressed: _saving ? null : () => _chooseServices(q),
            label: Text(q.serviceIds.isEmpty ? 'All services' : '${q.serviceIds.length} selected services'),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F8),
      appBar: AppBar(
        title: const Text('Booking questions'),
        actions: [IconButton(tooltip: 'Reload', onPressed: _loading || _saving ? null : _reload, icon: const Icon(Icons.refresh))],
      ),
      body: _loading ? const Center(child: CircularProgressIndicator()) : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            if (!_loaded) FilledButton(onPressed: _load, child: const Text('Try again'))
            else if (!_enabled) const Text('Custom booking questions are not enabled for your business. Contact Tanzeem to activate them.')
            else ...[
              const Text('Ask customers for preferences before an online appointment. Answers will appear in its appointment details.'),
              const SizedBox(height: 16),
              if (_questions.isEmpty) const Padding(padding: EdgeInsets.only(bottom: 16), child: Text('No questions yet. Your existing booking form is unchanged.')),
              ...List.generate(_questions.length, (i) => _questionCard(_questions[i], i)),
              OutlinedButton.icon(
                onPressed: _saving || _questions.length >= 20 ? null : () => setState(() => _questions.add(_QuestionDraft())),
                icon: const Icon(Icons.add),
                label: const Text('Add question'),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save questions')),
            ],
          ],
        ),
      ),
    );
  }
}
