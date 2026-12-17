import 'package:cloud_functions/cloud_functions.dart';
import 'package:paklan/data/fulfillment/fulfillment_service.dart';

class AdminException implements Exception {
  final String message;
  AdminException(this.message);

  @override
  String toString() => message;
}

class AdminUser {
  final String uid;
  final String displayName;
  final String email;
  final bool blocked;
  final String? blockedReason;
  final String? role;

  AdminUser.fromMap(Map<String, dynamic> map)
      : uid = map['uid'] as String,
        displayName = (map['displayName'] as String?) ?? '',
        email = (map['email'] as String?) ?? '',
        blocked = map['blocked'] == true,
        blockedReason = map['blockedReason'] as String?,
        role = map['role'] as String?;
}

class PendingRelease {
  final String kind;
  final String transactionId;
  final String name;
  final String dealDetails;
  final String amount;
  final String fee;
  final String status;
  final String buyerName;
  final String sellerName;
  final String? updatedDate;
  final String? payoutStatus;
  final String typeOfDeal;
  final Map<String, Shipment> shipments;
  final Map<String, Map<String, dynamic>?> addresses;

  PendingRelease.fromMap(Map<String, dynamic> map)
      : kind = (map['kind'] as String?) ?? 'deal',
        transactionId = map['transactionId'] as String,
        name = (map['name'] as String?) ?? '',
        dealDetails = (map['dealDetails'] as String?) ?? '',
        amount = (map['amount'] ?? '').toString(),
        fee = (map['fee'] ?? '').toString(),
        status = (map['status'] as String?) ?? '',
        buyerName = (map['buyerName'] as String?) ?? 'Comprador',
        sellerName = (map['sellerName'] as String?) ?? 'Vendedor',
        updatedDate = map['updatedDate'] as String?,
        payoutStatus = map['payoutStatus'] as String?,
        typeOfDeal = (map['typeOfDeal'] as String?) ?? '',
        shipments = Shipment.parseAll(map['shipments']),
        addresses = {
          if (map['addresses'] is Map)
            for (final entry in (map['addresses'] as Map).entries)
              entry.key.toString():
                  entry.value is Map ? Map<String, dynamic>.from(entry.value as Map) : null,
        };

  bool get isTrade => kind == 'trade';
  bool get isReleased => status == 'Liberar' || status == 'En entrega';
  bool get hasFulfillment => shipments.isNotEmpty;
  bool get parentReleased => status == 'Liberar' || status == 'En entrega' || status == 'Completado';
  bool get awaitingRelease => status == 'Depositado' || status == 'En verificación';
  bool get allShipmentsApproved => shipments.values.every((s) => s.stage == 'approved');
}

class AdminService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> _call(String name, [Map<String, dynamic>? data]) async {
    try {
      final result = await _functions.httpsCallable(name).call(data ?? {});
      return Map<String, dynamic>.from(result.data as Map);
    } on FirebaseFunctionsException catch (e) {
      throw AdminException(e.message ?? 'Ocurrió un error, intenta de nuevo.');
    }
  }

  List<Map<String, dynamic>> _items(Map<String, dynamic> data) =>
      (data['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  /// 'owner', 'admin' or 'none'.
  Future<String> getRole() async {
    try {
      return (await _call('admin_get_role'))['role'] as String? ?? 'none';
    } on AdminException {
      return 'none';
    }
  }

  Future<List<PendingRelease>> pendingReleases() async =>
      _items(await _call('admin_list_pending_releases')).map(PendingRelease.fromMap).toList();

  Future<void> completeTrade(String transactionId, String comment) =>
      _call('admin_complete_trade', {'transactionId': transactionId, 'comment': comment});

  Future<void> releaseDeal(String transactionId, String comment) =>
      _call('admin_release_deal', {'transactionId': transactionId, 'comment': comment});

  Future<List<AdminUser>> searchUsers(String query) async =>
      _items(await _call('admin_search_users', {'query': query})).map(AdminUser.fromMap).toList();

  Future<List<AdminUser>> blockedUsers() async =>
      _items(await _call('admin_list_blocked_users')).map(AdminUser.fromMap).toList();

  Future<void> setBlocked(String uid, bool blocked, {String reason = ''}) =>
      _call('admin_set_user_blocked', {'uid': uid, 'blocked': blocked, 'reason': reason});

  Future<List<AdminUser>> admins() async =>
      _items(await _call('admin_list_admins')).map(AdminUser.fromMap).toList();

  Future<void> addAdmin(String uid) => _call('admin_add_admin', {'uid': uid});

  Future<void> removeAdmin(String uid) => _call('admin_remove_admin', {'uid': uid});

  Future<void> deletePost(String type, String postId, String reason) =>
      _call('admin_delete_post', {'type': type, 'postId': postId, 'reason': reason});
}
