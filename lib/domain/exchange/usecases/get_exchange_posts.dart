import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:paklan/domain/exchange/repository/exchange_repository.dart';
import 'package:paklan/service_locator.dart';

class GetExchangePostsUseCase {
  Stream<QuerySnapshot<Map<String, dynamic>>> call({dynamic params}) {
    return sl<ExchangeRepository>().getExchangePosts();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> nextPage(DocumentSnapshot after) {
    return sl<ExchangeRepository>().getExchangePostsAfter(after);
  }
}
