import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

enum SyncStatus {
  synced,
  pendingCreate,
  pendingUpdate,
  pendingDelete;

  static SyncStatus fromStorage(String? value) {
    return SyncStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => SyncStatus.synced,
    );
  }
}

class LocalBeneficiaryRecord {
  const LocalBeneficiaryRecord({
    required this.beneficiary,
    required this.syncStatus,
  });

  final Beneficiary beneficiary;
  final SyncStatus syncStatus;

  bool get isPending => syncStatus != SyncStatus.synced;
}

class BeneficiaryLocalDb {
  static const _dbName = 'prac_beneficiaries.db';
  static const _localTable = 'local_beneficiaries';
  static const _remoteTable = 'remote_beneficiaries';
  static const _dbVersion = 2;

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
        await _createTwinTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createTwinTables(db);
          await db.execute('''
            INSERT OR IGNORE INTO $_localTable
              (id, name, email, phone, address, version, updated_at, sync_status)
            SELECT id, name, email, phone, address, 1, updated_at, 'synced'
            FROM beneficiaries
          ''');
          await db.execute('DROP TABLE IF EXISTS beneficiaries');
        }
      },
    );
    _database = db;
    return db;
  }

  Future<void> _createTwinTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_localTable (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        email TEXT NOT NULL,
        phone TEXT NOT NULL,
        address TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        updated_at INTEGER NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'synced'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_remoteTable (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        email TEXT NOT NULL,
        phone TEXT NOT NULL,
        address TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  Map<String, dynamic> _toLocalRow(
    Beneficiary beneficiary,
    SyncStatus syncStatus,
  ) {
    return {
      'id': beneficiary.id,
      'name': beneficiary.name,
      'email': beneficiary.email,
      'phone': beneficiary.phone,
      'address': beneficiary.address,
      'version': beneficiary.version,
      'updated_at': beneficiary.updatedAt.millisecondsSinceEpoch,
      'sync_status': syncStatus.name,
    };
  }

  Map<String, dynamic> _toRemoteRow(Beneficiary beneficiary) {
    return {
      'id': beneficiary.id,
      'name': beneficiary.name,
      'email': beneficiary.email,
      'phone': beneficiary.phone,
      'address': beneficiary.address,
      'version': beneficiary.version,
      'updated_at': beneficiary.updatedAt.millisecondsSinceEpoch,
    };
  }

  LocalBeneficiaryRecord _fromLocalRow(Map<String, dynamic> row) {
    return LocalBeneficiaryRecord(
      beneficiary: Beneficiary.fromJson(row),
      syncStatus: SyncStatus.fromStorage(row['sync_status'] as String?),
    );
  }

  Future<List<Beneficiary>> getAll() async {
    final db = await _getDb();
    final rows = await db.query(
      _localTable,
      where: 'sync_status != ?',
      whereArgs: [SyncStatus.pendingDelete.name],
      orderBy: 'id ASC',
    );
    return rows.map(Beneficiary.fromJson).toList();
  }

  Future<List<LocalBeneficiaryRecord>> getAllLocalRecords() async {
    final db = await _getDb();
    final rows = await db.query(_localTable, orderBy: 'id ASC');
    return rows.map(_fromLocalRow).toList();
  }

  Future<List<Beneficiary>> getAllRemote() async {
    final db = await _getDb();
    final rows = await db.query(_remoteTable, orderBy: 'id ASC');
    return rows.map(Beneficiary.fromJson).toList();
  }

  Future<Beneficiary?> getById(int id) async {
    final db = await _getDb();
    final rows = await db.query(
      _localTable,
      where: 'id = ? AND sync_status != ?',
      whereArgs: [id, SyncStatus.pendingDelete.name],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Beneficiary.fromJson(rows.first);
  }

  Future<LocalBeneficiaryRecord?> getLocalRecordById(int id) async {
    final db = await _getDb();
    final rows = await db.query(
      _localTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromLocalRow(rows.first);
  }

  Future<int> nextTempId() async {
    final db = await _getDb();
    final rows = await db.rawQuery(
      'SELECT MIN(id) AS min_id FROM $_localTable',
    );
    final minId = (rows.first['min_id'] as num?)?.toInt() ?? 0;
    return (minId < 0 ? minId : 0) - 1;
  }

  Future<Set<int>> getPendingIds() async {
    final db = await _getDb();
    final rows = await db.query(
      _localTable,
      columns: ['id'],
      where: 'sync_status != ?',
      whereArgs: [SyncStatus.synced.name],
    );
    return rows.map((row) => row['id'] as int).toSet();
  }

  Future<int> getPendingCount() async {
    final db = await _getDb();
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM $_localTable WHERE sync_status != ?',
      [SyncStatus.synced.name],
    );
    return (rows.first['cnt'] as num?)?.toInt() ?? 0;
  }

  Future<void> upsertAll(
    List<Beneficiary> items, {
    bool replaceAll = false,
  }) async {
    final db = await _getDb();
    await db.transaction((txn) async {
      final pendingRows = await txn.query(
        _localTable,
        columns: ['id'],
        where: 'sync_status != ?',
        whereArgs: [SyncStatus.synced.name],
      );
      final pendingIds = pendingRows.map((row) => row['id'] as int).toSet();

      if (replaceAll) {
        await txn.delete(
          _localTable,
          where: 'sync_status = ?',
          whereArgs: [SyncStatus.synced.name],
        );
      }
      final batch = txn.batch();
      for (final item in items) {
        // Don't clobber a local pending edit/delete with the server's stale
        // copy; the twin sync in BeneficiarySyncService owns reconciling those.
        if (pendingIds.contains(item.id)) continue;
        batch.insert(
          _localTable,
          _toLocalRow(item, SyncStatus.synced),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> replaceRemoteAll(List<Beneficiary> items) async {
    final db = await _getDb();
    await db.transaction((txn) async {
      await txn.delete(_remoteTable);
      final batch = txn.batch();
      for (final item in items) {
        batch.insert(
          _remoteTable,
          _toRemoteRow(item),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsert(
    Beneficiary item, {
    SyncStatus syncStatus = SyncStatus.synced,
  }) async {
    final db = await _getDb();
    await db.insert(
      _localTable,
      _toLocalRow(item, syncStatus),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertRemote(Beneficiary item) async {
    final db = await _getDb();
    await db.insert(
      _remoteTable,
      _toRemoteRow(item),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> replaceLocalId(int oldTempId, Beneficiary created) async {
    final db = await _getDb();
    await db.transaction((txn) async {
      await txn.delete(_localTable, where: 'id = ?', whereArgs: [oldTempId]);
      await txn.insert(
        _localTable,
        _toLocalRow(created, SyncStatus.synced),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        _remoteTable,
        _toRemoteRow(created),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> deleteById(int id) async {
    final db = await _getDb();
    await db.delete(_localTable, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteRemoteById(int id) async {
    final db = await _getDb();
    await db.delete(_remoteTable, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clear() async {
    final db = await _getDb();
    await db.transaction((txn) async {
      await txn.delete(_localTable);
      await txn.delete(_remoteTable);
    });
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    _openFuture = null;
    await db?.close();
  }
}
