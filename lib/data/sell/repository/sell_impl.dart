import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:paklan/data/sell/models/sell.dart';
import 'package:paklan/data/sell/source/sell_service.dart';
import 'package:paklan/data/transactions/models/transaction.dart';
import 'package:paklan/data/transactions/source/transaction_firebase_service.dart';
import 'package:paklan/domain/sell/repository/sell_repository.dart';
import 'package:paklan/service_locator.dart';

class SellRepositoryImpl extends SellRepository{
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getSellPosts() {
    Stream<QuerySnapshot<Map<String, dynamic>>> transactions = sl<SellService>().getSellPosts();
    return transactions;
  }

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getSellPostsAfter(DocumentSnapshot after) {
    Stream<QuerySnapshot<Map<String, dynamic>>> transactions = sl<SellService>().getSellPostsAfter(after);
    return transactions;
  }
  
  @override
  Future<Either> getSellPost(String searchVal) async{
    Either transactions = await sl<SellService>().getSellPost(searchVal);
    return transactions.fold(
      (error){
        return Left(error);
      }, 
      (data){
        return Right(
          List.from(data).map((e) => SellModel.fromMap(e).toEntity()).toList()
          );
      }
      );
  }

  @override
  Future<Either> createSellPost(SellModel newPost) async{
    return await sl<SellService>().createSellPost(newPost);
  }
  
  @override
  Map<String, dynamic> getTransaction(TransactionModel transaction){
    return sl<TransactionFirebaseService>().getTransaction(transaction);
  }
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getCompletedTransactions(){
    Stream<QuerySnapshot<Map<String, dynamic>>> transactions = sl<TransactionFirebaseService>().getCompletedTransactions();
    return transactions;
  }
  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> getSellPostStream(String transactionId) {
    return sl<SellService>().getSellStream(transactionId);
  }


}
