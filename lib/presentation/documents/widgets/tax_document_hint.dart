import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/presentation/documents/pages/my_documents_page.dart';

/// Floating reminder shown to users without an uploaded Constancia de Situación Fiscal.
class TaxDocumentHint extends StatefulWidget {
  const TaxDocumentHint({super.key});

  @override
  State<TaxDocumentHint> createState() => _TaxDocumentHintState();
}

class _TaxDocumentHintState extends State<TaxDocumentHint> {
  bool _dismissed = false;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _stream;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      _stream = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('document')
          .limit(1)
          .snapshots();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed || _stream == null) return const SizedBox.shrink();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isNotEmpty) {
          return const SizedBox.shrink();
        }
        return Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(12),
          color: Colors.amber.shade100,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => AppNavigator.push(context, const MyDocumentsPage()),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Colors.orange),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Recuerda subir tu constancia antes de hacer una venta para reducir el cobro de impuestos',
                      style: TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _dismissed = true),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
