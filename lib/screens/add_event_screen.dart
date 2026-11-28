import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../config/api_config.dart';
import '../models/event.dart';

class AddEventScreen extends StatefulWidget {
  const AddEventScreen({super.key});

  @override
  State<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends State<AddEventScreen> {
  static const Color tanzeemGreen = Color(0xFF0B5F4A);
  static const Color tanzeemBackground = Color(0xFFF7F9F8);
  static const Color tanzeemText = Color(0xFF18221F);
  static const Color tanzeemMuted = Color(0xFF6F7D77);

  final nameController = TextEditingController();
  final descriptionController = TextEditingController();
  final locationController = TextEditingController();
  final capacityController = TextEditingController();
  final priceController = TextEditingController();

  DateTime? selectedDate;
  TimeOfDay? startTime;
  TimeOfDay? endTime;

  String status = 'DRAFT';

  bool isSaving = false;

  Future<void> selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );

    if (date == null) return;

    setState(() {
      selectedDate = date;
    });
  }

  Future<void> selectStartTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: startTime ?? TimeOfDay.now(),
    );

    if (time == null) return;

    setState(() {
      startTime = time;
    });
  }

  Future<void> selectEndTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: endTime ?? startTime ?? TimeOfDay.now(),
    );

    if (time == null) return;

    setState(() {
      endTime = time;
    });
  }

  DateTime? buildDateTime(TimeOfDay? time) {
    if (selectedDate == null || time == null) {
      return null;
    }

    return DateTime(
      selectedDate!.year,
      selectedDate!.month,
      selectedDate!.day,
      time.hour,
      time.minute,
    );
  }

  Future<void> saveEvent() async {
    final capacity = int.tryParse(capacityController.text.trim());

    final price = double.tryParse(priceController.text.trim());

    final startAt = buildDateTime(startTime);
    final endAt = buildDateTime(endTime);

    if (nameController.text.trim().isEmpty ||
        capacity == null ||
        capacity <= 0 ||
        price == null ||
        price < 0 ||
        startAt == null ||
        endAt == null ||
        !endAt.isAfter(startAt)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill all required fields correctly'),
        ),
      );

      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/events'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AuthSession.token}',
        },
        body: jsonEncode({
          'name': nameController.text.trim(),
          'description': descriptionController.text.trim().isEmpty
              ? null
              : descriptionController.text.trim(),
          'startAt': startAt.toIso8601String(),
          'endAt': endAt.toIso8601String(),
          'location': locationController.text.trim().isEmpty
              ? null
              : locationController.text.trim(),
          'capacity': capacity,
          'price': price,
          'status': status,
        }),
      );

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);

        final event = Event(
          id: int.parse(data['eventId'].toString()),
          name: nameController.text.trim(),
          description: descriptionController.text.trim().isEmpty
              ? null
              : descriptionController.text.trim(),
          startAt: startAt,
          endAt: endAt,
          location: locationController.text.trim().isEmpty
              ? null
              : locationController.text.trim(),
          capacity: capacity,
          price: price,
          status: status,
        );

        if (!mounted) return;

        Navigator.pop(context, event);
      } else {
        String message = 'Failed to save event';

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
          'Add Event',
          style: TextStyle(color: tanzeemText, fontWeight: FontWeight.w700),
        ),
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),

        children: [
          TextField(
            controller: nameController,
            decoration: decoration('Event name'),
          ),

          const SizedBox(height: 14),

          TextField(
            controller: descriptionController,
            maxLines: 3,
            decoration: decoration('Description'),
          ),

          const SizedBox(height: 14),

          TextField(
            controller: locationController,
            decoration: decoration('Location'),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: capacityController,
                  keyboardType: TextInputType.number,
                  decoration: decoration('Capacity'),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: TextField(
                  controller: priceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: decoration('Price / person'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          ListTile(
            tileColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE8ECEA)),
            ),
            leading: const Icon(
              Icons.calendar_today_outlined,
              color: tanzeemGreen,
            ),
            title: const Text('Date'),
            subtitle: Text(
              selectedDate == null
                  ? 'Select date'
                  : '${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}',
            ),
            onTap: selectDate,
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFE8ECEA)),
                  ),
                  title: const Text('Start'),
                  subtitle: Text(
                    startTime == null ? 'Select' : startTime!.format(context),
                  ),
                  onTap: selectStartTime,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFE8ECEA)),
                  ),
                  title: const Text('End'),
                  subtitle: Text(
                    endTime == null ? 'Select' : endTime!.format(context),
                  ),
                  onTap: selectEndTime,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          DropdownButtonFormField<String>(
            value: status,
            decoration: decoration('Status'),
            items: const [
              DropdownMenuItem(value: 'DRAFT', child: Text('Draft')),
              DropdownMenuItem(value: 'PUBLISHED', child: Text('Published')),
            ],
            onChanged: (value) {
              if (value == null) return;

              setState(() {
                status = value;
              });
            },
          ),

          const SizedBox(height: 28),

          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: isSaving ? null : saveEvent,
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
                      'Create Event',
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
