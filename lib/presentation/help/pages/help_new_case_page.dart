import 'package:flutter/material.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/data/help/help_service.dart';
import 'package:paklan/presentation/help/pages/help_chat_page.dart';

/// First message of a new help case about a transaction.
class HelpNewCasePage extends StatefulWidget {
  final String kind;
  final String transactionId;
  final String transactionName;
  const HelpNewCasePage({
    super.key,
    required this.kind,
    required this.transactionId,
    required this.transactionName,
  });

  @override
  State<HelpNewCasePage> createState() => _HelpNewCasePageState();
}

class _HelpNewCasePageState extends State<HelpNewCasePage> {
  final TextEditingController _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.length < 5) {
      _toast('Describe brevemente tu problema.');
      return;
    }
    setState(() => _sending = true);
    try {
      final caseId = await HelpService().openCase(
        kind: widget.kind,
        transactionId: widget.transactionId,
        message: text,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => HelpChatPage(caseId: caseId)));
    } on HelpException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BasicAppbar(height: 80, title: Text('Pedir ayuda')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.transactionName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('ID ${widget.transactionId}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 16),
            const Text('Cuéntanos qué pasó y Administración te responderá en este chat.'),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              minLines: 4,
              maxLines: 8,
              maxLength: 2000,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Describe tu problema',
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _sending ? null : _submit,
                child: _sending
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Enviar a Administración'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
