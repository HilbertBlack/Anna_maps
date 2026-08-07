import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/user_point.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('user_points.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE user_points (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL
          )
        ''');
      },
    );
  }

  Future<int> insertPoint(UserPoint point) async {
    final db = await instance.database;
    return await db.insert('user_points', point.toMap());
  }

  Future<List<UserPoint>> getAllPoints() async {
    final db = await instance.database;
    final result = await db.query('user_points');
    return result.map((json) => UserPoint.fromMap(json)).toList();
  }

  Future<int> deletePoint(int id) async {
    final db = await instance.database;
    return await db.delete('user_points', where: 'id = ?', whereArgs: [id]);
  }
}