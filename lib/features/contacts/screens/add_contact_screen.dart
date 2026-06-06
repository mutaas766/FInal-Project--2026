import 'package:flutter/material.dart';
import '../services/contact_service.dart';



// ─── Color Palette (matches HomeScreen & ContactsScreen) ─────────────────────
const Color kNavy       = Color(0xFF1A2B6D);
const Color kBlue       = Color(0xFF2563EB);
const Color kBlueLight  = Color(0xFFDBEAFE);
const Color kPink       = Color(0xFFEC4899);
const Color kPinkLight  = Color(0xFFFCE7F3);
const Color kBackground = Color(0xFFF5F7FF);
const Color kTextDark   = Color(0xFF1A2B6D);
const Color kTextMuted  = Color(0xFF6B7280);
// ─────────────────────────────────────────────────────────────────────────────

class AddContactScreen extends StatefulWidget {
  /// When provided, the screen switches to Edit mode.
  final String? contactId;
  final String? existingName;
  final String? existingPhone;

  const AddContactScreen({
    super.key,
    this.contactId,
    this.existingName,
    this.existingPhone,
  });

  @override
  State<AddContactScreen> createState() => _AddContactScreenState();
}

class _AddContactScreenState extends State<AddContactScreen> {
  final _nameController  = TextEditingController();
  final _phoneController = TextEditingController();
  final _nameFocus       = FocusNode();
  final _phoneFocus      = FocusNode();

  final ContactService _contactService = ContactService();

  bool isLoading = false;
  bool get isEditMode => widget.contactId != null;

  @override
  void initState() {
    super.initState();
    // Pre-fill fields in edit mode
    if (isEditMode) {
      _nameController.text  = widget.existingName  ?? '';
      _phoneController.text = widget.existingPhone ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _nameFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  Future<void> saveContact() async {
    if (_nameController.text.isEmpty || _phoneController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: kPink,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.white),
              SizedBox(width: 10),
              Text("Please fill in all fields",
                  style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    if (isEditMode) {
      await _contactService.updateContact(
        id:    widget.contactId!,
        name:  _nameController.text.trim(),
        phone: _phoneController.text.trim(),
      );
    } else {
      await _contactService.addContact(
        name:  _nameController.text.trim(),
        phone: _phoneController.text.trim(),
      );
    }

    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: CustomScrollView(
        slivers: [
          // ── Gradient App Bar ─────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 160,
            pinned: true,
            backgroundColor: kNavy,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(20, 0, 0, 16),
              title: Text(
                isEditMode ? "Edit Contact" : "Add Contact",
                style: const TextStyle(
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
                    child: Icon(
                      isEditMode
                          ? Icons.edit_note_rounded
                          : Icons.person_add_alt_1_rounded,
                      size: 72,
                      color: Colors.white.withOpacity(0.12),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Form Body ────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Avatar Preview ───────────────────────────────────────
                  Center(
                    child: ValueListenableBuilder(
                      valueListenable: _nameController,
                      builder: (_, __, ___) {
                        final initial = _nameController.text.isNotEmpty
                            ? _nameController.text[0].toUpperCase()
                            : '?';
                        return Container(
                          width: 80,
                          height: 80,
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
                                fontSize: 34,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 8),

                  Center(
                    child: Text(
                      isEditMode
                          ? "Update contact details below"
                          : "Fill in the contact details below",
                      style: const TextStyle(
                          color: kTextMuted, fontSize: 13),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // ── Name Field ───────────────────────────────────────────
                  _buildLabel("Full Name"),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _nameController,
                    focusNode: _nameFocus,
                    hint: "e.g. Amina Hassan",
                    icon: Icons.person_outline_rounded,
                    inputType: TextInputType.name,
                    onSubmit: () => FocusScope.of(context).requestFocus(_phoneFocus),
                  ),

                  const SizedBox(height: 20),

                  // ── Phone Field ──────────────────────────────────────────
                  _buildLabel("Phone Number"),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _phoneController,
                    focusNode: _phoneFocus,
                    hint: "e.g. +252 63 000 0000",
                    icon: Icons.phone_outlined,
                    inputType: TextInputType.phone,
                    onSubmit: () => saveContact(),
                  ),

                  const SizedBox(height: 40),

                  // ── Save Button ──────────────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : saveContact,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Ink(
                        decoration: BoxDecoration(
                          gradient: isLoading
                              ? null
                              : const LinearGradient(
                                  colors: [kBlue, kPink],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                          color: isLoading ? Colors.grey.shade300 : null,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Center(
                          child: isLoading
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    color: kBlue,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      isEditMode
                                          ? Icons.check_circle_outline_rounded
                                          : Icons.save_rounded,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      isEditMode
                                          ? "Update Contact"
                                          : "Save Contact",
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── Cancel ───────────────────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                              color: kBlue.withOpacity(0.3)),
                        ),
                      ),
                      child: const Text(
                        "Cancel",
                        style: TextStyle(
                          color: kTextMuted,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Label ────────────────────────────────────────────────────────────────
  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: kTextDark,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
      ),
    );
  }

  // ─── Text Field ───────────────────────────────────────────────────────────
  Widget _buildTextField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    required IconData icon,
    required TextInputType inputType,
    required VoidCallback onSubmit,
  }) {
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (_, __, ___) {
        final isFilled = controller.text.isNotEmpty;
        return TextField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: inputType,
          onSubmitted: (_) => onSubmit(),
          style: const TextStyle(
              color: kTextDark, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                const TextStyle(color: kTextMuted, fontWeight: FontWeight.normal),
            prefixIcon: Container(
              margin: const EdgeInsets.all(10),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isFilled ? kBlueLight : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon,
                  size: 18,
                  color: isFilled ? kBlue : kTextMuted),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 18),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                  color: isFilled
                      ? kBlue.withOpacity(0.4)
                      : Colors.grey.shade200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: kBlue, width: 2),
            ),
          ),
        );
      },
    );
  }
}