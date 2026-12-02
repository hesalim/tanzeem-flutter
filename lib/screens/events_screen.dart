import 'dart:convert';

import 'package:flutter/material.dart';

import '../network/api_client.dart';
import '../auth/auth_session.dart';
import '../config/api_config.dart';
import '../models/event.dart';
import 'add_event_screen.dart';
import 'event_details_screen.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  static const Color tanzeemGreen = Color(0xFF0B5F4A);
  static const Color tanzeemMint = Color(0xFFE4F5EF);
  static const Color tanzeemBackground = Color(0xFFF7F9F8);
  static const Color tanzeemText = Color(0xFF18221F);
  static const Color tanzeemMuted = Color(0xFF6F7D77);

  final List<Event> events = [];

  bool isLoading = true;

  bool get isOwner => AuthSession.role == 'OWNER';

  @override
  void initState() {
    super.initState();
    loadEvents();
  }

  Future<void> loadEvents() async {
    try {
      final response = await ApiClient.get(
        Uri.parse('${ApiConfig.baseUrl}/api/events'),
        headers: {'Authorization': 'Bearer ${AuthSession.token}'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);

        if (!mounted) return;

        setState(() {
          events
            ..clear()
            ..addAll(
              data.map(
                (item) => Event.fromJson(Map<String, dynamic>.from(item)),
              ),
            );

          isLoading = false;
        });
      } else {
        print(response.statusCode);
        print(response.body);

        if (!mounted) return;

        setState(() {
          isLoading = false;
        });

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Failed to load events')));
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
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String formatTime(DateTime date) {
    final hour = date.hour;
    final minute = date.minute.toString().padLeft(2, '0');

    final displayHour = hour == 0
        ? 12
        : hour > 12
        ? hour - 12
        : hour;

    final period = hour >= 12 ? 'PM' : 'AM';

    return '$displayHour:$minute $period';
  }

  Widget buildStatusBadge(String status) {
    Color background;
    Color foreground;
    String text;

    switch (status) {
      case 'PUBLISHED':
        background = tanzeemMint;
        foreground = tanzeemGreen;
        text = 'Published';
        break;

      case 'COMPLETED':
        background = const Color(0xFFE8ECEA);
        foreground = tanzeemMuted;
        text = 'Completed';
        break;

      case 'CANCELLED':
        background = const Color(0xFFFDE8E8);
        foreground = const Color(0xFFC53B3B);
        text = 'Cancelled';
        break;

      default:
        background = const Color(0xFFFFF4D8);
        foreground = const Color(0xFF9A6A00);
        text = 'Draft';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget buildEventCard(Event event) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => EventDetailsScreen(event: event),
          ),
        );

        await loadEvents();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE8ECEA)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: tanzeemMint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.event_outlined, color: tanzeemGreen),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: tanzeemText,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        '${formatDate(event.startAt)} • ${formatTime(event.startAt)}',
                        style: const TextStyle(
                          color: tanzeemMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                buildStatusBadge(event.status),
              ],
            ),

            if (event.location != null &&
                event.location!.trim().isNotEmpty) ...[
              const SizedBox(height: 14),

              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 17,
                    color: tanzeemMuted,
                  ),

                  const SizedBox(width: 6),

                  Expanded(
                    child: Text(
                      event.location!,
                      style: const TextStyle(color: tanzeemMuted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: Text(
                    '${event.capacity} spots',
                    style: const TextStyle(
                      color: tanzeemText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

                Text(
                  '\$${event.price.toStringAsFixed(2)} / person',
                  style: const TextStyle(
                    color: tanzeemGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: tanzeemBackground,

      appBar: AppBar(
        backgroundColor: tanzeemBackground,
        elevation: 0,
        surfaceTintColor: tanzeemBackground,

        title: const Text(
          'Events',
          style: TextStyle(color: tanzeemText, fontWeight: FontWeight.w700),
        ),
      ),

      body: RefreshIndicator(
        color: tanzeemGreen,
        onRefresh: loadEvents,

        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),

          children: [
            if (isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(
                  child: CircularProgressIndicator(color: tanzeemGreen),
                ),
              )
            else if (events.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 40,
                  horizontal: 20,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE8ECEA)),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.event_available_outlined,
                      size: 42,
                      color: tanzeemGreen,
                    ),

                    SizedBox(height: 12),

                    Text(
                      'No events yet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: tanzeemText,
                      ),
                    ),

                    SizedBox(height: 4),

                    Text(
                      'Create an event for workshops, special nights, or other occasions.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: tanzeemMuted, fontSize: 13),
                    ),
                  ],
                ),
              )
            else
              ...events.map(buildEventCard),

            if (isOwner) ...[
              const SizedBox(height: 18),

              SizedBox(
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final Event? event = await Navigator.push<Event>(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AddEventScreen(),
                      ),
                    );

                    if (event != null) {
                      await loadEvents();
                    }
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text(
                    'Add Event',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tanzeemGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
