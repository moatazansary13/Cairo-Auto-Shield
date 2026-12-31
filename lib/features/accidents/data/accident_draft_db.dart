import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class AccidentDraft {
  const AccidentDraft({
    required this.customerId,
    required this.description,
    required this.incidentAt,
    required this.lat,
    required this.lng,
    required this.photoPaths,
    required this.updatedAt,
  });

  final String customerId;
  final String description;
  final String incidentAt;
  final double lat;
  final double lng;
  final List<String> photoPaths;
  final String updatedAt;
}

class AccidentDraftDb {
  Database? _db;

  Future<Database> _getDb() async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dir.path, 'accident_drafts.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE accident_drafts (
            customerId TEXT PRIMARY KEY,
            description TEXT NOT NULL,
            incidentAt TEXT NOT NULL,
            lat REAL NOT NULL,
            lng REAL NOT NULL,
            photoPathsJson TEXT NOT NULL,
            updatedAt TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> saveDraft(AccidentDraft draft) async {
    final db = await _getDb();
    await db.insert(
      'accident_drafts',
      {
        'customerId': draft.customerId,
        'description': draft.description,
        'incidentAt': draft.incidentAt,
        'lat': draft.lat,
        'lng': draft.lng,
        'photoPathsJson': jsonEncode(draft.photoPaths),
        'updatedAt': draft.updatedAt,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<AccidentDraft?> loadDraft(String customerId) async {
    final db = await _getDb();
    final rows = await db.query(
      'accident_drafts',
      where: 'customerId = ?',
      whereArgs: [customerId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final rawPaths = jsonDecode(row['photoPathsJson'] as String) as List<dynamic>;
    return AccidentDraft(
      customerId: row['customerId'] as String,
      description: row['description'] as String,
      incidentAt: row['incidentAt'] as String,
      lat: (row['lat'] as num).toDouble(),
      lng: (row['lng'] as num).toDouble(),
      photoPaths: rawPaths.map((e) => e.toString()).toList(),
      updatedAt: row['updatedAt'] as String,
    );
  }

  Future<void> deleteDraft(String customerId) async {
    final db = await _getDb();
    await db.delete(
      'accident_drafts',
      where: 'customerId = ?',
      whereArgs: [customerId],
    );
  }
}
