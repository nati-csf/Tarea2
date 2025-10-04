import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'Views/login_screen.dart';
import 'Views/register_screen.dart';
import 'Views/notes_list_screen.dart';
import 'Views/create_note_screen.dart';
import 'providers/auth_provider.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'SQLite/local_db.dart';
import '../services/api_service.dart';
import '../providers/auth_guard.dart';
import '../providers/auth_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

 final apiService = ApiService();
  final isLoggedIn = await apiService.hasToken();

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);

    return MaterialApp(
      title: 'Notas App',
      theme: ThemeData(primarySwatch: Colors.lightBlue),
      debugShowCheckedModeBanner: false,
      initialRoute: authState.isAuthenticated ? "/notes" : "/login",
      routes: {
        "/login": (context) => const LoginScreen(),
        "/register": (context) => const RegisterScreen(),

        "/notes": (context) => const AuthGuard(child: NotesListScreen()),
        "/create-note": (context) => const AuthGuard(child: CreateNoteScreen()),
      },
    );
  }
}
