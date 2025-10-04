import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';
import '../SQLite/local_db.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';

class ApiService {
  static const String baseUrl = "http://localhost:4000/api";
  static const _storage = FlutterSecureStorage();
  String? _token;

  void setToken(String token) {
    _token = token;
    _storage.write(key: "token", value: token);
  }

  Future<bool> register(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/register'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"username": username, "password": password}),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        print('Register failed: ${response.statusCode} ${response.body}');
        return false;
      }
    } catch (e) {
      print('Register exception: $e');
      return false;
    }
  }

  Future<String?> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"username": username, "password": password}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final token = data["token"];

        if (token != null) {
        setToken(token);
        print("Token asignado correctamente: $token"); 
        return token;
      } else {
        print("⚠️ Login: No se encontró el token en la respuesta -> $data");
        return null;
      }
    } else {
        print('Login failed: ${response.statusCode} ${response.body}');
      return null;
    }
  } catch (e) {
      print('Login exception: $e');
    return null;
  }
  }

  Future<void> logout() async {
    _token = null;
    await _storage.delete(key: "token");
  }

  Future<bool> hasToken() async {
    _token ??= await _storage.read(key: "token");
    return _token != null;
  }

  Future<String?> getToken() async {
    _token ??= await _storage.read(key: "token");
    return _token;
  }

  Future<List<dynamic>> getNotes() async {
    
    final response = await http.get(
      Uri.parse("$baseUrl/notes"),
      headers: {"Authorization": "Bearer $_token"},
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    } else {
      throw Exception("Error del servidor: ${response.statusCode}");
    }
  }

  Map<String, dynamic> decodeJwtPayload(String token) {
    final parts = token.split('.');
    if (parts.length != 3) {
      throw Exception('Token no válido');
    }
    final payload = parts[1];
    final normalized = base64Url.normalize(payload);
    final payloadMap =
        jsonDecode(utf8.decode(base64Url.decode(normalized)));

    if (payloadMap is! Map<String, dynamic>) {
      throw Exception('Payload inválido');
    }
    return payloadMap;
  }

  Future<Map<String, dynamic>?> getProfileFromToken() async {
  final token = await getToken();
  if (token == null) return null;

  try {
    final payload = decodeJwtPayload(token);
    return payload;
  } catch (e) {
    print("Error decodificando token: $e");
    return null;
  }
  }
  
  Future<bool> createNote(String title, String content, [double? lat, double? lng]) async {
    final connectivity = await Connectivity().checkConnectivity();
    final isOnline = connectivity != ConnectivityResult.none;

    if (isOnline && _token != null) {
      final response = await http.post(
        Uri.parse("$baseUrl/notes"),
        headers: {
          "Authorization": "Bearer $_token",
          "Content-Type": "application/json",
        },
        body: jsonEncode({"title": title, "content": content, "latitude": lat, "longitude": lng}),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final serverNote = jsonDecode(response.body);
        
        await LocalDB.upsertNote({
          "id": serverNote["id"],
          "title": serverNote["title"],
          "content": serverNote["content"],
          "latitude": serverNote["latitude"],
          "longitude": serverNote["longitude"],
          "synced": 1
        });
        return true;
      } else {
        print('Create note failed: ${response.statusCode} ${response.body}');
        return false;
      }
    } else {
      
      await LocalDB.insertNote({
        "title": title,
        "content": content,
        "synced": 0,
      });
      return true;
    }
  }

  Future<bool> updateNote(int id, String title, String content) async {
    final connectivity = await Connectivity().checkConnectivity();
    final isOnline = connectivity != ConnectivityResult.none;

    if (isOnline && _token != null && id > 0) {
      final response = await http.put(
        Uri.parse("$baseUrl/notes/$id"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $_token",
        },
        body: jsonEncode({"title": title, "content": content}),
      );
      if (response.statusCode == 200) {
        await LocalDB.upsertNote({
          "id": id,
          "title": title,
          "content": content,
          "synced": 1
        });
        return true;
      } else {
        print('Update note failed: ${response.statusCode} ${response.body}');
        return false;
      }
    } else {
      
      await LocalDB.updateNote(id, {
        "id": id,
        "title": title,
        "content": content,
        "synced": 0,
      });
      return true;
    }
  }

  Future<bool> deleteNote(int id) async {
    final connectivity = await Connectivity().checkConnectivity();
    final isOnline = connectivity != ConnectivityResult.none;

    if (isOnline && _token != null && id > 0) {
      final response = await http.delete(
        Uri.parse("$baseUrl/notes/$id"),
        headers: {"Authorization": "Bearer $_token"},
      );
      if (response.statusCode == 200) {
        await LocalDB.deleteNote(id);
        return true;
      } else {
        print('Delete note failed: ${response.statusCode} ${response.body}');
        return false;
      }
    } else {
      
      await LocalDB.deleteNote(id);
      return true;
    }
  }

  Future<void> syncPendingNotes() async {
    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity == ConnectivityResult.none || _token == null) return;

    final pending = await LocalDB.getPendingNotes();
    for (var note in pending) {
      final localId = note['id'];
      try {
        final response = await http.post(
          Uri.parse("$baseUrl/notes"),
          headers: {
            "Authorization": "Bearer $_token",
            "Content-Type": "application/json",
          },
          body: jsonEncode({"title": note['title'], "content": note['content']}),
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          final serverNote = jsonDecode(response.body);
          final serverId = serverNote['id'] is int ? serverNote['id'] : int.tryParse(serverNote['id'].toString());
          await LocalDB.markAsSynced(localId, newServerId: serverId);
        } else {
          print('sync note failed: ${response.statusCode} ${response.body}');
        }
      } catch (e) {
        print('sync exception: $e');
      }
    }
  }
}

