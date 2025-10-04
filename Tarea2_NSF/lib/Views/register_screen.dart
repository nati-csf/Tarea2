import 'package:flutter/material.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _loading = false;
  String? _message;

  void _register() async {
    setState(() {
      _loading = true;
      _message = null;
    });

    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() {
        _loading = false;
        _message = "Las contraseñas no coinciden ❌";
      });
      return;
    }

    final authNotifier = ref.read(authProvider.notifier);

    final success = await authNotifier.apiService.register(
      _usernameController.text.trim(),
      _passwordController.text.trim(),
    );

    if (success) {
      final loggedIn = await authNotifier.login(
        _usernameController.text.trim(),
        _passwordController.text.trim(),
      );

      if (loggedIn && mounted) {
        Navigator.pushReplacementNamed(context, "/notes");
      } else {
        setState(() => _message = "Registro exitoso, pero error al iniciar sesión");
      }
    } else {
      setState(() => _message = "Error en el registro ❌");
    }

    setState(() => _loading = false);
  }


 @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Registro")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _usernameController,
              decoration: const InputDecoration(labelText: "Usuario"),
            ),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: "Contraseña"),
              obscureText: true,
            ),
            TextField(
              controller: _confirmPasswordController,
              decoration: const InputDecoration(labelText: "Confirmar contraseña"),
              obscureText: true,
            ),
            const SizedBox(height: 20),
            if (_message != null)
              Text(
                _message!,
                style: TextStyle(
                  color: _message!.contains("exitoso") ? Colors.green : Colors.red,
                ),
              ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loading ? null : _register,
              child: _loading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text("Registrarse"),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                Navigator.pushReplacementNamed(context, "/login");
              },
              child: const Text("¿Ya tienes cuenta? Inicia sesión"),
            ),
          ],
        ),
      ),
    );
  }
}