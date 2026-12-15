
import 'dart:convert';
import 'package:paklan/domain/common/entity/buyer.dart';

class BuyerModel {
  final int totalRatingSum;
  final int totalRatingCount;
  final double averageRating;
  final String lastRatingMessage;
  final String updatedDate;
  final String transactionId;
  

  BuyerModel({
    required this.totalRatingSum,
    required this.transactionId,
    required this.totalRatingCount,
    required this.averageRating,
    required this.lastRatingMessage,
    required this.updatedDate,
  });

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'totalRatingSum': totalRatingSum,
      'transactionId': transactionId,
      'totalRatingCount': totalRatingCount,
      'averageRating': averageRating,
      'lastRatingMessage': lastRatingMessage,
      'updatedDate': updatedDate,
    };
  }

  factory BuyerModel.fromMap(Map<String, dynamic> map) {
    return BuyerModel(
      totalRatingSum: (map['totalRatingSum'] as num?)?.toInt() ?? 0,
      transactionId: map['transactionId'] ?? '',
      totalRatingCount: ((map['totalRatingCount'] ?? map['ratingCount']) as num?)?.toInt() ?? 0,
      averageRating: (map['averageRating'] as num?)?.toDouble() ?? 0.0,
      lastRatingMessage: map['lastRatingMessage'] ?? '',
      updatedDate: map['updatedDate']?.toString() ?? ''
    );
  }
  

  String toJson() => json.encode(toMap());

  factory BuyerModel.fromJson(String source) => BuyerModel.fromMap(json.decode(source) as Map<String, dynamic>);
}

extension BuyerXModel on BuyerModel {
  BuyerEntity toEntity() {
    return BuyerEntity(
      totalRatingSum: totalRatingSum,
      transactionId: transactionId,
      totalRatingCount: totalRatingCount,
      averageRating: averageRating,
      lastRatingMessage: lastRatingMessage,
      updatedDate: updatedDate
    );
  }
}
