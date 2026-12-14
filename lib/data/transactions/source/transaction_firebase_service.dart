import 'package:algoliasearch/algoliasearch_lite.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:paklan/common/helper/photo_upload/photo_helper_functions.dart';
import 'package:paklan/core/configs/algolia_configs.dart';
import 'package:paklan/data/transactions/models/new_transaction.dart';
import 'package:paklan/data/transactions/models/new_trade_transaction.dart';
import 'package:paklan/data/transactions/models/status.dart';
import 'package:paklan/data/transactions/models/transaction.dart';


abstract class TransactionFirebaseService{
  Stream<QuerySnapshot<Map<String, dynamic>>> getTransactions();
  Future<Either> getPerson(String searchVal);
  Future<Either> createTransaction(NewTransactionModel newTransaction);
  Map<String,dynamic> getTransaction(TransactionModel transaction);
  Future<Either> updateDeal(StatusModel transaction);
  Stream<QuerySnapshot<Map<String, dynamic>>> getCompletedTransactions();
  Stream<DocumentSnapshot<Map<String, dynamic>>> getClabes();
  Future<Either> deleteClabe(String clabe);
  Future<Either> createClabe(String clabe);
  Stream<QuerySnapshot<Map<String, dynamic>>> getTradeTransactions();
  Future<Either> createTradeTransaction(NewTradeTransactionModel trade);
  Stream<DocumentSnapshot<Map<String, dynamic>>> getTradeTransaction(String transactionId);
  Future<Either> updateTradeTransaction(String transactionId, Map<String, dynamic> data);
}

class TransactionFirebaseServiceImpl extends TransactionFirebaseService{

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getTradeTransactions() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return FirebaseFirestore.instance
        .collection('TransactionTrade')
        .where(Filter.or(
          Filter('traderAId', isEqualTo: uid),
          Filter('traderBId', isEqualTo: uid),
        ))
        .snapshots();
  }

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> getTradeTransaction(String transactionId) {
    return FirebaseFirestore.instance.collection('TransactionTrade').doc(transactionId).snapshots();
  }

  @override
  Future<Either> updateTradeTransaction(String transactionId, Map<String, dynamic> data) async {
    try {
      await FirebaseFirestore.instance.collection('TransactionTrade').doc(transactionId).update({
        ...data,
        'updatedDate': FieldValue.serverTimestamp(),
      });
      return Right('Trade Updated!');
    } catch (error) {
      return Left(error);
    }
  }

  @override
  Future<Either> createTradeTransaction(NewTradeTransactionModel trade) async {
    try {
      final doc = await FirebaseFirestore.instance.collection('TransactionTrade').add({
        ...trade.toMap(),
        'createdDate': FieldValue.serverTimestamp(),
      });
      await doc.update({'transactionId': doc.id});
      return Right('Trade Created!');
    } catch (error) {
      return Left(error);
    }
  }


@override
Stream<QuerySnapshot<Map<String, dynamic>>> getTransactions() {
  var currentUser = FirebaseAuth.instance.currentUser;
  
  return FirebaseFirestore.instance
    .collection('transactions')
    .where("status", whereIn: ["En trato", "Enviado", "Depositado", "Liberar", "Aceptado"])
    .where(
      Filter.or(
        Filter("members.buyerId", isEqualTo: currentUser?.uid),
        Filter("members.sellerId", isEqualTo: currentUser?.uid),
      )
    )
    .orderBy("timeLimit", descending: false)
    .snapshots();
}
  
  @override
  Future<Either> getPerson(String searchVal) async{
    try{
      var currentUser = FirebaseAuth.instance.currentUser;
      final client = SearchClient(appId: AlgoliaConfigs().appId, apiKey: AlgoliaConfigs().apiKey);
      final query = SearchForHits(
        indexName: AlgoliaConfigs().indexName,
        query: searchVal,
        );
      final result = await client.searchIndex(request: query);
      List<Map<String, dynamic>> finalResult = result.hits.map(
        (e) => e.toJson()
        ).where(
          (e) => e['userId'] != currentUser!.uid
          ).toList();
      return Right(finalResult);
    }
    catch(e){
      return Left(
        "Please try again"
      );
    }
}
  @override
  Future<Either> createTransaction(NewTransactionModel newTransaction) async{
    try{
    double transactionAmount = double.parse(newTransaction.amount!);
    String fee;
    if (transactionAmount < 220){
      fee = '30';
    }
    else{
      fee = (transactionAmount * 0.07).truncateToDouble().toStringAsFixed(2);
    }
    List<String> urls;
    if (newTransaction.images == null || newTransaction.images!.isEmpty) {
      urls = newTransaction.imageUrls ?? [];
    } else {
      dynamic photoHelper = PhotoHelperFunctions();
      String currUser = FirebaseAuth.instance.currentUser!.uid;
      final List<String> generatedPaths = photoHelper.generatePaths(newTransaction, currUser);
      urls = await photoHelper.uploadImagesAndWaitForResize(
        images: newTransaction.images!, 
        originalPaths: generatedPaths,
        resizeSuffix: '_700x700',
      );
    }
    DocumentReference<Map<String, dynamic>> transactionDoc = await FirebaseFirestore.instance.collection("transactions").add(
      {"name": newTransaction.name,
        "amount": newTransaction.amount,
        "fee": fee,
       "status": newTransaction.status,
       "images": urls,
       "dealDetails": newTransaction.dealDetails,
       "typeOfProduct": newTransaction.typeOfProduct,
       "typeOfDeal": newTransaction.typeOfDeal,
       "members":{
         "sellerDisplayName": newTransaction.sellerDisplayName,
         "buyerDisplayName": newTransaction.buyerDisplayName,
         "sellerId": newTransaction.sellerId,
         "buyerId": newTransaction.buyerId,
       },
       "isoId": newTransaction.isoId,
       "sellId": newTransaction.sellId,
       "createdBy": FirebaseAuth.instance.currentUser?.uid,
      }
    );
    DocumentReference<Map<String, dynamic>> statusRef = await FirebaseFirestore.instance.collection("transactions/${transactionDoc.id}/status").add(
      {
        "transactionId": transactionDoc.id,
        "buyerConfirmation": newTransaction.buyerConfirmation ?? false,
        "sellerConfirmation": newTransaction.sellerConfirmation ?? false,
        "status": newTransaction.status,
        "sellerId": newTransaction.sellerId,
        "details": newTransaction.details,
        "buyerId": newTransaction.buyerId,
        "cancelled": false,
        "reimbursementDone": false,
        "paymentDone": false,
        "paymentTransferred": false,
      }
    );
    await transactionDoc.update(
      {
        "transactionId": transactionDoc.id,
        "statusId": statusRef.id,
      }
        );
    await statusRef.update({"statusId": statusRef.id});
    if (newTransaction.sellId != null && newTransaction.status == "En trato") {
      final sellPostRef = FirebaseFirestore.instance.collection("SellPosts").doc(newTransaction.sellId);
      final sellPost = await sellPostRef.get();
      await sellPostRef.update({"status": "En trato"});
      final sellStatusId = sellPost.data()?["statusId"];
      if (sellStatusId != null) {
        await FirebaseFirestore.instance
            .collection("SellPosts/${newTransaction.sellId}/status")
            .doc(sellStatusId)
            .update({"status": "En trato", "details": newTransaction.details});
      }
    }
    return Right("Transaction Created!");
  }catch (error){
    return Left(error);
  }
  }
  
  @override
  Map<String, dynamic> getTransaction(TransactionModel transaction){
    var currentUser = FirebaseAuth.instance.currentUser;
    final Stream<QuerySnapshot<Map<String, dynamic>>> transactionData = FirebaseFirestore
                                    .instance
                                    .collection("transactions")
                                    .doc(transaction.transactionId)
                                    .collection("status")
                                    .orderBy("creationDate", descending: true)
                                    .snapshots();
    return {
      "transactionStream": transactionData, 
      "currentUserId": currentUser!.uid
      } as Map<String, dynamic>;
  }
  
  @override
  Future<Either> updateDeal(StatusModel transactionState) async{
    try{
      DocumentReference<Map<String, dynamic>> statusRef = await FirebaseFirestore.instance.collection("transactions/${transactionState.transactionId}/status").add(
        {
          "transactionId": transactionState.transactionId,
          "buyerConfirmation": transactionState.buyerConfirmation,
          "sellerConfirmation": transactionState.sellerConfirmation,
          "details": transactionState.details,
          "status": transactionState.status,
          "sellerId": transactionState.sellerId,
          "buyerId": transactionState.buyerId,
          "cancelled": transactionState.cancelled,
          "reimbursementDone": transactionState.reimbursementDone,
          "paymentDone": transactionState.paymentDone,
          "paymentTransferred": transactionState.paymentTransferred,
          "cancelledBy": transactionState.cancelledBy,
          "cancelMessage": transactionState.cancelMessage,
          "previousStateId": transactionState.statusId,
          "completedRatingMessageForSeller": transactionState.completedRatingMessageForSeller,
          "sellerRating": transactionState.sellerRating,
          "completedRatingMessageForBuyer": transactionState.completedRatingMessageForBuyer,
          "buyerRating": transactionState.buyerRating
        }
      );
      await statusRef.update(
        {
          "statusId": statusRef.id,
          }
          );
      DocumentReference<Map<String, dynamic>> transactionRef = FirebaseFirestore.instance.collection("transactions").doc(transactionState.transactionId);
        await transactionRef.update(
          {
        "status": transactionState.status,
        "statusId": statusRef.id,
        //"updatedDate": DateTime.parse(serverTime.data['server_datetime'])
        }
        );
      return Right("Deal Updated!");
    }catch(e){
      return Left(e);
    }
    
  }
  
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getCompletedTransactions() {
    var currentUser = FirebaseAuth.instance.currentUser;
    return FirebaseFirestore.instance.collection('transactions').where(
           Filter.and(
           Filter.or(
           Filter("status", isEqualTo: "Cancelado"),
           Filter("status", isEqualTo: "Completado"),
           ),
           Filter.or(
           Filter("members.buyerId", isEqualTo: currentUser?.uid),
           Filter("members.sellerId", isEqualTo: currentUser?.uid),
      )
    ),
    )
    .orderBy("updatedDate", descending: true)
    .snapshots();
  }
  
  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> getClabes() {
    var currentUid = FirebaseAuth.instance.currentUser!.uid;
    Stream<DocumentSnapshot<Map<String, dynamic>>> clabeStream = FirebaseFirestore.instance.collection("users").doc(
        currentUid
      ).snapshots();
    return clabeStream;
  }
  
  @override
  Future<Either> deleteClabe(String clabe) async{
    try{
    var currentUser = FirebaseAuth.instance.currentUser;
      DocumentReference<Map<String, dynamic>> userData = FirebaseFirestore.instance.collection("users").doc(currentUser!.uid);
      List<dynamic> clabesList = await userData.get().then((value)=> value["CLABEs"].where((val) => val != clabe).toList() as List<dynamic>);
      await userData.update({"CLABEs": clabesList});
      return Right("Clabe deleted!");
    } catch(error){
      return Left(error);
    }
  }
  
  @override
  Future<Either> createClabe(String clabe) async{
    try{
    var currentUser = FirebaseAuth.instance.currentUser;
      DocumentReference<Map<String, dynamic>> userData = FirebaseFirestore.instance.collection("users").doc(currentUser!.uid);
      await userData.update({"CLABEs": FieldValue.arrayUnion([clabe])});
      return Right("Clabe Added!");
    } catch(error){
      return Left(error);
    }
  }
  
}