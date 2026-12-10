import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'services/local_cache.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  await LocalCache.instance.initialize();
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    firebaseReady = true;
  } on FirebaseException {
    // Firebase ayarları FlutterFire ile eklenir.
  }
  runApp(BarberApp(firebaseReady: firebaseReady));
}

class BarberApp extends StatelessWidget {
  const BarberApp({super.key, required this.firebaseReady});
  final bool firebaseReady;
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'D&H HAİRCUT', debugShowCheckedModeBanner: false,
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR'), Locale('en', 'US')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff805b3b)), scaffoldBackgroundColor: const Color(0xfffaf8f5), appBarTheme: const AppBarTheme(centerTitle: false), cardTheme: CardThemeData(elevation: 0, color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)))),
        home: firebaseReady ? const AuthGate() : const FirebaseSetupScreen(),
      );
}

class FirebaseSetupScreen extends StatelessWidget {
  const FirebaseSetupScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: Padding(padding: const EdgeInsets.all(28), child: Card(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.content_cut, size: 56), const SizedBox(height: 18), Text('Firebase yapılandırması gerekli', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center), const SizedBox(height: 12), const Text('Uygulamayı kullanmak için README.md içindeki FlutterFire kurulum adımlarını tamamlayıp uygulamayı yeniden başlatın.', textAlign: TextAlign.center)]))))));
}
