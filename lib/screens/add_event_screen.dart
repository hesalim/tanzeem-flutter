import 'dart:convert';

import 'package:flutter/material.dart';

import '../network/api_client.dart';
import '../auth/auth_session.dart';
import '../config/api_config.dart';
import '../models/event.dart';

class AddEventScreen extends StatefulWidget {
  final Event? event;
  final int bookedParticipants;

  const AddEventScreen({super.key, this.event, this.bookedParticipants = 0});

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

  bool get isEditing => widget.event != null;

  List<String> get availableStatuses {
    if (!isEditing) {
      return ['DRAFT', 'PUBLISHED'];
    }

    switch (widget.event!.status) {
      case 'DRAFT':
        return ['DRAFT', 'PUBLISHED'];

      case 'PUBLISHED':
        return [
          'PUBLISHED',

          if (widget.bookedParticipants == 0) 'DRAFT',

          'CANCELLED',

          if (!widget.event!.endAt.isAfter(DateTime.now())) 'COMPLETED',
        ];

      case 'CANCELLED':
        return ['CANCELLED'];

      case 'COMPLETED':
        return ['COMPLETED'];

      default:
        return ['DRAFT'];
    }
  }

  @override
  void initState() {
    super.initState();

    final event = widget.event;

    if (event != null) {
      nameController.text = event.name;

      descriptionController.text = event.description ?? '';

      locationController.text = event.location ?? '';

      capacityController.text = event.capacity.toString();

      priceController.text = event.price.toStringAsFixed(2);

      selectedDate = event.startAt;

      startTime = TimeOfDay.fromDateTime(event.startAt);

      endTime = TimeOfDay.fromDateTime(event.endAt);

      status = event.status;
    }
  }

  Future<void> selectDate() async {
    final today = DateUtils.dateOnly(DateTime.now());

    final initialDate = DateUtils.dateOnly(selectedDate ?? today);

    final firstDate = isEditing && initialDate.isBefore(today)
        ? initialDate
        : today;

    final defaultLastDate = today.add(const Duration(days: 730));

    final lastDate = initialDate.isAfter(defaultLastDate)
        ? initialDate
        : defaultLastDate;

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (date == null || !mounted) return;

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
    if (isEditing && status == 'CANCELLED') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Cancel Event'),
          content: const Text(
            'Cancelling this event will cancel all existing '
            'registrations. This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Back'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text(
                'Cancel Event',
                style: TextStyle(color: Color(0xFFC53B3B)),
              ),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;
    }
    setState(() {
      isSaving = true;
    });

    try {
      final url = Uri.parse(
        isEditing
            ? '${ApiConfig.baseUrl}/api/events/${widget.event!.id}'
            : '${ApiConfig.baseUrl}/api/events',
      );

      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${AuthSession.token}',
      };

      final body = jsonEncode({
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
      });

      final response = isEditing
          ? await ApiClient.put(url, headers: headers, body: body)
          : await ApiClient.post(url, headers: headers, body: body);

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final event = Event(
          id: isEditing
              ? widget.event!.id
              : int.parse(data['eventId'].toString()),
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

  @override
  void dispose() {
    nameController.dispose();
    descriptionController.dispose();
    locationController.dispose();
    capacityController.dispose();
    priceController.dispose();

    super.dispose();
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
        title: Text(
          isEditing ? 'Edit Event' : 'Add Event',
          style: const TextStyle(
            color: tanzeemText,
            fontWeight: FontWeight.w700,
          ),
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
            items: availableStatuses.map((value) {
              final labels = {
                'DRAFT': 'Draft',
                'PUBLISHED': 'Published',
                'CANCELLED': 'Cancelled',
                'COMPLETED': 'Completed',
              };

              return DropdownMenuItem<String>(
                value: value,
                child: Text(labels[value] ?? value),
              );
            }).toList(),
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
                  : Text(
                      isEditing ? 'Save Changes' : 'Create Event',
                      style: const TextStyle(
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
