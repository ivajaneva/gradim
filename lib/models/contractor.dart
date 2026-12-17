class Contractor {
  const Contractor({
    required this.id,
    required this.name,
    this.phone,
    this.trade,
  });

  Contractor.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      phone = json['phone'] as String?,
      trade = json['trade'] as String?;

  final String id;
  final String name;
  final String? phone;
  final String? trade;
}
