
import 'dart:io';

class ExchangeEntity {
  String ? name;
  String ? transactionId;
  List<String> ? exchangeProducts;
  String ? status;
  String ? sellerDisplayName;
  String ? sellerId;
  String ? details;
  List<File> ? images;
  String ? typeOfProduct;
  String ? dealDetails;
  String ? typeOfDeal;
  List<String> ? imageUrls;
  String ? chatId;

  ExchangeEntity({
    required this.name,
    required this.transactionId,
    required this.exchangeProducts,
    required this.status,
    required this.sellerDisplayName,
    required this.sellerId,
    required this.details,
    required this.typeOfProduct,
    required this.images,
    required this.dealDetails,
    required this.typeOfDeal,
    this.imageUrls,
    this.chatId,
  });

}
