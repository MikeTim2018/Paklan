
import 'dart:io';

class SellEntity {
  String ? name;
  String ? transactionId;
  String ? price;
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

  SellEntity({
    required this.name,
    required this.transactionId,
    required this.price,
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
