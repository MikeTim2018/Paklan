import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/data/help/help_service.dart';
import 'package:paklan/presentation/help/pages/help_chat_page.dart';
import 'package:paklan/presentation/help/pages/help_new_case_page.dart';

/// Help icon for a transaction: opens its existing open case, or starts a new one.
class HelpButton extends StatefulWidget {
  /// 'deal' or 'trade'.
  final String kind;
  final String transactionId;
  final String transactionName;
  const HelpButton({
    super.key,
    required this.kind,
    required this.transactionId,
    required this.transactionName,
  });

  @override
  State<HelpButton> createState() => _HelpButtonState();
}

class _HelpButtonState extends State<HelpButton> {
  bool _loading = false;

  Future<void> _open() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || _loading) return;
    setState(() => _loading = true);
    String? caseId;
    try {
      caseId = await HelpService().findOpenCase(uid, widget.transactionId);
    } catch (_) {
      caseId = null;
    }
    if (!mounted) return;
    setState(() => _loading = false);
    AppNavigator.push(
      context,
      caseId != null
          ? HelpChatPage(caseId: caseId)
          : HelpNewCasePage(
              kind: widget.kind,
              transactionId: widget.transactionId,
              transactionName: widget.transactionName,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Ayuda',
      onPressed: _open,
      icon: _loading
          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.help_outline),
    );
  }
}
