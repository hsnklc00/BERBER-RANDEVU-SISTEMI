import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/appointment.dart';
import '../services/app_repository.dart';

class ManagerHome extends StatefulWidget {
  const ManagerHome({super.key});
  @override
  State<ManagerHome> createState() => _ManagerHomeState();
}
class _ManagerHomeState extends State<ManagerHome> {
  @override
  void initState() {
    super.initState();
    AppRepository.instance.seedServices().catchError((_) {});
  }
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Yönetici paneli'), actions: [IconButton(tooltip: 'Çıkış yap', onPressed: () => FirebaseAuth.instance.signOut(), icon: const Icon(Icons.logout))]),
        body: StreamBuilder<List<Appointment>>(stream: AppRepository.instance.watchAllAppointments(), builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Randevular yüklenemedi. Firestore indekslerini kontrol edin.\n${snap.error}', textAlign: TextAlign.center)));
          final list = snap.data ?? [];
          final pending = list.where((a) => a.status == 'pending').length;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Card(color: const Color(0xffede4d9), child: ListTile(leading: const Icon(Icons.pending_actions), title: Text('$pending onay bekleyen randevu'), subtitle: Text('Toplam ${list.length} randevu'))),
            const SizedBox(height: 10),
            if (list.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Henüz randevu bulunmuyor.'))),
            ...list.map((a) => _AppointmentCard(appointment: a)),
          ]);
        }),
      );
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({required this.appointment});
  final Appointment appointment;
  @override
  Widget build(BuildContext context) {
    final pending = appointment.status == 'pending';
    final active = appointment.status == 'approved';
    return Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ListTile(contentPadding: EdgeInsets.zero, leading: const CircleAvatar(child: Icon(Icons.person)), title: Text(appointment.customerName.isEmpty ? 'Müşteri' : appointment.customerName), subtitle: Text('${appointment.serviceName}\n${DateFormat('d MMM yyyy, HH:mm', 'tr_TR').format(appointment.startAt)}'), isThreeLine: true, trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('${appointment.price.toStringAsFixed(0)} ₺'), Text(statusLabel(appointment.status), style: Theme.of(context).textTheme.labelSmall)])),
      if (pending) Row(mainAxisAlignment: MainAxisAlignment.end, children: [TextButton.icon(onPressed: () => _change(context, 'cancelled'), icon: const Icon(Icons.close), label: const Text('Reddet')), const SizedBox(width: 8), FilledButton.icon(onPressed: () => _change(context, 'approved'), icon: const Icon(Icons.check), label: const Text('Onayla'))]),
      if (active) Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: () => _change(context, 'completed'), icon: const Icon(Icons.done_all), label: const Text('Tamamlandı'))),
    ])));
  }
  Future<void> _change(BuildContext context, String status) async {
    try { await AppRepository.instance.setAppointmentStatus(appointment, status); }
    catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Durum güncellenemedi: $e'))); }
  }
}
