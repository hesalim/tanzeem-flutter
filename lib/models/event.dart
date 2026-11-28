class Event {
  final int? id;
  final String name;
  final String? description;
  final DateTime startAt;
  final DateTime endAt;
  final String? location;
  final int capacity;
  final double price;
  final String status;

  Event({
    this.id,
    required this.name,
    this.description,
    required this.startAt,
    required this.endAt,
    this.location,
    required this.capacity,
    required this.price,
    required this.status,
  });

  factory Event.fromJson(Map<String, dynamic> json) {
    return Event(
      id: json['id'] == null ? null : int.parse(json['id'].toString()),
      name: json['name'].toString(),
      description: json['description']?.toString(),
      startAt: DateTime.parse(json['start_at'].toString()),
      endAt: DateTime.parse(json['end_at'].toString()),
      location: json['location']?.toString(),
      capacity: int.parse(json['capacity'].toString()),
      price: double.parse(json['price'].toString()),
      status: json['status'].toString(),
    );
  }
}
