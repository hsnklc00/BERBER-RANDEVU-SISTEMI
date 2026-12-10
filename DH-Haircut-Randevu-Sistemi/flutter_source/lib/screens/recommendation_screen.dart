import 'package:flutter/material.dart';
import '../services/recommendation_service.dart';

class RecommendationScreen extends StatefulWidget {
  const RecommendationScreen({super.key});
  @override
  State<RecommendationScreen> createState() => _RecommendationScreenState();
}
class _RecommendationScreenState extends State<RecommendationScreen> {
  final _preferences = TextEditingController();
  String _hair = 'Düz', _face = 'Oval';
  bool _busy = false;
  String? _answer, _error;
  Future<void> _ask() async {
    setState(() { _busy = true; _answer = null; _error = null; });
    try { _answer = await RecommendationService().recommend(hairType: _hair, faceShape: _face, preferences: _preferences.text.trim()); }
    catch (e) { _error = e.toString().replaceFirst('Bad state: ', ''); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  void dispose() { _preferences.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(18), children: [
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Size uygun görünümü bulun', style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 8), const Text('Saç tipinizi, yüz şeklinizi ve tercihinizi paylaşın. Öneriler genel bilgilendirme amaçlıdır.'), const SizedBox(height: 18),
          DropdownButtonFormField<String>(value: _hair, decoration: const InputDecoration(labelText: 'Saç tipi'), items: const ['Düz', 'Dalgalı', 'Kıvırcık', 'Yoğun kıvırcık', 'İnce telli'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => _hair = v ?? _hair)),
          DropdownButtonFormField<String>(value: _face, decoration: const InputDecoration(labelText: 'Yüz şekli'), items: const ['Oval', 'Yuvarlak', 'Kare', 'Uzun', 'Kalp'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => _face = v ?? _face)),
          TextField(controller: _preferences, maxLines: 3, decoration: const InputDecoration(labelText: 'Tercihleriniz', hintText: 'Örn. kısa ve kolay şekillendirilen model')),
          const SizedBox(height: 16), FilledButton.icon(onPressed: _busy ? null : _ask, icon: const Icon(Icons.auto_awesome), label: Text(_busy ? 'Öneri hazırlanıyor...' : 'Öneri al')),
        ]))),
        if (_busy) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        if (_error != null) Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)))),
        if (_answer != null) Card(color: const Color(0xffede4d9), child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Öneriler', style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 8), SelectableText(_answer!)]))),
      ]);
}
