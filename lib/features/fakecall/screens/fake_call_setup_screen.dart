import 'package:bsafe/features/fakecall/screens/fake_call_incoming_screen.dart';
import 'package:flutter/material.dart';
import '../../../../../features/fakecall/screens/fake_call_incoming_screen.dart';
// ─── Color Palette ────────────────────────────────────────────────────────────
const Color kNavy       = Color(0xFF1A2B6D);
const Color kBlue       = Color(0xFF2563EB);
const Color kBlueLight  = Color(0xFFDBEAFE);
const Color kPink       = Color(0xFFEC4899);
const Color kPinkLight  = Color(0xFFFCE7F3);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite  = Color(0xFFFFFFFF);
const Color kTextDark   = Color(0xFF1A2B6D);
const Color kTextMuted  = Color(0xFF6B7280);
// ─────────────────────────────────────────────────────────────────────────────

class FakeCallSetupScreen extends StatefulWidget {
  const FakeCallSetupScreen({super.key});

  @override
  State<FakeCallSetupScreen> createState() => _FakeCallSetupScreenState();
}

class _FakeCallSetupScreenState extends State<FakeCallSetupScreen> {
  final TextEditingController _nameController =
      TextEditingController(text: 'Mom');
  int _delaySeconds = 5;
  String _selectedAvatar = '👩';

  final List<String> _avatars = [
    '👩', '👨', '👧', '👦', '👴', '👵',
    '👮', '👩‍⚕️', '👨‍⚕️', '🧑', '👩‍💼', '👨‍💼',
  ];

  final List<int> _delays = [3, 5, 10, 15, 30];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _startFakeCall() {
    final name = _nameController.text.trim().isEmpty
        ? 'Unknown'
        : _nameController.text.trim();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FakeCallCountdownScreen(
          callerName: name,
          callerAvatar: _selectedAvatar,
          delaySeconds: _delaySeconds,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: Column(
        children: [
          // ── Header ────────────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 56, 20, 28),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [kNavy, Color(0xFF3B4FD8), Color(0xFFBE3A8E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                bottomLeft:  Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.arrow_back,
                        color: Colors.white, size: 22),
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Fake Call',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold)),
                    Text('Set up your escape call',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.75),
                            fontSize: 13)),
                  ],
                ),
              ],
            ),
          ),

          // ── Form ──────────────────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),

                  // ── Caller Name ──────────────────────────────────────
                  _sectionLabel('Caller Name'),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: kTextDark),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: kCardWhite,
                      hintText: 'e.g. Mom, Police, Doctor',
                      hintStyle: const TextStyle(color: kTextMuted),
                      prefixIcon:
                          const Icon(Icons.person_outline, color: kBlue),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            BorderSide(color: kBlue.withOpacity(0.2)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: kBlue, width: 1.5),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Avatar Picker ────────────────────────────────────
                  _sectionLabel('Caller Avatar'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: kCardWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kBlue.withOpacity(0.1)),
                    ),
                    child: GridView.count(
                      crossAxisCount: 6,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      children: _avatars.map((a) {
                        final selected = a == _selectedAvatar;
                        return GestureDetector(
                          onTap: () =>
                              setState(() => _selectedAvatar = a),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected
                                  ? kBlue.withOpacity(0.15)
                                  : kBackground,
                              border: Border.all(
                                color:
                                    selected ? kBlue : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Text(a,
                                  style: const TextStyle(fontSize: 22)),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Delay Timer ──────────────────────────────────────
                  _sectionLabel('Call arrives in'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: kCardWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kBlue.withOpacity(0.1)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: _delays.map((d) {
                        final selected = d == _delaySeconds;
                        return GestureDetector(
                          onTap: () =>
                              setState(() => _delaySeconds = d),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color:
                                  selected ? kBlue : kBackground,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? kBlue
                                    : kBlue.withOpacity(0.2),
                              ),
                            ),
                            child: Text(
                              '${d}s',
                              style: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : kTextDark,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // ── Preview Card ─────────────────────────────────────
                  _sectionLabel('Preview'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [kNavy, Color(0xFF2C3FAF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.15),
                          ),
                          child: Center(
                            child: Text(_selectedAvatar,
                                style: const TextStyle(fontSize: 28)),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _nameController.text.isEmpty
                                  ? 'Unknown'
                                  : _nameController.text,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Incoming call in ${_delaySeconds}s',
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.7),
                                  fontSize: 12),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.call,
                              color: Colors.greenAccent, size: 22),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // ── Start Button ─────────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [kBlue, kNavy],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: kBlue.withOpacity(0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: _startFakeCall,
                        icon: const Icon(Icons.phone_in_talk,
                            color: Colors.white),
                        label: const Text(
                          'Schedule Fake Call',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [kPink, kBlue],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Text(label,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: kTextDark)),
      ],
    );
  }
}