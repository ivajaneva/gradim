String formatPrice(double price) {
  final parts = price.toStringAsFixed(2).split('.');
  final grouped = parts.first.replaceAllMapped(
    RegExp(r'\d(?=(\d{3})+$)'),
    (match) => '${match[0]}.',
  );
  return parts.last == '00' ? grouped : '$grouped,${parts.last}';
}
