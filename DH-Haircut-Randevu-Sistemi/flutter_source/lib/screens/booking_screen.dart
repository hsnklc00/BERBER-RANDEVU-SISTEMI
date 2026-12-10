import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/service_item.dart';
import '../services/app_repository.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.service});
  final ServiceItem service;
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}
class _BookingScreenState extends State<BookingScreen> {
  DateTime _day = DateTime.now().add(const Duration(days: 1));
  DateTime? _selected;
  Set<String> _occupied = {};
  bool _loading = false, _saving = false;
  String? _error;
  final _times = List.generate(18, (i) => TimeOfDay(hour: 9 + (i * 30 ~/ 60), minute: (i * 30) % 60));
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { _loading = true; _selected = null; _error = null; });
    try { final slots = await AppRepository.instance.occupiedSlots(_day); if (mounted) setState(() => _occupied = slots); }
    catch (e) { if (mounted) setState(() => _error = 'Uygun saatler yüklenemedi: $e'); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  Future<void> _save() async {
    final slot = _selected;
    if (slot == null) return;
    setState(() { _saving = true; _error = null; });
    try {
      await AppRepository.instance.createAppointment(service: widget.service, startAt: slot, customerName: FirebaseAuth.instance.currentUser?.displayName ?? 'Müşteri');
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Randevu oluşturuldu, yönetici onayı bekleniyor.'))); Navigator.pop(context); }
    } catch (e) { if (mounted) setState(() => _error = e.toString().replaceFirst('Bad state: ', '')); await _load(); }
    finally { if (mounted) setState(() => _saving = false); }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text('Randevu oluştur')), body: ListView(padding: const EdgeInsets.all(18), children: [
      Card(child: ListTile(leading: const CircleAvatar(child: Icon(Icons.content_cut)), title: Text(widget.service.name), subtitle: Text('${widget.service.durationMinutes} dk'), trailing: Text('${widget.service.price.toStringAsFixed(0)} ₺', style: const TextStyle(fontWeight: FontWeight.bold)))),
      const SizedBox(height: 22), Text('Tarih seçin', style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 10),
      OutlinedButton.icon(onPressed: () async { final date = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)), locale: const Locale('tr')); if (date != null) { setState(() => _day = date); await _load(); } }, icon: const Icon(Icons.calendar_month), label: Text(DateFormat('EEEE, d MMMM yyyy', 'tr_TR').format(_day))),
      const SizedBox(height: 22), Text('Uygun saatler', style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 10),
      if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
      else if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))
      else Wrap(spacing: 8, runSpacing: 8, children: _times.map((time) {
        final dt = DateTime(_day.year, _day.month, _day.day, time.hour, time.minute);
        final full = _occupied.contains(AppRepository.instance.slotId(dt));
        final past = dt.isBefore(DateTime.now());
        return ChoiceChip(label: Text(time.format(context)), selected: _selected == dt, onSelected: full || past ? null : (_) => setState(() => _selected = dt), avatar: full ? const Icon(Icons.block, size: 16) : null);
      }).toList()),
      const SizedBox(height: 20), const Text('Randevunuz önce onay bekleme durumunda oluşturulur.'),
      const SizedBox(height: 16), FilledButton.icon(onPressed: _selected == null || _saving || _loading ? null : _save, icon: const Icon(Icons.check), label: Text(_saving ? 'Kaydediliyor...' : 'Randevuyu oluştur')),
    ]));
  }
}
