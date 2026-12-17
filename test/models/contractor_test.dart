import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/models/contractor.dart';

void main() {
  test('reads contractor details', () {
    final contractor = Contractor.fromJson({
      'id': 'c',
      'name': 'Alex',
      'phone': '+381 123',
      'trade': 'Tiling',
    });
    expect(contractor.id, 'c');
    expect(contractor.name, 'Alex');
    expect(contractor.phone, '+381 123');
    expect(contractor.trade, 'Tiling');
  });

  test('phone and trade can both be null', () {
    final contractor = Contractor.fromJson({
      'id': 'c',
      'name': 'Alex',
      'phone': null,
      'trade': null,
    });
    expect(contractor.phone, isNull);
    expect(contractor.trade, isNull);
  });
}
