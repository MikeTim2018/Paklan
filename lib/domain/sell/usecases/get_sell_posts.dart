import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:paklan/domain/sell/repository/sell_repository.dart';
import 'package:paklan/service_locator.dart';

class GetSellPostsUseCase {
  Stream<QuerySnapshot<Map<String, dynamic>>> call({dynamic params}) {
    return sl<SellRepository>().getSellPosts();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> nextPage(DocumentSnapshot after) {
    return sl<SellRepository>().getSellPostsAfter(after);
  }
}
