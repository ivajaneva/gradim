class Apartment {
  const Apartment({
    required this.id,
    required this.floorId,
    required this.label,
  });

  Apartment.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      floorId = json['floor_id'] as String,
      label = json['label'] as String;

  final String id;
  final String floorId;
  final String label;
}
