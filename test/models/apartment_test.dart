import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/models/apartment.dart';

void main() {
  test('preserves leading zeros and the floor and apartment IDs', () {
    final apartment = Apartment.fromJson({
      'id': 'a',
      'floor_id': 'f',
      'label': '009',
    });
    expect(apartment.id, 'a');
    expect(apartment.floorId, 'f');
    expect(apartment.label, '009');
  });
}
