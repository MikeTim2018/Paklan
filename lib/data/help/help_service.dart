import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

class HelpException implements Exception {
  final String message;
  HelpException(this.message);

  @override
  String toString() => message;
}

class HelpCase {
  final String id;
  final String userId;
  final String userName;
  final String kind;
  final String transactionId;
  final String transactionName;
  final bool isOpen;
  final String lastMessage;
  final String lastSenderRole;
  final DateTime? updatedAt;
  final bool unreadForUser;
  final bool unreadForAdmin;

  const HelpCase({
    required this.id,
    required this.userId,
    required this.userName,
    required this.kind,
    required this.transactionId,
    required this.transactionName,
    required this.isOpen,
    required this.lastMessage,
    required this.lastSenderRole,
    required this.updatedAt,
    required this.unreadForUser,
    required this.unreadForAdmin,
  });

  factory HelpCase.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final updated = data['updatedAt'];
    return HelpCase(
      id: doc.id,
      userId: (data['userId'] ?? '').toString(),
      userName: (data['userName'] ?? 'Usuario').toString(),
      kind: (data['kind'] ?? 'deal').toString(),
      transactionId: (data['transactionId'] ?? '').toString(),
      transactionName: (data['transactionName'] ?? 'Transacción').toString(),
      isOpen: data['status'] != 'closed',
      lastMessage: (data['lastMessage'] ?? '').toString(),
      lastSenderRole: (data['lastSenderRole'] ?? '').toString(),
      updatedAt: updated is Timestamp ? updated.toDate() : null,
      unreadForUser: data['unreadForUser'] == true,
      unreadForAdmin: data['unreadForAdmin'] == true,
    );
  }
}

class HelpService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    try {
      final result = await _functions.httpsCallable(name).call(data);
      return Map<String, dynamic>.from(result.data as Map);
    } on FirebaseFunctionsException catch (e) {
      throw HelpException(e.message ?? 'Ocurrió un error, intenta de nuevo.');
    }
  }

  static int _byRecent(HelpCase a, HelpCase b) =>
      (b.updatedAt ?? DateTime.now()).compareTo(a.updatedAt ?? DateTime.now());

  Stream<List<HelpCase>> watchMyCases(String uid) => _db
      .collection('helpCases')
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(HelpCase.fromDoc).toList()..sort(_byRecent));

  Stream<List<HelpCase>> watchAllCases() => _db
      .collection('helpCases')
      .orderBy('updatedAt', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => s.docs.map(HelpCase.fromDoc).toList());

  Stream<HelpCase> watchCase(String caseId) =>
      _db.collection('helpCases').doc(caseId).snapshots().where((d) => d.exists).map(HelpCase.fromDoc);

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMessages(String caseId) => _db
      .collection('helpCases')
      .doc(caseId)
      .collection('messages')
      .orderBy('createdTime')
      .snapshots();

  /// The user's open case about a transaction, if any.
  Future<String?> findOpenCase(String uid, String transactionId) async {
    final snap = await _db
        .collection('helpCases')
        .where('userId', isEqualTo: uid)
        .where('transactionId', isEqualTo: transactionId)
        .get();
    for (final doc in snap.docs) {
      if (doc.data()['status'] == 'open') return doc.id;
    }
    return null;
  }

  Future<String> openCase({required String kind, required String transactionId, required String message}) async {
    final result = await _call('help_open_case', {
      'kind': kind,
      'transactionId': transactionId,
      'message': message,
    });
    return result['caseId'] as String;
  }

  Future<void> sendMessage(String caseId, String message) =>
      _call('help_send_message', {'caseId': caseId, 'message': message});

  Future<void> markRead(String caseId) => _call('help_mark_read', {'caseId': caseId});

  Future<void> setStatus(String caseId, {required bool open}) =>
      _call('admin_set_help_status', {'caseId': caseId, 'status': open ? 'open' : 'closed'});
}
