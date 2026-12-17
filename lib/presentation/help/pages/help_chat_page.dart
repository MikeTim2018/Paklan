import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/common/bloc/button/button_state_cubit.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/data/help/help_service.dart';
import 'package:paklan/presentation/chat/widgets/chat_input_with_emoji.dart';
import 'package:paklan/presentation/chat/widgets/chat_view.dart';

/// Chat between a user and Administración about a transaction.
/// With [staff] true the viewer answers as Administración.
class HelpChatPage extends StatefulWidget {
  final String caseId;
  final bool staff;
  const HelpChatPage({super.key, required this.caseId, this.staff = false});

  @override
  State<HelpChatPage> createState() => _HelpChatPageState();
}

class _HelpChatPageState extends State<HelpChatPage> {
  final HelpService _service = HelpService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  late final Stream<HelpCase> _case = _service.watchCase(widget.caseId);
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _messages = _service.watchMessages(widget.caseId);
  bool _sending = false;
  int _lastCount = 0;

  @override
  void initState() {
    super.initState();
    _service.markRead(widget.caseId).catchError((_) => <String, dynamic>{});
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _service.sendMessage(widget.caseId, text);
      _controller.clear();
    } on HelpException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleStatus(HelpCase c) async {
    try {
      await _service.setStatus(c.id, open: !c.isOpen);
    } on HelpException catch (e) {
      _toast(e.message);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return StreamBuilder<HelpCase>(
      stream: _case,
      builder: (context, caseSnap) {
        final helpCase = caseSnap.data;
        return Scaffold(
          appBar: BasicAppbar(
            height: 80,
            title: Text(helpCase?.transactionName ?? 'Ayuda', overflow: TextOverflow.ellipsis),
            action: helpCase != null && widget.staff
                ? IconButton(
                    tooltip: helpCase.isOpen ? 'Cerrar caso' : 'Reabrir caso',
                    onPressed: () => _toggleStatus(helpCase),
                    icon: Icon(helpCase.isOpen ? Icons.check_circle_outline : Icons.lock_open),
                  )
                : null,
          ),
          body: Column(
            children: [
              if (helpCase != null) _header(helpCase),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _messages,
                  builder: (context, snap) {
                    if (snap.hasError) return const Center(child: Text('Error al cargar mensajes'));
                    if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                    final docs = snap.data!.docs;
                    if (docs.length != _lastCount) {
                      _lastCount = docs.length;
                      _scrollToEnd();
                      if (docs.isNotEmpty) {
                        final last = docs.last.data()['senderRole'];
                        final incoming = widget.staff ? last == 'user' : last == 'admin';
                        if (incoming) _service.markRead(widget.caseId).catchError((_) => <String, dynamic>{});
                      }
                    }
                    return ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      itemCount: docs.length,
                      itemBuilder: (context, i) {
                        final data = docs[i].data();
                        final role = data['senderRole'];
                        final mine = widget.staff ? role == 'admin' : data['senderId'] == uid;
                        return MessageBubbleWithReadReceipt(
                          text: (data['message'] ?? '').toString(),
                          isMe: mine,
                          createdTime: data['createdTime'],
                          senderName: (data['senderName'] ?? '').toString(),
                        );
                      },
                    );
                  },
                ),
              ),
              if (helpCase != null && !helpCase.isOpen && !widget.staff)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Este caso está cerrado. Si necesitas más ayuda, abre un nuevo caso desde la transacción.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54),
                  ),
                )
              else
                SafeArea(
                  top: false,
                  child: BlocProvider(
                    create: (_) => ButtonStateCubit(),
                    child: ChatInputWithEmoji(
                      messageController: _controller,
                      onSend: _send,
                      hintText: widget.staff ? 'Responder como Administración' : 'Escribe a Administración',
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _header(HelpCase c) {
    final kindLabel = c.kind == 'trade' ? 'Trueque' : 'Trato';
    return Container(
      width: double.infinity,
      color: Colors.grey.shade100,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.staff
                  ? '${c.userName} · $kindLabel ${c.transactionId}'
                  : '$kindLabel · ID ${c.transactionId}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            c.isOpen ? 'Abierto' : 'Cerrado',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.isOpen ? Colors.green.shade700 : Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }
}
