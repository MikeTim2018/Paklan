import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:url_launcher/url_launcher.dart';

class MyDocumentsPage extends StatefulWidget {
  const MyDocumentsPage({super.key});

  @override
  State<MyDocumentsPage> createState() => _MyDocumentsPageState();
}

class _MyDocumentsPageState extends State<MyDocumentsPage> {
  static const _maxBytes = 5 * 1024 * 1024;
  bool _uploading = false;

  Future<void> _pickAndUpload() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg'],
    );
    if (file == null) return;

    final extension = file.name.split('.').last.toLowerCase();
    if (!['pdf', 'jpg', 'jpeg'].contains(extension)) {
      _showInvalid('Solo se permiten archivos .pdf o .jpg');
      return;
    }

    setState(() => _uploading = true);
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length > _maxBytes) {
        _showInvalid('El archivo no debe superar 5 MB');
        return;
      }
      await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('process_tax_document')
          .call({'fileName': file.name, 'data': base64Encode(bytes)});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Documento validado correctamente')),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      _showInvalid(e.code == 'invalid-argument'
          ? 'Documento inválido'
          : (e.message ?? 'Ocurrió un error al procesar el documento'));
    } catch (_) {
      _showInvalid('Ocurrió un error al procesar el documento');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _showInvalid(String message) {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        icon: const Icon(Icons.error_outline, color: Colors.red, size: 40),
        title: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Aceptar', style: TextStyle(color: Colors.white))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: const BasicAppbar(height: 80, title: Text('Mis Documentos')),
      body: uid == null
          ? const Center(child: Text('Inicia sesión para ver tus documentos'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _uploadCard(),
                const SizedBox(height: 16),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .doc(uid)
                      .collection('document')
                      .orderBy('uploadedAt', descending: true)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Text('No se pudieron cargar tus documentos');
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = snapshot.data!.docs;
                    if (docs.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.only(top: 24),
                        child: Center(child: Text('Aún no has subido documentos')),
                      );
                    }
                    return Column(children: docs.map((d) => _documentCard(d.data())).toList());
                  },
                ),
              ],
            ),
    );
  }

  Widget _uploadCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Constancia de Situación Fiscal',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text(
              'Sube tu constancia del SAT (.pdf o .jpg, máx. 5 MB) para validar tu RFC como vendedor.',
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _uploading ? null : _pickAndUpload,
                icon: _uploading
                    ? const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.upload_file),
                label: Text(_uploading ? 'Validando...' : 'Subir documento', style: TextStyle(color: Colors.white),),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _documentCard(Map<String, dynamic> d) {
    final name = [d['Nombre(s)'], d['Primer Apellido'], d['Segundo Apellido']]
        .where((e) => e != null && e.toString().isNotEmpty)
        .join(' ');
    final changed = d['Fecha de último cambio de estado'];
    final changedText = changed is Timestamp ? DateFormat('dd/MM/yyyy').format(changed.toDate()) : '-';
    final url = d['Documento_Original']?.toString();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.verified, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(d['Documento']?.toString() ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _row('RFC', d['RFC']),
            _row('CURP', d['CURP']),
            _row('Nombre', name),
            _row('Inicio de operaciones', d['Fecha de inicio de operaciones']),
            _row('Estatus en el padrón', d['Estatus en el padrón']),
            _row('Último cambio de estado', changedText),
            if (url != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Ver original', style: TextStyle(color: Colors.white),),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 150, child: Text(label, style: const TextStyle(color: Colors.black54))),
          Expanded(child: Text(value?.toString() ?? '-')),
        ],
      ),
    );
  }
}
