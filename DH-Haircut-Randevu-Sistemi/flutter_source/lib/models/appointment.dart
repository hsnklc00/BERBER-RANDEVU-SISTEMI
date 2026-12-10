import 'package:cloud_firestore/cloud_firestore.dart';

class Appointment {
  const Appointment({required this.id, required this.userId, required this.customerName, required this.serviceId, required this.serviceName, required this.price, required this.startAt, required this.status});
  final String id, userId, customerName, serviceId, serviceName, status;
  final double price;
  final DateTime startAt;
  factory Appointment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? {};
    final time = m['startAt'];
    return Appointment(id: doc.id, userId: m['userId'] as String? ?? '', customerName: m['customerName'] as String? ?? '', serviceId: m['serviceId'] as String? ?? '', serviceName: m['serviceName'] as String? ?? '', price: (m['price'] as num?)?.toDouble() ?? 0, startAt: time is Timestamp ? time.toDate() : DateTime.now(), status: m['status'] as String? ?? 'pending');
  }
}
String statusLabel(String status) => switch (status) {'approved' => 'Onaylandı', 'cancelled' => 'İptal edildi', 'completed' => 'Tamamlandı', _ => 'Onay bekliyor'};
