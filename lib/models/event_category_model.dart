class EventCategory {
  final int id;
  final String name;

  const EventCategory({
    required this.id,
    required this.name,
  });

  factory EventCategory.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    int parsedId;
    if (rawId is int) {
      parsedId = rawId;
    } else if (rawId is String) {
      parsedId = int.tryParse(rawId) ?? 0;
    } else {
      parsedId = 0;
    }

    return EventCategory(
      id: parsedId,
      name: (json['name'] ?? '').toString(),
    );
  }
}

