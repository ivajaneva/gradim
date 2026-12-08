/// A kind of room, e.g. Kitchen or Stairwell.
class RoomType {
  const RoomType({
    required this.id,
    required this.name,
    required this.isCommon,
  });

  /// Builds a [RoomType] from a row of the room_type table.
  RoomType.fromJson(Map<String, dynamic> json)
      : id = json['id'] as String,
        name = json['name'] as String,
        isCommon = json['is_common'] as bool;

  final String id;
  final String name;

  /// True for shared areas like the stairwell or the roof.
  final bool isCommon;
}