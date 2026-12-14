class NewTradeTransactionModel {
  String name;
  String status;
  String details;
  String traderAId;
  String traderADisplayName;
  String traderBId;
  String traderBDisplayName;
  bool traderAConfirmation;
  bool traderBConfirmation;
  List<String> itemsWanted;
  List<String> itemsReceiving;
  String productOffered;
  double? money;
  List<String> imageUrls;
  String? exchangeId;

  NewTradeTransactionModel({
    required this.name,
    required this.status,
    required this.details,
    required this.traderAId,
    required this.traderADisplayName,
    required this.traderBId,
    required this.traderBDisplayName,
    required this.traderAConfirmation,
    required this.traderBConfirmation,
    required this.itemsWanted,
    required this.itemsReceiving,
    required this.productOffered,
    required this.imageUrls,
    this.money,
    this.exchangeId,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'status': status,
        'details': details,
        'traderAId': traderAId,
        'traderADisplayName': traderADisplayName,
        'traderBId': traderBId,
        'traderBDisplayName': traderBDisplayName,
        'traderAConfirmation': traderAConfirmation,
        'traderBConfirmation': traderBConfirmation,
        'itemsWanted': itemsWanted,
        'itemsReceiving': itemsReceiving,
        'productOffered': productOffered,
        'money': money,
        'imageUrls': imageUrls,
        'exchangeId': exchangeId,
        'traderASent': false,
        'traderBSent': false,
      };
}
