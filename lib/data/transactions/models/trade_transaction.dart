import 'package:paklan/domain/transactions/entity/trade_transaction.dart';

class TradeTransactionModel {
  final Map<String, dynamic> map;
  TradeTransactionModel(this.map);

  factory TradeTransactionModel.fromMap(Map<String, dynamic> map) => TradeTransactionModel(map);

  TradeTransactionEntity toEntity() => TradeTransactionEntity(
        transactionId: map['transactionId'] ?? '',
        name: map['name'] ?? '',
        status: map['status'] ?? '',
        details: map['details'] ?? '',
        traderAId: map['traderAId'] ?? '',
        traderADisplayName: map['traderADisplayName'] ?? '',
        traderBId: map['traderBId'] ?? '',
        traderBDisplayName: map['traderBDisplayName'] ?? '',
        itemsWanted: List<String>.from(map['itemsWanted'] ?? []),
        itemsReceiving: List<String>.from(map['itemsReceiving'] ?? []),
        productOffered: map['productOffered'] ?? '',
        money: (map['money'] as num?)?.toDouble(),
        imageUrls: List<String>.from(map['imageUrls'] ?? []),
        exchangeId: map['exchangeId'] as String?,
        traderAConfirmation: map['traderAConfirmation'] ?? false,
        traderBConfirmation: map['traderBConfirmation'] ?? false,
        traderASent: map['traderASent'] ?? false,
        traderBSent: map['traderBSent'] ?? false,
      );
}
