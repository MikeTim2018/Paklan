import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:paklan/domain/exchange/repository/exchange_repository.dart';
import 'package:paklan/service_locator.dart';

class GetExchangePostUseCase {
  Stream<DocumentSnapshot<Map<String, dynamic>>> call({dynamic params}) {
    return sl<ExchangeRepository>().getExchangePostStream(params!);
  }
}