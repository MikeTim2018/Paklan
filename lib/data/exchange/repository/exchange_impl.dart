import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:paklan/data/exchange/models/exchange.dart';
import 'package:paklan/data/exchange/source/exchange_service.dart';
import 'package:paklan/data/transactions/models/transaction.dart';
import 'package:paklan/data/transactions/source/transaction_firebase_service.dart';
import 'package:paklan/domain/exchange/repository/exchange_repository.dart';
import 'package:paklan/service_locator.dart';

class ExchangeRepositoryImpl extends ExchangeRepository{
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getExchangePosts() {
    Stream<QuerySnapshot<Map<String, dynamic>>> transactions = sl<ExchangeService>().getExchangePosts();
    return transactions;
  }

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getExchangePostsAfter(DocumentSnapshot after) {
    Stream<QuerySnapshot<Map<String, dynamic>>> transactions = sl<ExchangeService>().getExchangePostsAfter(after);
    return transactions;
  }
  
  @override
  Future<Either> getExchangePost(String searchVal) async{
    Either transactions = await sl<ExchangeService>().getExchangePost(searchVal);
    return transactions.fold(
      (error){
        return Left(error);
      }, 
      (data){
        return Right(
          List.from(data).map((e) => ExchangeModel.fromMap(e).toEntity()).toList()
          );
      }
      );
  }

  @override
  Future<Either> createExchangePost(ExchangeModel newPost) async{
    return await sl<ExchangeService>().createExchangePost(newPost);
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
  Stream<DocumentSnapshot<Map<String, dynamic>>> getExchangePostStream(String transactionId) {
    return sl<ExchangeService>().getExchangeStream(transactionId);
  }


}
