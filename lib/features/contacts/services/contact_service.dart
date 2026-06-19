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
      // Validate inputs
      if (name.trim().isEmpty || phone.trim().isEmpty) {
        throw Exception('Name and phone cannot be empty');
      }

      final normalizedPhone = _normalizePhoneNumber(phone);

      // Check for duplicate before adding
      final existingContact = await findContactByPhone(normalizedPhone);
      if (existingContact != null) {
        throw Exception(
            'Contact with this phone number already exists: ${existingContact['name']}');
      }

      // Add to Firestore
      await _contactsCollection.add({
        'name': name.trim(),
        'phone': normalizedPhone,
        'displayPhone': formatPhoneNumber(normalizedPhone),
        'createdAt': Timestamp.now(),
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      print('Error adding contact: $e');
      rethrow;
    }
  }

  // ─── Get All Contacts (Stream) ──────────────────────────────────────────
  /// Real-time stream of all contacts ordered by creation date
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
  /// Get all contacts as a future (for one-time fetch)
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

  // ─── Search Contacts ────────────────────────────────────────────────────
  /// Search contacts by name (case-insensitive)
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
  /// Find a contact by phone number (normalized)
  /// Returns contact data if found, null otherwise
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
  /// Find a contact by name (exact match)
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
  /// Update an existing contact
  Future<void> updateContact({
    required String id,
    required String name,
    required String phone,
  }) async {
    try {
      // Validate inputs
      if (name.trim().isEmpty || phone.trim().isEmpty) {
        throw Exception('Name and phone cannot be empty');
      }

      final normalizedPhone = _normalizePhoneNumber(phone);

      // Check for duplicate (excluding current contact)
      final existingContact = await findContactByPhone(normalizedPhone);
      if (existingContact != null && existingContact['id'] != id) {
        throw Exception(
            'Another contact with this phone number already exists');
      }

      // Update in Firestore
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
  /// Delete a contact by ID
  Future<void> deleteContact(String contactId) async {
    try {
      await _contactsCollection.doc(contactId).delete();
    } catch (e) {
      print('Error deleting contact: $e');
      rethrow;
    }
  }

  // ─── Delete Multiple Contacts ──────────────────────────────────────────
  /// Batch delete multiple contacts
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
  /// Get a single contact by its ID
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
  /// Get total number of contacts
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
  /// Get contacts from device
  /// Requires READ_CONTACTS permission
  Future<List<Contact>> getDeviceContacts() async {
    try {
      // Request permission
      if (await FlutterContacts.requestPermission()) {
        final contacts = await FlutterContacts.getContacts(
          withProperties: true,
          withPhoto: false,
        );

        // Filter to only contacts with phone numbers
        return contacts.where((c) => c.phones.isNotEmpty).toList();
      }

      return [];
    } catch (e) {
      print('Error loading device contacts: $e');
      return [];
    }
  }

  // ─── Check Device Contact Exists ───────────────────────────────────────
  /// Check if a phone number exists in device contacts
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
  /// Import device contacts to app
  /// Only imports contacts not already in app
  /// Returns count of contacts imported
  Future<int> syncDeviceContacts() async {
    try {
      final deviceContacts = await getDeviceContacts();
      int importedCount = 0;

      for (final contact in deviceContacts) {
        if (contact.phones.isNotEmpty) {
          final phone = _normalizePhoneNumber(contact.phones.first.number);
          final name = contact.displayName;

          // Check if already exists
          final exists = await findContactByPhone(phone);
          if (exists == null) {
            // Add to Firestore
            await _contactsCollection.add({
              'name': name,
              'phone': phone,
              'displayPhone': formatPhoneNumber(phone),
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
  /// Normalize phone number for storage and comparison
  /// Removes all formatting, keeps only digits and + sign
  static String _normalizePhoneNumber(String phone) {
    return phone.replaceAll(RegExp(r'[^\d+]'), '').trim();
  }

  /// Format phone number for display
  /// Example: Somalia format for +252
  static String formatPhoneNumber(String phone) {
    final normalized = _normalizePhoneNumber(phone);

    // Somalia format: +252 XX XXX XXXX
    if (normalized.startsWith('+252')) {
      if (normalized.length == 13) {
        return '${normalized.substring(0, 4)} ${normalized.substring(4, 6)} ${normalized.substring(6, 9)} ${normalized.substring(9)}';
      }
    }

    // Default format: +XXX XXXXXXXXXX
    if (normalized.startsWith('+') && normalized.length > 1) {
      final countryCode = normalized.substring(0, 4);
      final rest = normalized.substring(4);
      return '$countryCode ${rest.substring(0, rest.length > 6 ? 3 : 0)} ${rest.substring(rest.length > 6 ? 3 : 0)}';
    }

    return normalized;
  }

  /// Validate phone number format
  static bool isValidPhoneNumber(String phone) {
    final normalized = _normalizePhoneNumber(phone);
    // Must have at least 10 digits (including country code)
    return normalized.replaceAll('+', '').length >= 10;
  }

  // ─── Advanced Queries ──────────────────────────────────────────────────
  /// Get recently added contacts (last N contacts)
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

  /// Get frequently contacted (if you add a call count field)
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

  /// Batch update contacts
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
  /// Delete all contacts for current user (use with caution!)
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