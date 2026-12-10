import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/appointment.dart';
import '../models/service_item.dart';
import 'local_cache.dart';

class AppRepository {
  AppRepository._();
  static final instance = AppRepository._();
  final db = FirebaseFirestore.instance;
  final auth = FirebaseAuth.instance;
  static const defaults = [
    ServiceItem(id: 'sac_kesimi', name: 'Saç Kesimi', price: 300, durationMinutes: 30, description: 'Klasik veya modern kesim'),
    ServiceItem(id: 'sakal', name: 'Sakal Tıraşı', price: 180, durationMinutes: 20, description: 'Sakal şekillendirme ve tıraş'),
    ServiceItem(id: 'sac_sakal', name: 'Saç + Sakal', price: 420, durationMinutes: 50, description: 'Komple bakım'),
  ];

  Stream<List<ServiceItem>> watchServices() => db.collection('services').snapshots().asyncMap((snapshot) async {
        if (snapshot.docs.isEmpty) {
          final cached = await LocalCache.instance.read('services');
          if (cached != null && cached.isNotEmpty) return cached.map((m) => ServiceItem.fromMap(m['id'] as String, m)).toList();
          return defaults;
        }
        final result = snapshot.docs.map((d) => ServiceItem.fromMap(d.id, d.data())).toList();
        await LocalCache.instance.save('services', result.map((s) => {'id': s.id, ...s.toMap()}).toList());
        return result;
      });

  Future<void> seedServices() async {
    final col = db.collection('services');
    final existing = await col.limit(1).get();
    if (existing.docs.isNotEmpty) return;
    final batch = db.batch();
    for (final item in defaults) { batch.set(col.doc(item.id), item.toMap()); }
    await batch.commit();
  }

  String slotId(DateTime time) => '${time.year.toString().padLeft(4, '0')}${time.month.toString().padLeft(2, '0')}${time.day.toString().padLeft(2, '0')}_${time.hour.toString().padLeft(2, '0')}${time.minute.toString().padLeft(2, '0')}';
  Future<Set<String>> occupiedSlots(DateTime day) async {
    final from = DateTime(day.year, day.month, day.day);
    final to = from.add(const Duration(days: 1));
    final result = await db.collection('appointmentSlots').where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from)).where('startAt', isLessThan: Timestamp.fromDate(to)).get();
    return result.docs.map((d) => d.id).toSet();
  }

  Future<void> createAppointment({required ServiceItem service, required DateTime startAt, required String customerName}) async {
    final user = auth.currentUser;
    if (user == null) throw StateError('Randevu almak için giriş yapın.');
    final slot = db.collection('appointmentSlots').doc(slotId(startAt));
    final appointment = db.collection('appointments').doc();
    await db.runTransaction((tx) async {
      final occupied = await tx.get(slot);
      if (occupied.exists) throw StateError('Bu saat dolu. Lütfen başka bir saat seçin.');
      tx.set(slot, {'appointmentId': appointment.id, 'startAt': Timestamp.fromDate(startAt), 'status': 'pending'});
      tx.set(appointment, {'userId': user.uid, 'customerName': customerName, 'serviceId': service.id, 'serviceName': service.name, 'price': service.price, 'startAt': Timestamp.fromDate(startAt), 'status': 'pending', 'createdAt': FieldValue.serverTimestamp()});
    });
  }

  Stream<List<Appointment>> watchCustomerAppointments(String uid) async* {
    final key = 'appointments_$uid';
    final cached = await LocalCache.instance.read(key);
    if (cached != null) {
      yield cached.map((m) => Appointment(id: m['id'] as String, userId: m['userId'] as String, customerName: m['customerName'] as String, serviceId: m['serviceId'] as String, serviceName: m['serviceName'] as String, price: (m['price'] as num).toDouble(), startAt: DateTime.parse(m['startAt'] as String), status: m['status'] as String)).toList();
    }
    await for (final snapshot in db.collection('appointments').where('userId', isEqualTo: uid).orderBy('startAt', descending: true).snapshots()) {
      final appointments = snapshot.docs.map(Appointment.fromDoc).toList();
      await LocalCache.instance.save(key, appointments.map((a) => {'id': a.id, 'userId': a.userId, 'customerName': a.customerName, 'serviceId': a.serviceId, 'serviceName': a.serviceName, 'price': a.price, 'startAt': a.startAt.toIso8601String(), 'status': a.status}).toList());
      yield appointments;
    }
  }
  Stream<List<Appointment>> watchAllAppointments() => db.collection('appointments').orderBy('startAt').snapshots().map((s) => s.docs.map(Appointment.fromDoc).toList());

  Future<void> setAppointmentStatus(Appointment appointment, String status) async {
    final ref = db.collection('appointments').doc(appointment.id);
    await db.runTransaction((tx) async {
      tx.update(ref, {'status': status, 'updatedAt': FieldValue.serverTimestamp()});
      if (status == 'cancelled') tx.delete(db.collection('appointmentSlots').doc(slotId(appointment.startAt)));
    });
  }
}
