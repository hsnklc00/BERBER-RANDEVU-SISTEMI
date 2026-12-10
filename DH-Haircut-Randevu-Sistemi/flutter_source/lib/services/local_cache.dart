import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class LocalCache {
  LocalCache._();
  static final instance = LocalCache._();
  Database? _db;
  Future<void> initialize() async {
    final path = p.join(await getDatabasesPath(), 'berber_randevu.db');
    _db = await openDatabase(path, version: 1, onCreate: (db, _) async { await db.execute('CREATE TABLE cache (cacheKey TEXT PRIMARY KEY, payload TEXT NOT NULL, savedAt INTEGER NOT NULL)'); });
  }
  Future<void> save(String key, List<Map<String, dynamic>> values) async {
    await _db?.insert('cache', {'cacheKey': key, 'payload': jsonEncode(values), 'savedAt': DateTime.now().millisecondsSinceEpoch}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
  Future<List<Map<String, dynamic>>?> read(String key) async {
    final rows = await _db?.query('cache', where: 'cacheKey = ?', whereArgs: [key], limit: 1);
    if (rows == null || rows.isEmpty) return null;
    final decoded = jsonDecode(rows.first['payload'] as String) as List;
    return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
