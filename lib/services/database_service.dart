import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/job_model.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  static Database? _database;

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
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE jobs (
        id TEXT PRIMARY KEY,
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
        reminderMinutesBefore INTEGER NOT NULL
      )
    ''');
  }

  Future<int> insertJob(Job job) async {
    final db = await database;
    return await db.insert(
      'jobs',
      job.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Job>> getAllJobs() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'jobs',
      orderBy: 'startDateTime ASC',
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

  Future<int> deleteJob(String id) async {
    final db = await database;
    return await db.delete(
      'jobs',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
  }
}
