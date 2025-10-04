import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';


class EditNoteScreen extends ConsumerStatefulWidget {
  final int noteId;
  final String currentTitle;
  final String currentContent;

  const EditNoteScreen({
    super.key,
    required this.noteId,
    required this.currentTitle,
    required this.currentContent,
  });

  @override
  ConsumerState<EditNoteScreen> createState() => _EditNoteScreenState();
}

class _EditNoteScreenState extends ConsumerState<EditNoteScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.currentTitle;
    _contentController.text = widget.currentContent;
  }

  Future<void> _updateNote() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isSaving = true);

    final apiService = ref.read(apiServiceProvider);

    try {
      final success = await apiService.updateNote(
        widget.noteId,
        _titleController.text.trim(),
        _contentController.text.trim(),
      );
      if (success && mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error al actualizar nota: $e")),
      );
    } finally {
      setState(() => isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Editar Nota")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: "Título"),
                validator: (v) =>
                    v == null || v.isEmpty ? "Campo requerido" : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _contentController,
                decoration: const InputDecoration(labelText: "Contenido"),
                maxLines: 5,
                validator: (v) =>
                    v == null || v.isEmpty ? "Campo requerido" : null,
              ),
              const SizedBox(height: 20),
              isSaving
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                      onPressed: _updateNote,
                      child: const Text("Guardar cambios"),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
