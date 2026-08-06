import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/contact_service.dart';
import 'add_contact_screen.dart';

// ─── Color Palette (matches HomeScreen) ──────────────────────────────────────
const Color kNavy      = Color(0xFF1A2B6D);
const Color kBlue      = Color(0xFF2563EB);
const Color kBlueLight = Color(0xFFDBEAFE);
const Color kPink      = Color(0xFFEC4899);
const Color kPinkLight = Color(0xFFFCE7F3);
const Color kBackground= Color(0xFFF5F7FF);
const Color kTextDark  = Color(0xFF1A2B6D);
const Color kTextMuted = Color(0xFF6B7280);
// ─────────────────────────────────────────────────────────────────────────────

Future<String?> selectContact(
  BuildContext context,
  List contacts,
) async {
  return await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) {
      return Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              "Select Contact",
              style: TextStyle(
                color: kTextDark,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: contacts.length,
                itemBuilder: (context, index) {
                  final contact = contacts[index];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: kBlueLight,
                      child: Text(
                        (contact['name'] as String).isNotEmpty
                            ? contact['name'][0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                            color: kBlue, fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text(contact['name'],
                        style: const TextStyle(
                            color: kTextDark, fontWeight: FontWeight.w600)),
                    subtitle: Text(contact['phone'],
                        style: const TextStyle(color: kTextMuted)),
                    onTap: () => Navigator.pop(context, contact['phone']),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

class ContactsScreen extends StatelessWidget {
  ContactsScreen({super.key});

  final ContactService _contactService = ContactService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: CustomScrollView(
        slivers: [
          // ── Gradient App Bar ───────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 140,
            pinned: true,
            backgroundColor: kNavy,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(20, 0, 0, 16),
              title: const Text(
                "Emergency Contacts",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [kNavy, Color(0xFF3B4FD8), Color(0xFFBE3A8E)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 50, 20, 0),
                    child: Icon(Icons.contacts_rounded,
                        size: 64, color: Colors.white.withValues(alpha: 0.12)),
                  ),
                ),
              ),
            ),
          ),

          // ── Info banner about favorites ───────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kPinkLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.star_rounded, color: kPink, size: 20),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        "Star a contact to share your live location with them during an SOS.",
                        style: TextStyle(color: kTextDark, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Contact List ───────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: StreamBuilder<QuerySnapshot>(
              stream: _contactService.getContacts(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(
                    height: 300,
                    child: Center(
                      child: CircularProgressIndicator(color: kBlue),
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return SizedBox(
                    height: 400,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: kBlueLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.person_add_alt_1_rounded,
                                size: 48, color: kBlue),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            "No emergency contacts yet",
                            style: TextStyle(
                              color: kTextMuted,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            "Tap + to add your first contact",
                            style: TextStyle(color: kTextMuted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final contacts = snapshot.data!.docs;

                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Count badge
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Row(
                          children: [
                            Container(
                              width: 4, height: 18,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [kPink, kBlue],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              "${contacts.length} Contact${contacts.length == 1 ? '' : 's'}",
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: kTextDark,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Contact cards
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: contacts.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final contact = contacts[index];
                          final name = contact['name'] as String;
                          final initial = name.isNotEmpty
                              ? name[0].toUpperCase()
                              : '?';
                          final data = contact.data() as Map<String, dynamic>;
                          final isFavorite = data['favorite'] == true;

                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: isFavorite
                                  ? Border.all(color: kPink.withValues(alpha: 0.4), width: 1.5)
                                  : null,
                              boxShadow: [
                                BoxShadow(
                                  color: kBlue.withValues(alpha: 0.07),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              leading: Container(
                                width: 48,
                                height: 48,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [kBlue, Color(0xFF7C3AED)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    initial,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 20,
                                    ),
                                  ),
                                ),
                              ),
                              title: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      name,
                                      style: const TextStyle(
                                        color: kTextDark,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (isFavorite) ...[
                                    const SizedBox(width: 6),
                                    const Icon(Icons.star_rounded, color: kPink, size: 16),
                                  ],
                                ],
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Row(
                                  children: [
                                    const Icon(Icons.phone_outlined,
                                        size: 13, color: kTextMuted),
                                    const SizedBox(width: 4),
                                    Text(
                                      contact['phone'],
                                      style: const TextStyle(
                                          color: kTextMuted, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // ── Favorite Toggle ──────────────────────
                                  _ActionButton(
                                    icon: isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                                    color: kPink,
                                    bgColor: kPinkLight,
                                    onTap: () async {
                                      try {
                                        await _contactService.toggleFavorite(
                                            contact.id, isFavorite);
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Could not update favorite: $e'),
                                              backgroundColor: Colors.red,
                                            ),
                                          );
                                        }
                                      }
                                    },
                                  ),
                                  const SizedBox(width: 6),
                                  // ── Edit Button ──────────────────────────
                                  _ActionButton(
                                    icon: Icons.edit_outlined,
                                    color: kBlue,
                                    bgColor: kBlueLight,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AddContactScreen(
                                            contactId: contact.id,
                                            existingName: contact['name'],
                                            existingPhone: contact['phone'],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(width: 6),
                                  // ── Delete Button ────────────────────────
                                  _ActionButton(
                                    icon: Icons.delete_outline_rounded,
                                    color: Colors.grey.shade600,
                                    bgColor: Colors.grey.shade100,
                                    onTap: () => _confirmDelete(
                                        context, contact.id, name),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),

      // ── FAB ────────────────────────────────────────────────────────────────
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddContactScreen()),
        ),
        backgroundColor: kPink,
        icon: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
        label: const Text(
          "Add Contact",
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  // ─── Delete Confirmation ────────────────────────────────────────────────
  void _confirmDelete(
      BuildContext context, String contactId, String name) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        title: const Text("Remove Contact",
            style: TextStyle(
                color: kTextDark, fontWeight: FontWeight.bold)),
        content: Text(
          "Remove $name from your emergency contacts?",
          style: const TextStyle(color: kTextMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel",
                style: TextStyle(color: kTextMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kPink,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              _contactService.deleteContact(contactId);
              Navigator.pop(context);
            },
            child: const Text("Remove",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

// ─── Reusable Action Button ───────────────────────────────────────────────────
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }
}