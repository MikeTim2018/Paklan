import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/data/help/help_service.dart';
import 'package:paklan/presentation/help/pages/help_chat_page.dart';

/// Cards of help cases: the signed-in user's own, or every case when [staff] is true.
class HelpCasesList extends StatefulWidget {
  final bool staff;
  const HelpCasesList({super.key, this.staff = false});

  @override
  State<HelpCasesList> createState() => _HelpCasesListState();
}

class _HelpCasesListState extends State<HelpCasesList> {
  final HelpService _service = HelpService();
  late final Stream<List<HelpCase>> _stream = widget.staff
      ? _service.watchAllCases()
      : _service.watchMyCases(FirebaseAuth.instance.currentUser?.uid ?? '');

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<HelpCase>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) return const Center(child: Text('No se pudieron cargar los casos'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final cases = snap.data!;
        if (cases.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                widget.staff
                    ? 'No hay casos de ayuda.'
                    : 'Aún no has reportado casos.\nUsa el ícono de ayuda dentro de una transacción para contactar a Administración.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: cases.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, i) => _CaseCard(helpCase: cases[i], staff: widget.staff),
        );
      },
    );
  }
}

class _CaseCard extends StatelessWidget {
  final HelpCase helpCase;
  final bool staff;
  const _CaseCard({required this.helpCase, required this.staff});

  @override
  Widget build(BuildContext context) {
    final unread = staff ? helpCase.unreadForAdmin : helpCase.unreadForUser;
    final kindLabel = helpCase.kind == 'trade' ? 'Trueque' : 'Trato';
    final date = helpCase.updatedAt == null ? '' : DateFormat('dd/MM/yy HH:mm').format(helpCase.updatedAt!);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => AppNavigator.push(context, HelpChatPage(caseId: helpCase.id, staff: staff)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      helpCase.transactionName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (unread)
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                    ),
                  _StatusChip(open: helpCase.isOpen),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                staff ? '${helpCase.userName} · $kindLabel' : '$kindLabel · ID ${helpCase.transactionId}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Text(
                helpCase.lastMessage,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: unread ? FontWeight.w600 : FontWeight.normal),
              ),
              if (date.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(date, style: const TextStyle(fontSize: 11, color: Colors.black45)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final bool open;
  const _StatusChip({required this.open});

  @override
  Widget build(BuildContext context) {
    final color = open ? Colors.green.shade700 : Colors.grey.shade700;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
      child: Text(open ? 'Abierto' : 'Cerrado',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
    );
  }
}
