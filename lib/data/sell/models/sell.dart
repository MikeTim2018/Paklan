
import 'dart:convert';
import 'dart:io';

import 'package:paklan/domain/sell/entity/sell.dart';

class SellModel {
  String ? name;
  String ? transactionId;
  String ? price;
  String ? status;
  String ? sellerDisplayName;
  String ? sellerId;
  String ? details;
  List<File> ? images;
  List<String> ? imageUrls;
  String ? typeOfProduct;
  String ? dealDetails;
  String ? typeOfDeal;
  String ? chatId;

  SellModel({
    required this.name,
    required this.price,
    required this.status,
    required this.sellerDisplayName,
    required this.sellerId,
    required this.details,
    required this.typeOfProduct,
    required this.images,
    required this.dealDetails,
    required this.typeOfDeal,
    this.transactionId,
    this.chatId,
    this.imageUrls
  });

Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'name': name,
      'transactionId': transactionId,
      'price': price,
      'status': status,
      'buyerDisplayName': sellerDisplayName,
      'buyerId': sellerId,
      'details': details,
      'dealDetails': dealDetails,
      'typeOfProduct': typeOfProduct,
      'imageUrls': imageUrls,
      'typeOfDeal': typeOfDeal,
      'chatId': chatId,
    };
  }

  factory SellModel.fromMap(Map<String, dynamic> map) {
    return SellModel(
      name: map['name'] as String,
      price: map['price'] as String,
      transactionId: map['transactionId'] ?? '',
      status: map['status'] as String,
      details: map['details'] ?? '',
      sellerId: map['sellerId'] ?? '',
      images:  List<File>.empty(),
      dealDetails: map['dealDetails'] as String,
      typeOfProduct: map['typeOfProduct'] as String,
      sellerDisplayName: map['sellerDisplayName'] ?? '?????',
      imageUrls: List<String>.from(map['imageUrls'] ?? []),
      typeOfDeal: map['typeOfDeal'] as String,
      chatId: map['chatId'] as String?,
    );
  }
  

  String toJson() => json.encode(toMap());

  factory SellModel.fromJson(String source) => SellModel.fromMap(json.decode(source) as Map<String, dynamic>);
}

extension UserXModel on SellModel {
  SellEntity toEntity() {
    return SellEntity(
      name: name,
      transactionId: transactionId,
      price: price,
      details: details,
      sellerId: sellerId,
      status: status,
      sellerDisplayName: sellerDisplayName, 
      typeOfProduct: typeOfProduct,
      dealDetails: dealDetails,
      images: images,
      imageUrls: imageUrls,
      typeOfDeal: typeOfDeal,
      chatId: chatId
    );
  }
}
