import 'dart:convert';

import 'package:flutter/material.dart';

import '../auth/auth_session.dart';
import '../config/api_config.dart';
import '../models/event.dart';
import '../network/api_client.dart';

class AddEventRegistrationScreen extends StatefulWidget {
  final Event event;

  const AddEventRegistrationScreen({super.key, required this.event});

  @override
  State<AddEventRegistrationScreen> createState() =>
      _AddEventRegistrationScreenState();
}

class _AddEventRegistrationScreenState
    extends State<AddEventRegistrationScreen> {
  static const Color tanzeemGreen = Color(0xFF0B5F4A);
  static const Color tanzeemBackground = Color(0xFFF7F9F8);
  static const Color tanzeemText = Color(0xFF18221F);
  static const Color tanzeemMuted = Color(0xFF6F7D77);

  final participantCountController = TextEditingController(text: '1');

  final notesController = TextEditingController();

  int? selectedCustomerId;
  bool isSaving = false;

  final List<Map<String, dynamic>> customers = [];

  bool isLoadingCustomers = true;

  @override
  void initState() {
    super.initState();
    loadCustomers();
  }

  Future<void> loadCustomers() async {
    try {
      final response = await ApiClient.get(
        Uri.parse('${ApiConfig.baseUrl}/api/customers'),
        headers: {'Authorization': 'Bearer ${AuthSession.token}'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);

        if (!mounted) return;

        setState(() {
          customers.clear();
          customers.addAll(data.cast<Map<String, dynamic>>());
        });
      } else {
        throw Exception('Failed to load customers');
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Failed to load customers')));
    } finally {
      if (mounted) {
        setState(() {
          isLoadingCustomers = false;
        });
      }
    }
  }

  Future<void> saveRegistration() async {
    final participantCount = int.tryParse(
      participantCountController.text.trim(),
    );

    if (selectedCustomerId == null ||
        participantCount == null ||
        participantCount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Select a customer and enter a valid participant count',
          ),
        ),
      );

      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final response = await ApiClient.post(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/events/${widget.event.id}/registrations',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AuthSession.token}',
        },
        body: jsonEncode({
          'customerId': selectedCustomerId,
          'participantCount': participantCount,
          'notes': notesController.text.trim().isEmpty
              ? null
              : notesController.text.trim(),
        }),
      );

      if (response.statusCode == 201) {
        if (!mounted) return;

        Navigator.pop(context, true);
      } else {
        String message = 'Failed to create registration';

        try {
          final data = jsonDecode(response.body);

          message = data['message']?.toString() ?? message;
        } catch (_) {}

        if (!mounted) return;

        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      print(error);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not connect to the server')),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  InputDecoration decoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      labelStyle: const TextStyle(color: tanzeemMuted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE8ECEA)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE8ECEA)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: tanzeemGreen),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: tanzeemBackground,

      appBar: AppBar(
        backgroundColor: tanzeemBackground,
        surfaceTintColor: tanzeemBackground,
        elevation: 0,
        title: const Text(
          'Add Registration',
          style: TextStyle(color: tanzeemText, fontWeight: FontWeight.w700),
        ),
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),

        children: [
          Text(
            widget.event.name,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: tanzeemText,
            ),
          ),

          const SizedBox(height: 20),

          DropdownButtonFormField<int>(
            value: selectedCustomerId,
            isExpanded: true,
            decoration: decoration(
              isLoadingCustomers ? 'Loading customers...' : 'Customer',
            ),
            items: customers.map((customer) {
              final firstName = customer['first_name'] ?? '';
              final lastName = customer['last_name'] ?? '';
              final phone = customer['phone']?.toString() ?? '';

              final fullName = '$firstName $lastName'.trim();

              return DropdownMenuItem<int>(
                value: customer['id'],
                child: Text(
                  phone.isEmpty ? fullName : '$fullName - $phone',
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: isLoadingCustomers
                ? null
                : (value) {
                    setState(() {
                      selectedCustomerId = value;
                    });
                  },
          ),

          const SizedBox(height: 14),

          TextField(
            controller: participantCountController,
            keyboardType: TextInputType.number,
            decoration: decoration('Number of participants'),
          ),

          const SizedBox(height: 14),

          TextField(
            controller: notesController,
            maxLines: 3,
            decoration: decoration('Notes'),
          ),

          const SizedBox(height: 28),

          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: isSaving ? null : saveRegistration,
              style: ElevatedButton.styleFrom(
                backgroundColor: tanzeemGreen,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Add Registration',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
