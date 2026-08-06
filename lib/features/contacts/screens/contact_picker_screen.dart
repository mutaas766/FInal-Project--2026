import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';


// Color constants (match your existing app)
const Color kNavy       = Color(0xFF1A2B6D);
const Color kBlue       = Color(0xFF2563EB);
const Color kBlueLight  = Color(0xFFDBEAFE);
const Color kPink       = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kTextDark   = Color(0xFF1A2B6D);
const Color kTextMuted  = Color(0xFF6B7280);

class ContactPickerScreen extends StatefulWidget {
  const ContactPickerScreen({super.key});

  @override
  State<ContactPickerScreen> createState() => _ContactPickerScreenState();
}

class _ContactPickerScreenState extends State<ContactPickerScreen> {
  List<Contact> allContacts = [];
  List<Contact> filteredContacts = [];
  bool isLoading = true;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    try {
      // Request permission — current flutter_contacts API uses
      // permissions.request(PermissionType.readWrite) instead of the old
      // requestPermission() boolean call.
      final status =
          await FlutterContacts.permissions.request(PermissionType.readWrite);

      if (status == PermissionStatus.granted) {
        // getContacts(...) -> getAll(properties: ...) in the current API
        final contacts = await FlutterContacts.getAll(
          properties: {ContactProperty.phone},
        );
        setState(() {
          allContacts = contacts.where((c) => c.phones.isNotEmpty).toList();
          filteredContacts = allContacts;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Contacts permission denied'),
              backgroundColor: kPink,
            ),
          );
        }
      }
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading contacts: $e'),
            backgroundColor: kPink,
          ),
        );
      }
    }
  }

  void _filterContacts(String query) {
    setState(() {
      searchQuery = query;
      if (query.isEmpty) {
        filteredContacts = allContacts;
      } else {
        final lowerQuery = query.toLowerCase();
        filteredContacts = allContacts
            .where((contact) =>
                (contact.displayName ?? '').toLowerCase().contains(lowerQuery))
            .toList();
      }
    });
  }

  String _getPhoneNumber(Contact contact) {
    if (contact.phones.isNotEmpty) {
      return contact.phones.first.number.replaceAll(RegExp(r'[^\d+]'), '');
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: CustomScrollView(
        slivers: [
          // ── Gradient App Bar ─────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 140,
            pinned: true,
            backgroundColor: kNavy,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(20, 0, 0, 16),
              title: const Text(
                "Import Contact",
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
                child: const Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(0, 30, 20, 0),
                    child: Icon(
                      Icons.import_contacts_rounded,
                      size: 72,
                      color: Color.fromARGB(31, 255, 255, 255),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Search Bar ─────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: _filterContacts,
                decoration: InputDecoration(
                  hintText: 'Search contacts...',
                  hintStyle:
                      const TextStyle(color: kTextMuted),
                  prefixIcon: const Icon(Icons.search_rounded, color: kBlue),
                  suffixIcon: searchQuery.isNotEmpty
                      ? GestureDetector(
                          onTap: () {
                            _filterContacts('');
                          },
                          child: const Icon(Icons.close_rounded,
                              color: kTextMuted),
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                        color: Colors.grey.shade200),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: kBlue, width: 2),
                  ),
                ),
              ),
            ),
          ),

          // ── Contact List ────────────────────────────────────────────────
          if (isLoading)
            SliverFillRemaining(
              child: Center(
                child: CircularProgressIndicator(color: kBlue),
              ),
            )
          else if (filteredContacts.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.contacts_rounded,
                        size: 64, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text(
                      searchQuery.isEmpty
                          ? 'No contacts found'
                          : 'No results for "$searchQuery"',
                      style: const TextStyle(color: kTextMuted, fontSize: 16),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final contact = filteredContacts[index];
                    final phoneNumber = _getPhoneNumber(contact);
                    final displayName =
                        (contact.displayName?.isNotEmpty ?? false)
                            ? contact.displayName!
                            : 'Unknown';
                    final initial =
                        displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(context, {
                              'name': displayName,
                              'phone': phoneNumber,
                            });
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              children: [
                                // ── Avatar ──────────────────────────────
                                Container(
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
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),

                                const SizedBox(width: 12),

                                // ── Contact Info ───────────────────────
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: kTextDark,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        phoneNumber,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: kTextMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(width: 12),

                                // ── Arrow Icon ────────────────────────
                                const Icon(Icons.arrow_forward_rounded,
                                    color: kBlue, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  childCount: filteredContacts.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}