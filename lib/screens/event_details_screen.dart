import 'dart:convert';

import 'package:flutter/material.dart';

import '../network/api_client.dart';
import '../auth/auth_session.dart';
import '../config/api_config.dart';
import '../models/event.dart';
import 'add_event_screen.dart';
import 'add_event_registration_screen.dart';

class EventDetailsScreen extends StatefulWidget {
  final Event event;

  const EventDetailsScreen({super.key, required this.event});

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  static const Color tanzeemGreen = Color(0xFF0B5F4A);
  static const Color tanzeemMint = Color(0xFFE4F5EF);
  static const Color tanzeemBackground = Color(0xFFF7F9F8);
  static const Color tanzeemText = Color(0xFF18221F);
  static const Color tanzeemMuted = Color(0xFF6F7D77);

  bool isLoading = true;
  bool get isOwner => AuthSession.role == 'OWNER';

  int capacity = 0;
  int bookedParticipants = 0;
  int remainingSpots = 0;

  List<dynamic> registrations = [];

  @override
  void initState() {
    super.initState();
    loadRegistrations();
  }

  Future<void> deleteEvent() async {
    if (isLoading ||
        registrations.isNotEmpty ||
        widget.event.status == 'COMPLETED') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This event cannot be deleted. Cancel it instead.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Event'),
        content: const Text('Are you sure you want to delete this event?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Color(0xFFC53B3B)),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final response = await ApiClient.patch(
        Uri.parse('${ApiConfig.baseUrl}/api/events/${widget.event.id}'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AuthSession.token}',
        },
        body: jsonEncode({}),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        Navigator.pop(context, true);
      } else {
        final data = jsonDecode(response.body);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Failed to delete event')),
        );
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not connect to the server')),
      );
    }
  }

  Future<void> editRegistration(dynamic registration) async {
    final registrationId = int.parse(registration['id'].toString());

    final participantController = TextEditingController(
      text: registration['participant_count'].toString(),
    );

    final notesController = TextEditingController(
      text: registration['notes']?.toString() ?? '',
    );

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        String? errorMessage;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit Registration'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: participantController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Number of participants',
                        errorText: errorMessage,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextField(
                      controller: notesController,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Notes'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    final count = int.tryParse(
                      participantController.text.trim(),
                    );

                    if (count == null || count <= 0) {
                      setDialogState(() {
                        errorMessage = 'Enter a valid participant count';
                      });
                      return;
                    }

                    Navigator.pop(dialogContext, {
                      'participantCount': count,
                      'notes': notesController.text.trim(),
                    });
                  },
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );

    // Dispose after the dialog's exit animation.
    Future.delayed(const Duration(milliseconds: 500), () {
      participantController.dispose();
      notesController.dispose();
    });

    if (result == null || !mounted) return;

    try {
      final response = await ApiClient.put(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/events/'
          '${widget.event.id}/registrations/'
          '$registrationId',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AuthSession.token}',
        },
        body: jsonEncode(result),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        await loadRegistrations();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration updated successfully')),
        );
      } else {
        final data = jsonDecode(response.body);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to update registration'),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not connect to the server')),
      );
    }
  }

  Future<void> cancelRegistration(int registrationId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel Registration'),
        content: const Text(
          'Are you sure you want to cancel this registration? '
          'The reserved spots will become available again.',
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
              'Cancel Registration',
              style: TextStyle(color: Color(0xFFC53B3B)),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final response = await ApiClient.patch(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/events/'
          '${widget.event.id}/registrations/'
          '$registrationId',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AuthSession.token}',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        await loadRegistrations();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration cancelled successfully')),
        );
      } else {
        final data = jsonDecode(response.body);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to cancel registration'),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not connect to the server')),
      );
    }
  }

  Future<void> addRegistration() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => AddEventRegistrationScreen(event: widget.event),
      ),
    );

    if (result == true && mounted) {
      await loadRegistrations();
    }
  }

  Future<void> editEvent() async {
    final updatedEvent = await Navigator.push<Event>(
      context,
      MaterialPageRoute(
        builder: (context) => AddEventScreen(
          event: widget.event,
          bookedParticipants: bookedParticipants,
        ),
      ),
    );

    if (updatedEvent != null && mounted) {
      Navigator.pop(context, updatedEvent);
    }
  }

  Future<void> loadRegistrations() async {
    try {
      final response = await ApiClient.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/events/${widget.event.id}/registrations',
        ),
        headers: {'Authorization': 'Bearer ${AuthSession.token}'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (!mounted) return;

        setState(() {
          capacity = int.parse(data['capacity'].toString());

          bookedParticipants = int.parse(data['bookedParticipants'].toString());

          remainingSpots = int.parse(data['remainingSpots'].toString());

          registrations = List<dynamic>.from(data['registrations'] ?? []);

          isLoading = false;
        });
      } else {
        if (!mounted) return;

        setState(() {
          isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load event details')),
        );
      }
    } catch (error) {
      print(error);

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not connect to the server')),
      );
    }
  }

  String formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String formatTime(DateTime date) {
    return TimeOfDay.fromDateTime(date).format(context);
  }

  Widget buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE8ECEA)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: tanzeemGreen, size: 20),

            const SizedBox(height: 10),

            Text(
              value,
              style: const TextStyle(
                color: tanzeemText,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 3),

            Text(
              title,
              style: const TextStyle(color: tanzeemMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildRegistration(dynamic registration) {
    final registrationId = int.parse(registration['id'].toString());
    final firstName = registration['first_name']?.toString() ?? '';

    final lastName = registration['last_name']?.toString() ?? '';

    final name = '$firstName $lastName'.trim();

    final participantCount = int.parse(
      registration['participant_count'].toString(),
    );

    final totalPrice = double.parse(registration['total_price'].toString());

    final phone = registration['phone']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8ECEA)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tanzeemMint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.person_outline, color: tanzeemGreen),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'Customer' : name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: tanzeemText,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  '$participantCount ${participantCount == 1 ? 'person' : 'people'}'
                  '${phone == null || phone.isEmpty ? '' : ' • $phone'}',
                  style: const TextStyle(color: tanzeemMuted, fontSize: 12),
                ),
              ],
            ),
          ),

          Text(
            '\$${totalPrice.toStringAsFixed(2)}',
            style: const TextStyle(
              color: tanzeemGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (isOwner && widget.event.status != 'COMPLETED')
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: tanzeemMuted),
              onSelected: (value) {
                if (value == 'edit') {
                  editRegistration(registration);
                } else if (value == 'cancel') {
                  cancelRegistration(registrationId);
                }
              },
              itemBuilder: (context) => [
                if (widget.event.status == 'PUBLISHED' &&
                    widget.event.endAt.isAfter(DateTime.now()))
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined),
                        SizedBox(width: 10),
                        Text('Edit Registration'),
                      ],
                    ),
                  ),
                const PopupMenuItem<String>(
                  value: 'cancel',
                  child: Row(
                    children: [
                      Icon(Icons.cancel_outlined, color: Color(0xFFC53B3B)),
                      SizedBox(width: 10),
                      Text(
                        'Cancel Registration',
                        style: TextStyle(color: Color(0xFFC53B3B)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;

    return Scaffold(
      backgroundColor: tanzeemBackground,

      appBar: AppBar(
        backgroundColor: tanzeemBackground,
        surfaceTintColor: tanzeemBackground,
        elevation: 0,

        actions: [
          if (isOwner)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: tanzeemText),
              onSelected: (value) {
                if (value == 'edit') {
                  editEvent();
                } else if (value == 'delete') {
                  deleteEvent();
                }
              },
              itemBuilder: (context) => [
                if (!isLoading &&
                    widget.event.status != 'CANCELLED' &&
                    widget.event.status != 'COMPLETED')
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined),
                        SizedBox(width: 12),
                        Text('Edit Event'),
                      ],
                    ),
                  ),
                if (!isLoading &&
                    registrations.isEmpty &&
                    widget.event.status != 'COMPLETED')
                  const PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, color: Color(0xFFC53B3B)),
                        SizedBox(width: 12),
                        Text(
                          'Delete Event',
                          style: TextStyle(color: Color(0xFFC53B3B)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],

        title: const Text(
          'Event Details',
          style: TextStyle(color: tanzeemText, fontWeight: FontWeight.w700),
        ),
      ),

      body: RefreshIndicator(
        color: tanzeemGreen,
        onRefresh: loadRegistrations,

        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),

          children: [
            Text(
              event.name,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: tanzeemText,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              '${formatDate(event.startAt)} • ${formatTime(event.startAt)} - ${formatTime(event.endAt)}',
              style: const TextStyle(color: tanzeemMuted, fontSize: 13),
            ),

            if (event.location != null &&
                event.location!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),

              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: tanzeemMuted,
                  ),

                  const SizedBox(width: 5),

                  Expanded(
                    child: Text(
                      event.location!,
                      style: const TextStyle(color: tanzeemMuted),
                    ),
                  ),
                ],
              ),
            ],

            if (event.description != null &&
                event.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 18),

              Text(
                event.description!,
                style: const TextStyle(color: tanzeemText, height: 1.5),
              ),
            ],

            const SizedBox(height: 22),

            if (isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 30),
                  child: CircularProgressIndicator(color: tanzeemGreen),
                ),
              )
            else ...[
              Row(
                children: [
                  buildInfoCard(
                    icon: Icons.people_outline,
                    title: 'Booked',
                    value: '$bookedParticipants',
                  ),

                  const SizedBox(width: 10),

                  buildInfoCard(
                    icon: Icons.event_seat_outlined,
                    title: 'Remaining',
                    value: '$remainingSpots',
                  ),

                  const SizedBox(width: 10),

                  buildInfoCard(
                    icon: Icons.groups_outlined,
                    title: 'Capacity',
                    value: '$capacity',
                  ),
                ],
              ),

              const SizedBox(height: 26),

              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Registrations',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: tanzeemText,
                      ),
                    ),
                  ),

                  if (isOwner &&
                      event.status == 'PUBLISHED' &&
                      event.endAt.isAfter(DateTime.now()) &&
                      remainingSpots > 0)
                    TextButton.icon(
                      onPressed: addRegistration,
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('Add'),
                      style: TextButton.styleFrom(
                        foregroundColor: tanzeemGreen,
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 12),

              if (registrations.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE8ECEA)),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.people_outline, size: 36, color: tanzeemMuted),

                      SizedBox(height: 10),

                      Text(
                        'No registrations yet',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: tanzeemText,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...registrations.map(buildRegistration),
            ],
          ],
        ),
      ),
    );
  }
}
