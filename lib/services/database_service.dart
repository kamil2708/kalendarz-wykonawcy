import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/job_model.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  static Database? _database;

  static const int _dbVersion = 2;

  DatabaseService._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'freelancer_calendar.db');

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE jobs (
        id TEXT PRIMARY KEY,
        notificationId INTEGER NOT NULL,
        title TEXT NOT NULL,
        description TEXT,
        startDateTime TEXT NOT NULL,
        endDateTime TEXT NOT NULL,
        location TEXT,
        clientName TEXT,
        clientPhone TEXT,
        clientEmail TEXT,
        price REAL NOT NULL,
        isPaid INTEGER NOT NULL,
        dueDate TEXT,
        reminderMinutesBefore INTEGER NOT NULL,
        googleEventId TEXT,
        googleCalendarId TEXT,
        syncStatus TEXT NOT NULL DEFAULT 'local',
        updatedAt TEXT NOT NULL,
        isDeleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await _createIndexes(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final columnsResult = await db.rawQuery('PRAGMA table_info(jobs)');
      final existingColumns =
          columnsResult.map((row) => row['name'] as String).toSet();

      Future<void> addColumnIfMissing(String name, String definition) async {
        if (!existingColumns.contains(name)) {
          await db.execute('ALTER TABLE jobs ADD COLUMN $name $definition');
        }
      }

      await addColumnIfMissing('notificationId', 'INTEGER');
      await addColumnIfMissing('dueDate', 'TEXT');
      await addColumnIfMissing('googleEventId', 'TEXT');
      await addColumnIfMissing('googleCalendarId', 'TEXT');
      await addColumnIfMissing(
        'syncStatus',
        "TEXT NOT NULL DEFAULT '${JobSyncStatus.local}'",
      );
      await addColumnIfMissing('updatedAt', 'TEXT');
      await addColumnIfMissing('isDeleted', 'INTEGER NOT NULL DEFAULT 0');

      // Uzupełnij stabilne notificationId i updatedAt dla istniejących rekordów v1
      final rows = await db.query('jobs', columns: ['id', 'notificationId', 'updatedAt']);
      final nowIso = DateTime.now().toIso8601String();
      final batch = db.batch();
      for (final row in rows) {
        final id = row['id'] as String;
        final updates = <String, dynamic>{};
        if (row['notificationId'] == null) {
          updates['notificationId'] = Job.generateNotificationId(id);
        }
        if (row['updatedAt'] == null) {
          updates['updatedAt'] = nowIso;
        }
        if (updates.isNotEmpty) {
          batch.update('jobs', updates, where: 'id = ?', whereArgs: [id]);
        }
      }
      await batch.commit(noResult: true);
      await _createIndexes(db);
    }
  }

  Future<void> _createIndexes(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_jobs_start ON jobs(startDateTime)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_jobs_google_event ON jobs(googleEventId)',
    );
  }

  Future<int> insertJob(Job job) async {
    final db = await database;
    return await db.insert(
      'jobs',
      job.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Job>> getAllActiveJobs() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'jobs',
      where: 'isDeleted = 0',
      orderBy: 'startDateTime ASC',
    );
    return List.generate(maps.length, (i) => Job.fromMap(maps[i]));
  }

  Future<List<Job>> getPendingSyncJobs() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'jobs',
      where: 'syncStatus != ? OR isDeleted = 1',
      whereArgs: [JobSyncStatus.synced],
      orderBy: 'updatedAt ASC',
    );
    return List.generate(maps.length, (i) => Job.fromMap(maps[i]));
  }

  Future<Job?> getJobById(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'jobs',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return Job.fromMap(maps.first);
    }
    return null;
  }

  Future<int> updateJob(Job job) async {
    final db = await database;
    return await db.update(
      'jobs',
      job.toMap(),
      where: 'id = ?',
      whereArgs: [job.id],
    );
  }

  Future<int> softDeleteJob(String id) async {
    final db = await database;
    return await db.update(
      'jobs',
      {
        'isDeleted': 1,
        'syncStatus': JobSyncStatus.pending,
        'updatedAt': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> hardDeleteJob(String id) async {
    final db = await database;
    return await db.delete(
      'jobs',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<String> exportJobsToJson() async {
    final jobs = await getAllActiveJobs();
    final payload = {
      'schemaVersion': _dbVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'jobs': jobs.map((j) => j.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<int> importJobsFromJson(String rawJson) async {
    final dynamic decoded = jsonDecode(rawJson);
    List<dynamic> rawList;
    if (decoded is Map<String, dynamic> && decoded['jobs'] is List) {
      rawList = decoded['jobs'] as List<dynamic>;
    } else if (decoded is List) {
      rawList = decoded;
    } else {
      throw const FormatException(
        'Nieprawidłowy format pliku kopii zapasowej (brak listy "jobs").',
      );
    }

    final jobsToImport = <Job>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Jeden ze wpisów w kopii jest uszkodzony.');
      }
      final job = Job.fromMap(item).copyWith(
        isDeleted: false,
        syncStatus: JobSyncStatus.pending,
        updatedAt: DateTime.now(),
      );
      jobsToImport.add(job);
    }

    final db = await database;
    await db.transaction((txn) async {
      for (final job in jobsToImport) {
        await txn.insert(
          'jobs',
          job.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    return jobsToImport.length;
  }

  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
