import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../config/api_config.dart';
import '../models/event.dart';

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

  int capacity = 0;
  int bookedParticipants = 0;
  int remainingSpots = 0;

  List<dynamic> registrations = [];

  @override
  void initState() {
    super.initState();
    loadRegistrations();
  }

  Future<void> loadRegistrations() async {
    try {
      final response = await http.get(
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

                  Text(
                    '${registrations.length}',
                    style: const TextStyle(color: tanzeemMuted),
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
