import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:paklan/data/sell/models/sell.dart';
import 'package:paklan/data/transactions/models/transaction.dart';

abstract class SellRepository {
  Stream<QuerySnapshot<Map<String, dynamic>>> getSellPosts();
  Stream<QuerySnapshot<Map<String, dynamic>>> getSellPostsAfter(DocumentSnapshot after);
  Future<Either> getSellPost(String searchVal);
  Future<Either> createSellPost(SellModel newTransaction);
  Stream<DocumentSnapshot<Map<String, dynamic>>> getSellPostStream(String transactionId);
  Map<String, dynamic> getTransaction(TransactionModel transaction);
  Stream<QuerySnapshot<Map<String, dynamic>>> getCompletedTransactions();
}