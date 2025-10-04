import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class LocalDB {
  static Database? _db;

  static Future<void> initDB() async {
    if (kIsWeb) return;
    if (_db != null) return;
    final path = join(await getDatabasesPath(), 'notes.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE notes (
            id INTEGER PRIMARY KEY,
            title TEXT,
            content TEXT,
            latitude REAL,
            longitude REAL,
            synced INTEGER DEFAULT 0
          )
        ''');
      },
    );
  }

  static Future<List<Map<String, dynamic>>> _webReadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('notes') ?? [];
    return list.map((s) {
      final m = Map<String, dynamic>.from(jsonDecode(s));
      m['id'] = m['id'] is int ? m['id'] : (m['id'] != null ? int.tryParse(m['id'].toString()) : null);
      m['synced'] = m['synced'] is int ? m['synced'] : (m['synced'] != null ? int.tryParse(m['synced'].toString()) : 0);
      return m;
    }).toList();
  }

  static Future<void> _webWriteAll(List<Map<String, dynamic>> notes) async {
    final prefs = await SharedPreferences.getInstance();
    final list = notes.map((m) => jsonEncode(m)).toList();
    await prefs.setStringList('notes', list);
  }

  static Future<void> upsertNote(Map<String, dynamic> note) async {
    if (kIsWeb) {
      final notes = await _webReadAll();
      final int? id = note['id'] is int ? note['id'] : (note['id'] != null ? int.tryParse(note['id'].toString()) : null);
      bool replaced = false;
      if (id != null) {
        for (var i = 0; i < notes.length; i++) {
          if (notes[i]['id'] == id) {
            notes[i] = {
              'id': id,
              'title': note['title'] ?? notes[i]['title'],
              'content': note['content'] ?? notes[i]['content'],
              'synced': note['synced'] ?? notes[i]['synced'] ?? 1,
            };
            replaced = true;
            break;
          }
        }
      }
      if (!replaced) {
        final newId = id ?? -DateTime.now().millisecondsSinceEpoch;
        notes.add({
          'id': newId,
          'title': note['title'] ?? '',
          'content': note['content'] ?? '',
          'latitude': note['latitude'] ?? '',
          'longitude': note['longitude'] ?? '',
          'synced': note['synced'] ?? 0,
        });
      }
      await _webWriteAll(notes);
    } else {
      final db = _db ?? (await (() async { await initDB(); return _db!; })());
      await db.insert('notes', {
        "id": note['id'],
        "title": note['title'],
        "content": note['content'],
        "latitude": note['latitude'],
        "longitude": note['longitude'],
        "synced": note['synced'] ?? 1
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  static Future<int> insertNote(Map<String, dynamic> note) async {
    if (kIsWeb) {
      final notes = await _webReadAll();
      final newId = -DateTime.now().millisecondsSinceEpoch;
      final entry = {
        'id': newId,
        'title': note['title'] ?? '',
        'content': note['content'] ?? '',
        'latitude': note['latitude'] ?? '',
        'longitude': note['longitude'] ?? '',
        'synced': note['synced'] ?? 0,
      };
      notes.add(entry);
      await _webWriteAll(notes);
      return newId;
    } else {
      final db = _db ?? (await (() async { await initDB(); return _db!; })());
      final id = await db.insert('notes', {
        "title": note['title'],
        "content": note['content'],
        'latitude': note['latitude'] ?? '',
        'longitude': note['longitude'] ?? '',
        "synced": note['synced'] ?? 0
      });
      return id;
    }
  }

  static Future<List<Map<String, dynamic>>> getNotes() async {
    if (kIsWeb) {
      final notes = await _webReadAll();
      notes.sort((a, b) => (b['id'] as int).abs().compareTo((a['id'] as int).abs()));
      return notes;
    } else {
      final db = _db ?? (await (() async { await initDB(); return _db!; })());
      return await db.query('notes', orderBy: 'id DESC');
    }
  }

  static Future<void> updateNote(int id, Map<String, dynamic> note) async {
    if (kIsWeb) {
      final notes = await _webReadAll();
      for (var i = 0; i < notes.length; i++) {
        if (notes[i]['id'] == id) {
          notes[i] = {
            'id': id,
            'title': note['title'] ?? notes[i]['title'],
            'content': note['content'] ?? notes[i]['content'],
            'synced': note['synced'] ?? notes[i]['synced'] ?? 0,
          };
          break;
        }
      }
      await _webWriteAll(notes);
    } else {
      final db = _db ?? (await (() async { await initDB(); return _db!; })());
      await db.update('notes', note, where: "id = ?", whereArgs: [id]);
    }
  }

  static Future<void> deleteNote(int id) async {
    if (kIsWeb) {
      final notes = await _webReadAll();
      notes.removeWhere((n) => n['id'] == id);
      await _webWriteAll(notes);
    } else {
      final db = _db ?? (await (() async { await initDB(); return _db!; })());
      await db.delete('notes', where: "id = ?", whereArgs: [id]);
    }
  }

  static Future<List<Map<String, dynamic>>> getPendingNotes() async {
    if (kIsWeb) {
      final notes = await _webReadAll();
      return notes.where((n) => (n['synced'] ?? 0) == 0).toList();
    } else {
      final db = _db ?? (await (() async { await initDB(); return _db!; })());
      return await db.query('notes', where: "synced = ?", whereArgs: [0]);
    }
  }

  static Future<void> markAsSynced(int localId, {int? newServerId}) async {
    if (kIsWeb) {
      final notes = await _webReadAll();
      for (var i = 0; i < notes.length; i++) {
        if (notes[i]['id'] == localId) {
          final updated = {
            'id': newServerId ?? notes[i]['id'],
            'title': notes[i]['title'],
            'content': notes[i]['content'],
            'synced': 1
          };
          notes[i] = updated;
          break;
        }
      }
      await _webWriteAll(notes);
    } else {
      final db = _db ?? (await (() async { await initDB(); return _db!; })());
      if (newServerId != null) {
        final rows = await db.query('notes', where: 'id = ?', whereArgs: [localId]);
        if (rows.isNotEmpty) {
          final row = rows.first;
          await db.insert('notes', {
            'id': newServerId,
            'title': row['title'],
            'content': row['content'],
            'synced': 1
          }, conflictAlgorithm: ConflictAlgorithm.replace);
          await db.delete('notes', where: 'id = ?', whereArgs: [localId]);
        }
      } else {
        await db.update('notes', {'synced': 1}, where: "id = ?", whereArgs: [localId]);
      }
    }
  }

  static Future<void> clearAll() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('notes');
    } else {
      final db = _db ?? (await (() async { await initDB(); return _db!; })());
      await db.delete('notes');
    }
  }
}
