import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../models/conversation.dart';
import '../models/message.dart';

class DatabaseService {
  static Database? _database;
  static const String _tableName = 'conversations';

  /// Get database instance
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'discussion_app.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableName (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            messages TEXT NOT NULL,
            createdAt TEXT NOT NULL,
            updatedAt TEXT NOT NULL
          )
        ''');
      },
    );
  }

  /// Insert a new conversation
  Future<void> insertConversation(Conversation conversation) async {
    final db = await database;
    await db.insert(
      _tableName,
      _toDbMap(conversation),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Update an existing conversation
  Future<void> updateConversation(Conversation conversation) async {
    final db = await database;
    conversation.updatedAt = DateTime.now();
    await db.update(
      _tableName,
      _toDbMap(conversation),
      where: 'id = ?',
      whereArgs: [conversation.id],
    );
  }

  /// Delete a conversation
  Future<void> deleteConversation(String id) async {
    final db = await database;
    await db.delete(
      _tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Get all conversations, ordered by updatedAt descending
  Future<List<Conversation>> getAllConversations() async {
    final db = await database;
    final maps = await db.query(
      _tableName,
      orderBy: 'updatedAt DESC',
    );

    return maps.map((map) => _fromDbMap(map)).toList();
  }

  /// Get a single conversation by ID
  Future<Conversation?> getConversation(String id) async {
    final db = await database;
    final maps = await db.query(
      _tableName,
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isEmpty) return null;
    return _fromDbMap(maps.first);
  }

  /// Generate a new unique conversation ID
  static String generateId() => const Uuid().v4();

  /// Convert Conversation to DB map
  Map<String, dynamic> _toDbMap(Conversation conversation) => {
        'id': conversation.id,
        'title': conversation.title,
        'messages':
            jsonEncode(conversation.messages.map((m) => m.toJson()).toList()),
        'createdAt': conversation.createdAt.toIso8601String(),
        'updatedAt': conversation.updatedAt.toIso8601String(),
      };

  /// Convert DB map to Conversation
  Conversation _fromDbMap(Map<String, dynamic> map) => Conversation(
        id: map['id'] as String,
        title: map['title'] as String,
        messages: (jsonDecode(map['messages'] as String) as List)
            .map((m) => Message.fromJson(m as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.parse(map['createdAt'] as String),
        updatedAt: DateTime.parse(map['updatedAt'] as String),
      );

  /// Close the database
  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null;
  }

  /// DEBUG: Print all conversations
  @visibleForTesting
  Future<void> debugPrintAll() async {
    final db = await database;
    final maps = await db.query(_tableName);
    debugPrint('=== Database Contents (${maps.length} conversations) ===');
    for (final map in maps) {
      debugPrint('  - ${map['id']}: ${map['title']} (${map['updatedAt']})');
    }
  }
}
