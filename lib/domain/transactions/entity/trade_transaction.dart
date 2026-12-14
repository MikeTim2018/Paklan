class TradeTransactionEntity {
  final String transactionId;
  final String name;
  final String status;
  final String details;
  final String traderAId;
  final String traderADisplayName;
  final String traderBId;
  final String traderBDisplayName;
  final List<String> itemsWanted;
  final List<String> itemsReceiving;
  final String productOffered;
  final double? money;
  final List<String> imageUrls;
  final String? exchangeId;
  final bool traderAConfirmation;
  final bool traderBConfirmation;
  final bool traderASent;
  final bool traderBSent;

  TradeTransactionEntity({
    required this.transactionId,
    required this.name,
    required this.status,
    required this.details,
    required this.traderAId,
    required this.traderADisplayName,
    required this.traderBId,
    required this.traderBDisplayName,
    required this.itemsWanted,
    required this.itemsReceiving,
    required this.productOffered,
    required this.imageUrls,
    this.money,
    this.exchangeId,
    this.traderAConfirmation = false,
    this.traderBConfirmation = false,
    this.traderASent = false,
    this.traderBSent = false,
  });
}
