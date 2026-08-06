import 'package:bsafe/core/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:lottie/lottie.dart';
import '../../auth/screens/login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _controller = PageController();
  int currentIndex = 0;
  late AnimationController _titleController;
  late AnimationController _descController;

  final List<Map<String, String>> onboardingData = [
    {
      // got error
      "animation": "assets/animations/staysaveeverywhere.json",
      "title": "Stay Safe Anywhere",
      "desc": "Your personal safety companion ready when you need help.",
    },
    {
      // got error
      "animation": "assets/animations/sharelivelocation.json",
      "title": "Share Live Location",
      "desc": "Let your trusted contacts know where you are in real time.",
    },
    {
      "animation": "assets/animations/safe done.json",
      "title": "One Tap SOS",
      "desc": "Send emergency alerts instantly with your location.",
    },
    {
      // got error
      "animation": "assets/animations/connected.json",
      "title": "Connected Protection",
      "desc": "Stay connected with family and friends anytime.",
    },
  ];

  @override
  void initState() {
    super.initState();
    _titleController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _descController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _titleController.forward();
  }

  void nextPage() {
    if (currentIndex < onboardingData.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    } else {
      goToLogin();
    }
  }

  void goToLogin() async {
    await StorageService.setOnboardingSeen();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // TOP: Skip button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(onPressed: goToLogin, child: const Text("Skip")),
                ],
              ),
            ),

            // PAGE VIEW
            Expanded(
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (index) {
                  setState(() => currentIndex = index);
                  // Restart animations on page change
                  _titleController.reset();
                  _descController.reset();
                  _titleController.forward();
                  Future.delayed(const Duration(milliseconds: 200), () {
                    if (mounted) {
                      _descController.forward();
                    }
                  });
                },
                itemCount: onboardingData.length,
                itemBuilder: (context, index) {
                  final item = onboardingData[index];

                  return Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // ✅ LOTTIE ANIMATION with scale transition
                        ScaleTransition(
                          scale: Tween<double>(begin: 0.8, end: 1.0).animate(
                            CurvedAnimation(
                              parent: _titleController,
                              curve: Curves.elasticOut,
                            ),
                          ),
                          child: Container(
                            height: 300,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F4FF),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Lottie.asset(
                              item["animation"]!,
                              fit: BoxFit.contain,
                              repeat: true,
                              reverse: false,
                            ),
                          ),
                        ),

                        const SizedBox(height: 50),

                        // ✅ TITLE with fade + slide animation
                        FadeTransition(
                          opacity: Tween<double>(begin: 0, end: 1).animate(
                            CurvedAnimation(
                              parent: _titleController,
                              curve: Curves.easeOut,
                            ),
                          ),
                          child: SlideTransition(
                            position:
                                Tween<Offset>(
                                  begin: const Offset(0, 0.3),
                                  end: Offset.zero,
                                ).animate(
                                  CurvedAnimation(
                                    parent: _titleController,
                                    curve: Curves.easeOut,
                                  ),
                                ),
                            child: Text(
                              item["title"]!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E3A8A),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 15),

                        // ✅ DESCRIPTION with fade + slide animation (delayed)
                        FadeTransition(
                          opacity: Tween<double>(begin: 0, end: 1).animate(
                            CurvedAnimation(
                              parent: _descController,
                              curve: Curves.easeOut,
                            ),
                          ),
                          child: SlideTransition(
                            position:
                                Tween<Offset>(
                                  begin: const Offset(0, 0.2),
                                  end: Offset.zero,
                                ).animate(
                                  CurvedAnimation(
                                    parent: _descController,
                                    curve: Curves.easeOut,
                                  ),
                                ),
                            child: Text(
                              item["desc"]!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black54,
                                height: 1.6,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // DOTS INDICATOR
            SmoothPageIndicator(
              controller: _controller,
              count: onboardingData.length,
              effect: const ExpandingDotsEffect(
                activeDotColor: Color(0xFF1E3A8A),
                dotHeight: 8,
                dotWidth: 8,
              ),
            ),

            const SizedBox(height: 30),

            // BOTTOM BUTTON
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 4,
                  ),
                  onPressed: nextPage,
                  child: Text(
                    currentIndex == onboardingData.length - 1
                        ? "Get Started"
                        : "Next",
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
