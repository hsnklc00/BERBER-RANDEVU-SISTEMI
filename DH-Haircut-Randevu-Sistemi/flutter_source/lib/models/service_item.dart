class ServiceItem {
  const ServiceItem({required this.id, required this.name, required this.price, required this.durationMinutes, this.description = ''});
  final String id;
  final String name;
  final double price;
  final int durationMinutes;
  final String description;
  factory ServiceItem.fromMap(String id, Map<String, dynamic> map) => ServiceItem(id: id, name: map['name'] as String? ?? 'Hizmet', price: (map['price'] as num?)?.toDouble() ?? 0, durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 30, description: map['description'] as String? ?? '');
  Map<String, dynamic> toMap() => {'name': name, 'price': price, 'durationMinutes': durationMinutes, 'description': description};
}
