import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';

const String termsVersion = '2026-12-16';

/// Shows the Términos y condiciones. With [onAccept] it becomes the acceptance screen
/// (checkbox + buttons); without it it is a read-only page opened from the menu.
class TermsPage extends StatefulWidget {
  final Future<void> Function()? onAccept;
  final VoidCallback? onDecline;
  const TermsPage({super.key, this.onAccept, this.onDecline});

  @override
  State<TermsPage> createState() => _TermsPageState();
}

class _TermsPageState extends State<TermsPage> {
  late final Future<String> _text = rootBundle.loadString('docs/terminos_y_condiciones.md');
  bool _checked = false;
  bool _saving = false;

  bool get _acceptance => widget.onAccept != null;

  Future<void> _accept() async {
    setState(() => _saving = true);
    try {
      await widget.onAccept!();
    } catch (e) {
      debugPrint('Terms acceptance failed: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar tu aceptación. Intenta de nuevo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_acceptance,
      child: Scaffold(
        appBar: BasicAppbar(
          hideBack: _acceptance,
          title: const Text('Términos y condiciones'),
        ),
        body: Column(
          children: [
            Expanded(
              child: FutureBuilder<String>(
                future: _text,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError || snap.data == null) {
                    return const Center(child: Text('No se pudieron cargar los términos.'));
                  }
                  return Markdown(
                    data: snap.data!,
                    padding: const EdgeInsets.all(16),
                  );
                },
              ),
            ),
            if (_acceptance) _acceptanceBar(),
          ],
        ),
      ),
    );
  }

  Widget _acceptanceBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 6)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _checked,
              onChanged: _saving ? null : (v) => setState(() => _checked = v ?? false),
              title: const Text(
                'Soy mexicano, mayor de 18 años, y he leído y acepto los Términos y Condiciones.',
                style: TextStyle(fontSize: 13),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : widget.onDecline,
                    child: const Text('No acepto'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryButton),
                    onPressed: _checked && !_saving ? _accept : null,
                    child: _saving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Aceptar', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
