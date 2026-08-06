import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

class ContactService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get userId => _auth.currentUser!.uid;

  // ─── Collection References ──────────────────────────────────────────────
  CollectionReference get _contactsCollection =>
      _firestore.collection('users').doc(userId).collection('contacts');

  // ─── Add Contact ────────────────────────────────────────────────────────
  /// Add a new contact with validation and duplicate checking
  Future<void> addContact({
    required String name,
    required String phone,
  }) async {
    try {
      if (name.trim().isEmpty || phone.trim().isEmpty) {
        throw Exception('Name and phone cannot be empty');
      }

      final normalizedPhone = _normalizePhoneNumber(phone);

      final existingContact = await findContactByPhone(normalizedPhone);
      if (existingContact != null) {
        throw Exception(
            'Contact with this phone number already exists: ${existingContact['name']}');
      }

      await _contactsCollection.add({
        'name': name.trim(),
        'phone': normalizedPhone,
        'displayPhone': formatPhoneNumber(normalizedPhone),
        'favorite': false,
        'createdAt': Timestamp.now(),
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      print('Error adding contact: $e');
      rethrow;
    }
  }

  // ─── Get All Contacts (Stream) ──────────────────────────────────────────
  Stream<QuerySnapshot> getContacts() {
    try {
      return _contactsCollection
          .orderBy('createdAt', descending: true)
          .snapshots();
    } catch (e) {
      print('Error getting contacts: $e');
      rethrow;
    }
  }

  // ─── Get All Contacts (Future) ──────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getAllContacts() async {
    try {
      final snapshot = await _contactsCollection
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();
    } catch (e) {
      print('Error getting all contacts: $e');
      rethrow;
    }
  }

  // ─── Get Favorite Contacts ──────────────────────────────────────────────
  /// Contacts marked as favorite — these are the ones live location
  /// sharing gets sent to during an SOS, rather than every contact.
  Future<List<Map<String, dynamic>>> getFavoriteContacts() async {
    try {
      final snapshot =
          await _contactsCollection.where('favorite', isEqualTo: true).get();

      return snapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();
    } catch (e) {
      print('Error getting favorite contacts: $e');
      rethrow;
    }
  }

  // ─── Toggle Favorite ────────────────────────────────────────────────────
  Future<void> toggleFavorite(String contactId, bool currentValue) async {
    try {
      await _contactsCollection.doc(contactId).update({
        'favorite': !currentValue,
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      print('Error toggling favorite: $e');
      rethrow;
    }
  }

  // ─── Search Contacts ────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> searchContacts(String query) async {
    try {
      if (query.isEmpty) {
        return await getAllContacts();
      }

      final snapshot = await _contactsCollection.get();
      final searchQuery = query.toLowerCase();

      final results = snapshot.docs
          .where((doc) {
            final name = (doc['name'] as String).toLowerCase();
            final phone = (doc['phone'] as String).toLowerCase();
            return name.contains(searchQuery) || phone.contains(searchQuery);
          })
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();

      return results;
    } catch (e) {
      print('Error searching contacts: $e');
      rethrow;
    }
  }

  // ─── Find Contact by Phone ──────────────────────────────────────────────
  Future<Map<String, dynamic>?> findContactByPhone(String phone) async {
    try {
      final normalizedPhone = _normalizePhoneNumber(phone);

      final snapshot = await _contactsCollection
          .where('phone', isEqualTo: normalizedPhone)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first;
        return {
          'id': doc.id,
          ...doc.data() as Map<String, dynamic>,
        };
      }

      return null;
    } catch (e) {
      print('Error finding contact by phone: $e');
      rethrow;
    }
  }

  // ─── Find Contact by Name ───────────────────────────────────────────────
  Future<Map<String, dynamic>?> findContactByName(String name) async {
    try {
      final snapshot = await _contactsCollection
          .where('name', isEqualTo: name)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first;
        return {
          'id': doc.id,
          ...doc.data() as Map<String, dynamic>,
        };
      }

      return null;
    } catch (e) {
      print('Error finding contact by name: $e');
      rethrow;
    }
  }

  // ─── Update Contact ────────────────────────────────────────────────────
  Future<void> updateContact({
    required String id,
    required String name,
    required String phone,
  }) async {
    try {
      if (name.trim().isEmpty || phone.trim().isEmpty) {
        throw Exception('Name and phone cannot be empty');
      }

      final normalizedPhone = _normalizePhoneNumber(phone);

      final existingContact = await findContactByPhone(normalizedPhone);
      if (existingContact != null && existingContact['id'] != id) {
        throw Exception(
            'Another contact with this phone number already exists');
      }

      await _contactsCollection.doc(id).update({
        'name': name.trim(),
        'phone': normalizedPhone,
        'displayPhone': formatPhoneNumber(normalizedPhone),
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      print('Error updating contact: $e');
      rethrow;
    }
  }

  // ─── Delete Contact ────────────────────────────────────────────────────
  Future<void> deleteContact(String contactId) async {
    try {
      await _contactsCollection.doc(contactId).delete();
    } catch (e) {
      print('Error deleting contact: $e');
      rethrow;
    }
  }

  // ─── Delete Multiple Contacts ──────────────────────────────────────────
  Future<void> deleteMultipleContacts(List<String> contactIds) async {
    try {
      final batch = _firestore.batch();

      for (final contactId in contactIds) {
        batch.delete(_contactsCollection.doc(contactId));
      }

      await batch.commit();
    } catch (e) {
      print('Error deleting multiple contacts: $e');
      rethrow;
    }
  }

  // ─── Get Contact by ID ──────────────────────────────────────────────────
  Future<Map<String, dynamic>?> getContactById(String contactId) async {
    try {
      final snapshot = await _contactsCollection.doc(contactId).get();

      if (snapshot.exists) {
        return {
          'id': snapshot.id,
          ...snapshot.data() as Map<String, dynamic>,
        };
      }

      return null;
    } catch (e) {
      print('Error getting contact: $e');
      rethrow;
    }
  }

  // ─── Count Contacts ────────────────────────────────────────────────────
  Future<int> getContactCount() async {
    try {
      final snapshot = await _contactsCollection.count().get();
      return snapshot.count ?? 0;
    } catch (e) {
      print('Error getting contact count: $e');
      rethrow;
    }
  }

  // ─── Device Contact Integration ────────────────────────────────────────
  /// Updated for the current flutter_contacts API:
  /// - requestPermission() -> permissions.request(PermissionType.readWrite)
  /// - getContacts(...)    -> getAll(properties: ...)
  /// - contact.phones.first.number is unaffected, but displayName is now
  ///   nullable, handled with the `?? ''` fallback below.
  Future<List<Contact>> getDeviceContacts() async {
    try {
      final status =
          await FlutterContacts.permissions.request(PermissionType.readWrite);

      if (status == PermissionStatus.granted) {
        final contacts = await FlutterContacts.getAll(
          properties: {ContactProperty.phone},
        );

        return contacts.where((c) => c.phones.isNotEmpty).toList();
      }

      return [];
    } catch (e) {
      print('Error loading device contacts: $e');
      return [];
    }
  }

  // ─── Check Device Contact Exists ───────────────────────────────────────
  Future<bool> existsInDeviceContacts(String phone) async {
    try {
      final normalizedPhone = _normalizePhoneNumber(phone);
      final deviceContacts = await getDeviceContacts();

      return deviceContacts.any((contact) =>
          _normalizePhoneNumber(contact.phones.first.number) ==
          normalizedPhone);
    } catch (e) {
      print('Error checking device contacts: $e');
      return false;
    }
  }

  // ─── Sync Device Contacts with App ─────────────────────────────────────
  Future<int> syncDeviceContacts() async {
    try {
      final deviceContacts = await getDeviceContacts();
      int importedCount = 0;

      for (final contact in deviceContacts) {
        if (contact.phones.isNotEmpty) {
          final phone = _normalizePhoneNumber(contact.phones.first.number);
          final name = contact.displayName ?? '';

          final exists = await findContactByPhone(phone);
          if (exists == null) {
            await _contactsCollection.add({
              'name': name,
              'phone': phone,
              'displayPhone': formatPhoneNumber(phone),
              'favorite': false,
              'createdAt': Timestamp.now(),
              'updatedAt': Timestamp.now(),
              'source': 'device_sync',
            });
            importedCount++;
          }
        }
      }

      return importedCount;
    } catch (e) {
      print('Error syncing device contacts: $e');
      rethrow;
    }
  }

  // ─── Phone Number Utilities ────────────────────────────────────────────
  static String _normalizePhoneNumber(String phone) {
    return phone.replaceAll(RegExp(r'[^\d+]'), '').trim();
  }

  static String formatPhoneNumber(String phone) {
    final normalized = _normalizePhoneNumber(phone);

    if (normalized.startsWith('+252')) {
      if (normalized.length == 13) {
        return '${normalized.substring(0, 4)} ${normalized.substring(4, 6)} ${normalized.substring(6, 9)} ${normalized.substring(9)}';
      }
    }

    if (normalized.startsWith('+') && normalized.length > 1) {
      final countryCode = normalized.substring(0, 4);
      final rest = normalized.substring(4);
      return '$countryCode ${rest.substring(0, rest.length > 6 ? 3 : 0)} ${rest.substring(rest.length > 6 ? 3 : 0)}';
    }

    return normalized;
  }

  static bool isValidPhoneNumber(String phone) {
    final normalized = _normalizePhoneNumber(phone);
    return normalized.replaceAll('+', '').length >= 10;
  }

  // ─── Advanced Queries ──────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getRecentContacts({int limit = 10}) async {
    try {
      final snapshot = await _contactsCollection
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();
    } catch (e) {
      print('Error getting recent contacts: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getMostContacted({int limit = 10}) async {
    try {
      final snapshot = await _contactsCollection
          .orderBy('callCount', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();
    } catch (e) {
      print('Error getting most contacted: $e');
      rethrow;
    }
  }

  Future<void> updateMultipleContacts(
      Map<String, Map<String, dynamic>> updates) async {
    try {
      final batch = _firestore.batch();

      updates.forEach((contactId, data) {
        batch.update(_contactsCollection.doc(contactId), {
          ...data,
          'updatedAt': Timestamp.now(),
        });
      });

      await batch.commit();
    } catch (e) {
      print('Error batch updating contacts: $e');
      rethrow;
    }
  }

  // ─── Cleanup ────────────────────────────────────────────────────────────
  Future<void> deleteAllContacts() async {
    try {
      final batch = _firestore.batch();
      final snapshot = await _contactsCollection.get();

      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();
    } catch (e) {
      print('Error deleting all contacts: $e');
      rethrow;
    }
  }
}