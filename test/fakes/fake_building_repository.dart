import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/apartment.dart';
import 'package:gradim/models/building_floor.dart';
import 'package:gradim/repositories/building_repository.dart';

class FakeBuildingRepository implements BuildingRepository {
  final floors = <String, Result<List<BuildingFloor>>>{};
  final apartments = <String, Result<List<Apartment>>>{};

  @override
  Future<Result<List<BuildingFloor>>> fetchFloors(String projectId) async =>
      floors[projectId] ?? const Success([]);

  @override
  Future<Result<List<Apartment>>> fetchApartments(String projectId) async =>
      apartments[projectId] ?? const Success([]);
}
