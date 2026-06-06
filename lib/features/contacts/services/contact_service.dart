import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ContactService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get userId => _auth.currentUser!.uid;

  Future<void> addContact({
    required String name,
    required String phone,
  }) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('contacts')
        .add({
      'name': name,
      'phone': phone,
      'createdAt': Timestamp.now(),
    });
  }

  Stream<QuerySnapshot> getContacts() {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('contacts')
        .orderBy('createdAt')
        .snapshots();
  }

  Future<void> deleteContact(String contactId) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('contacts')
        .doc(contactId)
        .delete();
  }

  Future<void> updateContact({required String id, required String name, required String phone}) async {}
}