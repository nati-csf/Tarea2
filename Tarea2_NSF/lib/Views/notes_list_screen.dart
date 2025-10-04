import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'create_note_screen.dart';
import 'edit_note_screen.dart';
import '/SQLite/local_db.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';

class NotesListScreen extends ConsumerStatefulWidget {
  const NotesListScreen({super.key});

  @override
  ConsumerState<NotesListScreen> createState() => _NotesListScreenState();
}

class _NotesListScreenState extends ConsumerState<NotesListScreen> {

  ApiService? apiService;
  List<dynamic> notes = [];
  bool isLoading = true;
  bool isOffline = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authState = ref.read(authProvider);
      if (authState.isAuthenticated && authState.token != null) {
        apiService = ref.read(apiServiceProvider);
        apiService!.setToken(authState.token!);
        _loadNotes();
        _listenConnectivity();
         _loadUser();
      }
    });
  }
  String? username;
  Future<void> _loadUser() async {
    final authState = ref.read(authProvider);
    if (authState.token != null) {
      try {
        final payload = apiService!.decodeJwtPayload(authState.token!);
        setState(() {
          username = payload["username"] ?? payload["sub"] ?? "Usuario";
        });
      } catch (e) {
        print("Error decodificando token: $e");
      }
    }
  }

  void _listenConnectivity() {
    Connectivity().onConnectivityChanged.listen((result) async {
      if (result != ConnectivityResult.none) {
        setState(() => isOffline = false);
        await apiService?.syncPendingNotes();
        _loadNotes();
      } else {
        setState(() => isOffline = true);
      }
    });
  }

  Future<void> _loadNotes() async {
    try {
      final authState = ref.read(authProvider);
      if (!authState.isAuthenticated || authState.token == null) {
        setState(() {
          isLoading = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("No autenticado. Inicia sesión para ver tus notas.")),
          );
        }
        return;
      }
      apiService = ref.read(apiServiceProvider);
      apiService!.setToken(authState.token!);
      if (isOffline) {
        final localNotes = await LocalDB.getNotes();
        setState(() {
          notes = localNotes;
          isLoading = false;
        });
      } else {
        final data = await apiService!.getNotes();
        await LocalDB.clearAll();
        for (var note in data) {
          await LocalDB.upsertNote({
            "id": note["id"],
            "title": note["title"],
            "latitude": note["latitude"],
            "longitude": note["longitude"],
            "content": note["content"],
            "synced": 1
          });
        }
        final localNotes = await LocalDB.getNotes();
        setState(() {
          notes = localNotes;
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error cargando notas: $e")),
        );
      }
    }
}

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) {
      Navigator.pushReplacementNamed(context, "/login");
    }
  }

Future<void> _getLocation() async {
  try {
    final pos = await LocationService.getCurrentLocation();
    if (!mounted) return;

    if (notes.isNotEmpty) {
      final lastNote = notes.first; 
      await LocalDB.updateNote(lastNote["id"], {
        "latitude": pos?.latitude,
        "longitude": pos?.longitude,
        "synced": 0,
      });
      _loadNotes();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Ubicación guardada en nota '${lastNote["title"]}'")),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No tienes notas para guardar ubicación")),
      );
    }
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Error obteniendo ubicación: $e")),
    );
  }
}


  @override
  Widget build(BuildContext context) {
  final authState = ref.watch(authProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text("Hola, ${username ?? 'Usuario'}"),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          )
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : notes.isEmpty
              ? const Center(child: Text("No tienes notas todavía 📭"))
              : ListView.builder(
                  itemCount: notes.length,
                  itemBuilder: (context, index) {
                    final note = notes[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          vertical: 6, horizontal: 12),
                      child: ListTile(
                        title: Text(note["title"]),
                        subtitle:  Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(note["content"] ?? ""),
                            if (note["latitude"] != null && note["longitude"] != null)
                              Text(
                                "📍 ${note["latitude"]}, ${note["longitude"]}",
                                style: const TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Color.fromARGB(255, 149, 33, 243)),
                              onPressed: () async {
                                final updated = await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => EditNoteScreen(
                                      noteId: note["id"],
                                      currentTitle: note["title"],
                                      currentContent: note["content"],
                                    ),
                                  ),
                                );
                                if (updated == true) _loadNotes();
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Color.fromARGB(255, 155, 54, 244)),
                              onPressed: () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: const Text("Eliminar nota"),
                                    content: const Text(
                                        "¿Seguro que deseas eliminar esta nota?"),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text("Cancelar"),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text("Eliminar"),
                                      ),
                                    ],
                                  ),
                                );

                                if (confirm == true) {
                  final success =
                    await apiService?.deleteNote(note["id"]);
                                  if (success == true) {
                                    _loadNotes();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text("Nota eliminada ✅")),
                                    );
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text("Error al eliminar ❌")),
                                    );
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: "addNote",
            onPressed: () async {
              final created = await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CreateNoteScreen()),
              );
              if (created == true) _loadNotes();
            },
            child: const Icon(Icons.add),
          ),
          const SizedBox(height: 10),
          FloatingActionButton(
            heroTag: "location",
            backgroundColor: const Color.fromARGB(255, 129, 76, 175),
            onPressed: _getLocation,
            child: const Icon(Icons.location_on),
          ),
        ],
      ),
    );
  }
}
