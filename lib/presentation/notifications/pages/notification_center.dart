import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/data/exchange/models/exchange.dart';
import 'package:paklan/data/in_search_of/models/in_search_of.dart';
import 'package:paklan/data/notifications/models/notification.dart';
import 'package:paklan/data/sell/models/sell.dart';
import 'package:paklan/data/transactions/models/trade_transaction.dart';
import 'package:paklan/data/transactions/models/transaction.dart';
import 'package:paklan/domain/notifications/entity/notification.dart';
import 'package:paklan/domain/notifications/usecases/notification_usecases.dart';
import 'package:paklan/presentation/exchange/pages/exchange_detail.dart';
import 'package:paklan/presentation/help/pages/help_chat_page.dart';
import 'package:paklan/presentation/in_search_of/pages/in_search_of_detail.dart';
import 'package:paklan/presentation/sell/pages/sell_detail.dart';
import 'package:paklan/presentation/transactions/pages/transaction_detail.dart';
import 'package:paklan/presentation/transactions/pages/trade_transaction_detail.dart';
import 'package:paklan/service_locator.dart';

class NotificationCenter extends StatelessWidget {
  const NotificationCenter({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BasicAppbar(
        height: 80,
        title: const Text('Notificaciones'),
        action: TextButton(
          onPressed: () => sl<MarkAllNotificationsReadUseCase>().call(),
          child: const Text('Leer todo'),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: sl<GetNotificationsUseCase>().call(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('No se pudieron cargar las notificaciones'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data!.docs
              .map((d) => NotificationModel.fromSnapshot(d).toEntity())
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          if (items.isEmpty) {
            return const Center(child: Text('No tienes notificaciones'));
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) => _tile(context, items[i]),
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, NotificationEntity n) {
    return ListTile(
      tileColor: n.read ? null : Colors.greenAccent.withValues(alpha: 0.12),
      leading: CircleAvatar(
        backgroundColor: Colors.black12,
        child: Icon(_icon(n.targetType), color: Colors.black87),
      ),
      title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.normal : FontWeight.bold)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(n.body),
          const SizedBox(height: 4),
          Text(DateFormat('dd/MM/yyyy HH:mm').format(n.createdAt),
              style: const TextStyle(fontSize: 11, color: Colors.black54)),
        ],
      ),
      onTap: () => _open(context, n),
    );
  }

  IconData _icon(String type) {
    switch (type) {
      case 'sell':
        return Icons.sell;
      case 'iso':
        return Icons.search;
      case 'exchange':
      case 'trade':
        return Icons.swap_horiz;
      case 'post_removed':
        return Icons.delete_outline;
      case 'help':
        return Icons.support_agent;
      default:
        return Icons.handshake;
    }
  }

  Future<void> _open(BuildContext context, NotificationEntity n) async {
    if (!n.read) sl<MarkNotificationReadUseCase>().call(n.id);
    if (n.targetType == 'help') {
      AppNavigator.push(context, HelpChatPage(caseId: n.targetId));
      return;
    }
    if (n.targetType == 'post_removed') {
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(n.title),
          content: Text(n.body),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Entendido'))],
        ),
      );
      return;
    }
    final result = await sl<GetDeepLinkTargetUseCase>().call(n.targetType, n.targetId);
    if (!context.mounted) return;
    result.fold(
      (error) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error'), behavior: SnackBarBehavior.floating),
      ),
      (data) {
        final map = Map<String, dynamic>.from(data);
        switch (n.targetType) {
          case 'sell':
            AppNavigator.push(context, SellDetail(sellEntity: SellModel.fromMap(map).toEntity()));
            break;
          case 'iso':
            AppNavigator.push(
                context, InSearchOfDetail(isoEntity: InSearchOfModel.fromMap(map).toEntity()));
            break;
          case 'exchange':
            AppNavigator.push(
                context, ExchangeDetail(exchangeEntity: ExchangeModel.fromMap(map).toEntity()));
            break;
          case 'transaction':
            final entity = TransactionModel.fromMap(map).toEntity();
            Navigator.of(context).push(
              CupertinoSheetRoute<void>(
                scrollableBuilder: (context, controller) => TransactionDetail(transaction: entity),
              ),
            );
            break;
          case 'trade':
            AppNavigator.push(context, TradeTransactionDetail(trade: TradeTransactionModel.fromMap(map).toEntity()));
            break;
        }
      },
    );
  }
}
