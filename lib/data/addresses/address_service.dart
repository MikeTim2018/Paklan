import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserAddress {
  final String id;
  final String label;
  final String recipientName;
  final String phone;
  final String street;
  final String extNumber;
  final String intNumber;
  final String colonia;
  final String postalCode;
  final String city;
  final String state;
  final String references;
  final bool isDefault;

  const UserAddress({
    this.id = '',
    this.label = '',
    required this.recipientName,
    required this.phone,
    required this.street,
    required this.extNumber,
    this.intNumber = '',
    required this.colonia,
    required this.postalCode,
    required this.city,
    required this.state,
    this.references = '',
    this.isDefault = false,
  });

  factory UserAddress.fromMap(String id, Map<String, dynamic> map) => UserAddress(
        id: id,
        label: (map['label'] ?? '').toString(),
        recipientName: (map['recipientName'] ?? '').toString(),
        phone: (map['phone'] ?? '').toString(),
        street: (map['street'] ?? '').toString(),
        extNumber: (map['extNumber'] ?? '').toString(),
        intNumber: (map['intNumber'] ?? '').toString(),
        colonia: (map['colonia'] ?? '').toString(),
        postalCode: (map['postalCode'] ?? '').toString(),
        city: (map['city'] ?? '').toString(),
        state: (map['state'] ?? '').toString(),
        references: (map['references'] ?? '').toString(),
        isDefault: map['isDefault'] == true,
      );

  Map<String, dynamic> toMap() => {
        'label': label,
        'recipientName': recipientName,
        'phone': phone,
        'street': street,
        'extNumber': extNumber,
        'intNumber': intNumber,
        'colonia': colonia,
        'postalCode': postalCode,
        'city': city,
        'state': state,
        'references': references,
        'isDefault': isDefault,
      };

  String get title => label.isNotEmpty ? label : 'Dirección';

  String get streetLine => '$street $extNumber${intNumber.isNotEmpty ? ', Int. $intNumber' : ''}';

  String get cityLine => '$colonia, C.P. $postalCode, $city, $state';
}

class AddressService {
  CollectionReference<Map<String, dynamic>> _collection() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('No hay una sesión iniciada');
    return FirebaseFirestore.instance.collection('users').doc(uid).collection('addresses');
  }

  Stream<List<UserAddress>> watch() {
    if (FirebaseAuth.instance.currentUser == null) return Stream.value(const []);
    return _collection().orderBy('createdAt').snapshots().map(
          (snap) => snap.docs.map((doc) => UserAddress.fromMap(doc.id, doc.data())).toList(),
        );
  }

  Future<bool> hasAny() async {
    final snap = await _collection().limit(1).get();
    return snap.docs.isNotEmpty;
  }

  /// Creates or updates an address. The first address is always the default one.
  Future<void> save(UserAddress address) async {
    final collection = _collection();
    final existing = await collection.get();
    final makeDefault = address.isDefault ||
        existing.docs.isEmpty ||
        (existing.docs.length == 1 && existing.docs.first.id == address.id);
    final data = {...address.toMap(), 'isDefault': makeDefault, 'updatedAt': FieldValue.serverTimestamp()};

    final batch = FirebaseFirestore.instance.batch();
    if (address.id.isEmpty) {
      batch.set(collection.doc(), {...data, 'createdAt': FieldValue.serverTimestamp()});
    } else {
      final current = existing.docs.where((doc) => doc.id == address.id).firstOrNull?.data() ?? {};
      batch.set(
        collection.doc(address.id),
        {...data, 'createdAt': current['createdAt'] ?? FieldValue.serverTimestamp()},
      );
    }
    if (makeDefault) {
      for (final doc in existing.docs) {
        if (doc.id != address.id && doc.data()['isDefault'] == true) {
          batch.update(doc.reference, {'isDefault': false});
        }
      }
    }
    await batch.commit();
  }

  Future<void> setDefault(String id) async {
    final collection = _collection();
    final existing = await collection.get();
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in existing.docs) {
      final shouldBeDefault = doc.id == id;
      if ((doc.data()['isDefault'] == true) != shouldBeDefault) {
        batch.update(doc.reference, {'isDefault': shouldBeDefault});
      }
    }
    await batch.commit();
  }

  /// Deletes an address; when it was the default one, the oldest remaining one takes over.
  Future<void> delete(String id) async {
    final collection = _collection();
    final existing = await collection.get();
    final batch = FirebaseFirestore.instance.batch();
    batch.delete(collection.doc(id));
    final deletedWasDefault = existing.docs.any((doc) => doc.id == id && doc.data()['isDefault'] == true);
    final remaining = existing.docs.where((doc) => doc.id != id).toList();
    if (deletedWasDefault && remaining.isNotEmpty) {
      batch.update(remaining.first.reference, {'isDefault': true});
    }
    await batch.commit();
  }
}
