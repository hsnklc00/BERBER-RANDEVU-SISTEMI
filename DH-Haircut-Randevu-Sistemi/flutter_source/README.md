# Flutter/Firebase kaynak projesi

Bu klasör mobil Flutter kaynak kodudur. Ana ZIP'teki `../app.py` ve `../index.html` localhost web sürümüdür; Flutter kurulumu web sürümünü başlatmak için gerekli değildir.

Flutter uygulaması için Flutter SDK, Android SDK, Firebase projesi ve FlutterFire CLI gerekir. Önce platform iskeletlerini oluşturup Firebase yapılandırın:

```sh
flutter create --platforms=android,ios --org com.example .
dart pub global activate flutterfire_cli
flutterfire configure
flutter pub get
flutter run
```

Firebase Authentication'ta Email/Password yöntemini ve Firestore'u etkinleştirin. `google-services.json`, `GoogleService-Info.plist` ve üretilen `lib/firebase_options.dart` projeye özgü oldukları için ZIP'te yoktur. Yönetici rolü Firebase `users/{uid}` belgesinde `role: manager` olarak atanır. Firestore kuralları `firestore.rules` içindedir.
