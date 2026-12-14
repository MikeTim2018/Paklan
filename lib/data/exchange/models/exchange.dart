
import 'dart:convert';
import 'dart:io';

import 'package:paklan/domain/exchange/entity/exchange.dart';

class ExchangeModel {
  String ? name;
  String ? transactionId;
  List<String> ? exchangeProducts;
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

  ExchangeModel({
    required this.name,
    required this.exchangeProducts,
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
      'exchangeProducts': exchangeProducts,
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

  factory ExchangeModel.fromMap(Map<String, dynamic> map) {
    return ExchangeModel(
      name: map['name'] as String,
      exchangeProducts: List<String>.from(map['exchangeProducts'] ?? []),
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

  factory ExchangeModel.fromJson(String source) => ExchangeModel.fromMap(json.decode(source) as Map<String, dynamic>);
}

extension UserXModel on ExchangeModel {
  ExchangeEntity toEntity() {
    return ExchangeEntity(
      name: name,
      transactionId: transactionId,
      exchangeProducts: exchangeProducts,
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
