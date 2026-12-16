import 'package:algoliasearch/algoliasearch_lite.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:paklan/common/helper/photo_upload/photo_helper_functions.dart';
import 'package:paklan/core/configs/algolia_configs.dart';
import 'package:paklan/data/sell/models/sell.dart';
import 'package:paklan/data/transactions/models/transaction.dart';


abstract class SellService{
  Stream<QuerySnapshot<Map<String, dynamic>>> getSellPosts();
  Stream<QuerySnapshot<Map<String, dynamic>>> getSellPostsAfter(DocumentSnapshot after);
  Future<Either> getSellPost(String searchVal);
  Future<Either> createSellPost(SellModel sellPost);
  Map<String,dynamic> getTransaction(TransactionModel transaction);
  Stream<QuerySnapshot<Map<String, dynamic>>> getCompletedTransactions();
  Stream<DocumentSnapshot<Map<String, dynamic>>> getSellStream(String transactionId);
}

class SellServiceImpl extends SellService{

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getSellPosts() {
    return FirebaseFirestore.instance.collection('SellPosts').where(
           Filter.or(
           Filter("status", isEqualTo: "Venta"),
           Filter("status", isEqualTo: "En proceso"),
           )
    )
    .orderBy("expirationDate", descending: false)
    .limit(200)
    .snapshots();
  }

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getSellPostsAfter(DocumentSnapshot after) {
    return FirebaseFirestore.instance.collection('SellPosts').where(
           Filter.or(
           Filter("status", isEqualTo: "Venta"),
           Filter("status", isEqualTo: "En proceso"),
           )
    )
    .orderBy("expirationDate", descending: false)
    .startAfterDocument(after)
    .limit(200)
    .snapshots();
  }
  
  @override
  Future<Either> getSellPost(String searchVal) async{
    try{
      final client = SearchClient(appId: AlgoliaConfigs().appId, apiKey: AlgoliaConfigs().apiKey);
      final query = SearchForHits(
        indexName: AlgoliaConfigs().sellIndexName,
        query: searchVal,
        );
      final result = await client.searchIndex(request: query);
      List<Map<String, dynamic>> finalResult = result.hits.map(
        (e) => e.toJson()
        ).where(
          (e) => e['status'] == 'Venta'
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
  Future<Either> createSellPost(SellModel sellPost) async{
    try{
    String currentUser = FirebaseAuth.instance.currentUser!.uid;
    dynamic photoHelper = PhotoHelperFunctions();
    final List<String> generatedPaths = photoHelper.generatePaths(sellPost, currentUser);
    List<String> urls = await photoHelper.uploadImagesAndWaitForResize(
      images: sellPost.images!, 
      originalPaths: generatedPaths,
      resizeSuffix: '_700x700',
    );
    DocumentReference<Map<String, dynamic>> transactionDoc = await FirebaseFirestore.instance.collection("SellPosts").add(
      {"name": sellPost.name,
       "price": sellPost.price,
       "status": sellPost.status,
       "imageUrls": urls,
       "dealDetails": sellPost.dealDetails,
       "details": sellPost.details,
       "typeOfProduct": sellPost.typeOfProduct,
       "sellerDisplayName": sellPost.sellerDisplayName,
       "sellerId": currentUser,
       "typeOfDeal": sellPost.typeOfDeal,
       "expirationDate": DateTime.now().add(const Duration(days: 30)), // ### WARNING ### this is a temporary solution, the expiration date should be set by the server
      }
    );
    DocumentReference<Map<String, dynamic>> statusRef = await FirebaseFirestore.instance.collection("SellPosts/${transactionDoc.id}/status").add(
      {
        "transactionId": transactionDoc.id,
        "status": sellPost.status,
        "details": sellPost.dealDetails,
        "sellerId": sellPost.sellerId,
      }
    );
    DocumentReference<Map<String, dynamic>> chatRef = await FirebaseFirestore.instance.collection("chats").add({
      'lastReadTime': null,
      'lastSenderId': null,
      'messageId': null,
      'members': FieldValue.arrayUnion([currentUser]),
      'lastMessage': null,
      'lastMessageTime': null,
      'createdDate': FieldValue.serverTimestamp(),
      'transactionId': transactionDoc.id,
    });
    await chatRef.update({
      'chatId': chatRef.id,
    });
    await transactionDoc.update(
      {
        "transactionId": transactionDoc.id,
        "statusId": statusRef.id,
        "chatId": chatRef.id,
      }
        );
    await statusRef.update({"statusId": statusRef.id});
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
  Stream<DocumentSnapshot<Map<String, dynamic>>> getSellStream(String transactionId) {
    final Stream<DocumentSnapshot<Map<String, dynamic>>> isoData = FirebaseFirestore
                                    .instance
                                    .collection("SellPosts")
                                    .doc(transactionId)
                                    .snapshots();
    return isoData;
  }
}