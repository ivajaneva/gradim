import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/room_type.dart';
import 'package:gradim/repositories/room_type_repository.dart';
import 'package:gradim/ui/room_types/room_types_screen.dart';

/// Returns the given results one by one instead of calling the database.
class FakeRoomTypeRepository implements RoomTypeRepository {
  FakeRoomTypeRepository(this._results);

  final List<Result<List<RoomType>>> _results;

  @override
  Future<Result<List<RoomType>>> fetchAll() async =>
      _results.length > 1 ? _results.removeAt(0) : _results.first;
}

const _kitchen = RoomType(id: '1', name: 'Kitchen', isCommon: false);
const _stairwell = RoomType(id: '2', name: 'Stairwell', isCommon: true);

/// The screen with a fake repository instead of the real one.
Widget _screenWith(List<Result<List<RoomType>>> results) {
  return ProviderScope(
    overrides: [
      roomTypeRepositoryProvider.overrideWithValue(
        FakeRoomTypeRepository(results),
      ),
    ],
    child: const MaterialApp(home: RoomTypesScreen()),
  );
}

void main() {
  testWidgets('shows the room types', (tester) async {
    await tester.pumpWidget(
      _screenWith([const Success([_kitchen, _stairwell])]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.text('Stairwell'), findsOneWidget);
    expect(find.text('Common area'), findsOneWidget);
  });

  testWidgets('shows a message when the list is empty', (tester) async {
    await tester.pumpWidget(_screenWith([const Success([])]));
    await tester.pumpAndSettle();

    expect(find.text('No room types yet.'), findsOneWidget);
  });

  testWidgets('retry loads the list after a connection error', (tester) async {
    await tester.pumpWidget(
      _screenWith([
        const Failed(Failure.noConnection),
        const Success([_kitchen]),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('No connection to the server.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Kitchen'), findsOneWidget);
  });
}