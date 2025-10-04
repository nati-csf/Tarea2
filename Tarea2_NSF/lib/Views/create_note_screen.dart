import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_service.dart';
import '../providers/auth_provider.dart';
import '../services/location_service.dart';


class CreateNoteScreen extends ConsumerStatefulWidget {
  const CreateNoteScreen({super.key});

  @override
  ConsumerState<CreateNoteScreen> createState() => _CreateNoteScreenState();
}

class _CreateNoteScreenState extends ConsumerState<CreateNoteScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  bool isSaving = false;

  Future<void> _createNote() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isSaving = true);

    final apiService = ref.read(apiServiceProvider);

    try {
      final pos = await LocationService.getCurrentLocation();

      final latitude = pos?.latitude ?? 0.0;
      final longitude = pos?.longitude ?? 0.0;

      await apiService.createNote(
        _titleController.text.trim(),
        _contentController.text.trim(),
        latitude,
        longitude,
);
      if (!mounted) return;
        Navigator.pop(context, true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error al crear nota: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Nueva Nota")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: "Título"),
                validator: (value) =>
                    value!.isEmpty ? "El título es obligatorio" : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _contentController,
                decoration: const InputDecoration(labelText: "Contenido"),
                maxLines: 5,
                validator: (value) =>
                    value!.isEmpty ? "El contenido es obligatorio" : null,
              ),
              const SizedBox(height: 24),
              isSaving
                  ? const CircularProgressIndicator()
                  : ElevatedButton.icon(
                      onPressed: _createNote,
                      icon: const Icon(Icons.save),
                      label: const Text("Guardar"),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
