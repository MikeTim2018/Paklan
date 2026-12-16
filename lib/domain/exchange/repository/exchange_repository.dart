import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:paklan/data/exchange/models/exchange.dart';
import 'package:paklan/data/transactions/models/transaction.dart';

abstract class ExchangeRepository {
  Stream<QuerySnapshot<Map<String, dynamic>>> getExchangePosts();
  Stream<QuerySnapshot<Map<String, dynamic>>> getExchangePostsAfter(DocumentSnapshot after);
  Future<Either> getExchangePost(String searchVal);
  Future<Either> createExchangePost(ExchangeModel newTransaction);
  Stream<DocumentSnapshot<Map<String, dynamic>>> getExchangePostStream(String transactionId);
  Map<String, dynamic> getTransaction(TransactionModel transaction);
  Stream<QuerySnapshot<Map<String, dynamic>>> getCompletedTransactions();
}