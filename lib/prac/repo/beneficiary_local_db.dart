import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class BeneficiaryLocalDb {
  static const _dbName = 'prac_beneficiaries.db';
  static const _table = 'beneficiaries';
  static const _dbVersion = 1;

  Database? _database;
  Future<Database>? _openFuture;

  Future<Database> _getDb() {
    if (_database != null) return Future.value(_database!);
    return _openFuture ??= _openDatabase();
  }

  Future<Database> _openDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _dbName);
    final db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_table (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL,
            email TEXT NOT NULL,
            phone TEXT NOT NULL,
            address TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
    );
    _database = db;
    return db;
  }

  Map<String, dynamic> _toRow(Beneficiary beneficiary, int timestamp) {
    return {
      ...beneficiary.toJson(),
      'updated_at': timestamp,
    };
  }

  Future<List<Beneficiary>> getAll() async {
    final db = await _getDb();
    final rows = await db.query(_table, orderBy: 'id ASC');
    return rows.map(Beneficiary.fromJson).toList();
  }

  Future<Beneficiary?> getById(int id) async {
    final db = await _getDb();
    final rows = await db.query(
      _table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Beneficiary.fromJson(rows.first);
  }

  Future<void> upsertAll(
    List<Beneficiary> items, {
    bool replaceAll = false,
  }) async {
    final db = await _getDb();
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      if (replaceAll) {
        await txn.delete(_table);
      }
      final batch = txn.batch();
      for (final item in items) {
        batch.insert(
          _table,
          _toRow(item, now),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsert(Beneficiary item) async {
    final db = await _getDb();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      _table,
      _toRow(item, now),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteById(int id) async {
    final db = await _getDb();
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clear() async {
    final db = await _getDb();
    await db.delete(_table);
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    _openFuture = null;
    await db?.close();
  }
}
