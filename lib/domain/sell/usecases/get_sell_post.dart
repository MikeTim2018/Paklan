import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:paklan/domain/sell/repository/sell_repository.dart';
import 'package:paklan/service_locator.dart';

class GetSellPostUseCase {
  Stream<DocumentSnapshot<Map<String, dynamic>>> call({dynamic params}) {
    return sl<SellRepository>().getSellPostStream(params!);
  }
}