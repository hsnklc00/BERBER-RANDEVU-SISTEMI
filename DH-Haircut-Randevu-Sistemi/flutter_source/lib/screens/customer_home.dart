import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/appointment.dart';
import '../models/service_item.dart';
import '../services/app_repository.dart';
import 'booking_screen.dart';
import 'recommendation_screen.dart';

class CustomerHome extends StatefulWidget {
  const CustomerHome({super.key});
  @override
  State<CustomerHome> createState() => _CustomerHomeState();
}
class _CustomerHomeState extends State<CustomerHome> {
  int _index = 0;
  @override
  Widget build(BuildContext context) {
    final titles = ['Hizmetler', 'Randevularım', 'Model önerisi'];
    return Scaffold(
      appBar: AppBar(title: Text(titles[_index]), actions: [IconButton(tooltip: 'Çıkış yap', onPressed: () => FirebaseAuth.instance.signOut(), icon: const Icon(Icons.logout))]),
      body: IndexedStack(index: _index, children: const [_ServicesTab(), _AppointmentsTab(), RecommendationScreen()]),
      bottomNavigationBar: NavigationBar(selectedIndex: _index, onDestinationSelected: (i) => setState(() => _index = i), destinations: const [NavigationDestination(icon: Icon(Icons.content_cut), label: 'Hizmetler'), NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Randevularım'), NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'Öneriler')]),
    );
  }
}

class _ServicesTab extends StatelessWidget {
  const _ServicesTab();
  @override
  Widget build(BuildContext context) => StreamBuilder<List<ServiceItem>>(
        stream: AppRepository.instance.watchServices(),
        builder: (context, snap) {
          final services = snap.data ?? AppRepository.defaults;
          return ListView(padding: const EdgeInsets.all(18), children: [
            Card(color: const Color(0xffede4d9), child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Bakım zamanınız geldi', style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 6), const Text('Hizmetinizi seçin, uygun saati belirleyip randevunuzu oluşturun.'), const SizedBox(height: 12), const Row(children: [Icon(Icons.verified_user_outlined, size: 18), SizedBox(width: 8), Text('Randevular yönetici onayına gönderilir')])])),
            const SizedBox(height: 14), ...services.map((service) => Card(margin: const EdgeInsets.only(bottom: 12), child: ListTile(contentPadding: const EdgeInsets.all(16), leading: CircleAvatar(child: Icon(service.id.contains('sakal') ? Icons.face_retouching_natural : Icons.content_cut)), title: Text(service.name, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('${service.description}\n${service.durationMinutes} dk'), isThreeLine: true, trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('${service.price.toStringAsFixed(0)} ₺', style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 6), const Icon(Icons.arrow_forward, size: 18)]), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookingScreen(service: service))))),
            if (snap.hasError) Padding(padding: const EdgeInsets.all(12), child: Text('Hizmetler yüklenemedi: ${snap.error}')),
          ]);
        },
      );
}

class _AppointmentsTab extends StatelessWidget {
  const _AppointmentsTab();
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    return StreamBuilder<List<Appointment>>(stream: AppRepository.instance.watchCustomerAppointments(user.uid), builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
      if (snap.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Randevular alınamadı. Firestore indekslerini kontrol edin.\n${snap.error}', textAlign: TextAlign.center)));
      final appointments = snap.data ?? [];
      if (appointments.isEmpty) return const Center(child: Text('Henüz randevunuz yok.'));
      return ListView(padding: const EdgeInsets.all(16), children: appointments.map((a) => Card(child: ListTile(isThreeLine: true, leading: const CircleAvatar(child: Icon(Icons.calendar_today)), title: Text(a.serviceName), subtitle: Text('${DateFormat('d MMM yyyy, HH:mm', 'tr_TR').format(a.startAt)}\n${statusLabel(a.status)}'), trailing: a.status == 'cancelled' || a.status == 'completed' ? null : IconButton(tooltip: 'Randevuyu iptal et', icon: const Icon(Icons.close), onPressed: () async {
        final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('Randevu iptal edilsin mi?'), content: const Text('Bu saat yeniden randevuya açılır.'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('İptal et'))]));
        if (ok == true) { try { await AppRepository.instance.setAppointmentStatus(a, 'cancelled'); } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('İşlem başarısız: $e'))); } }
      }))).toList());
    });
  }
}
