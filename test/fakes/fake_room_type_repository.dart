import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/room_type.dart';
import 'package:gradim/repositories/room_type_repository.dart';

class FakeRoomTypeRepository implements RoomTypeRepository {
  Result<List<RoomType>> result = const Success([]);

  @override
  Future<Result<List<RoomType>>> fetchAll() async => result;
}
