import 'dart:ui';

import 'create_project.dart';
import '../models/user_model.dart';

import 'package:flutter/material.dart';

class PostLandingPage extends StatelessWidget {
  final UserModel profile;

  const PostLandingPage({super.key, required this.profile});
  static const Color purple = Color(0xFF704477);

  void _showCreateOptions(BuildContext context) {
    final pageContext = context;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
          decoration: const BoxDecoration(
            color: Color(0xFFF9F6FB),
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Create something',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF29212D),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Choose what you want to share with the community.',
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 24),
              _option(
                sheetContext,
                pageContext: pageContext,
                icon: Icons.movie_creation_outlined,
                title: 'Create a project',
                subtitle: 'Showcase a creative project.',
              ),
              const SizedBox(height: 14),
              _option(
                sheetContext,
                pageContext: pageContext,
                icon: Icons.work_outline_rounded,
                title: 'Post an opportunity',
                subtitle: 'Find people for your next project.',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _option(
    BuildContext context, {
    required BuildContext pageContext,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return InkWell(
      onTap: () {
        Navigator.pop(context);

        if (title == 'Create a project') {
          Navigator.of(pageContext).push(
            MaterialPageRoute(
              builder: (_) => CreateProjectScreen(currentUser: profile),
            ),
          );
        } else {
          ScaffoldMessenger.of(pageContext).showSnackBar(
            const SnackBar(
              content: Text('Opportunity creation is coming next.'),
            ),
          );
        }
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: purple.withValues(alpha: 0.12)),
        ),
        child: Row(
          children: [
            Container(
              height: 50,
              width: 50,
              decoration: BoxDecoration(
                color: purple.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: purple, size: 25),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 16),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F0F8),
      body: Stack(
        children: [
          Positioned(top: -100, right: -80, child: _glow(260)),
          Positioned(bottom: -100, left: -100, child: _glow(280)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 42,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: purple.withValues(alpha: 0.10),
                            blurRadius: 35,
                            offset: const Offset(0, 15),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            height: 104,
                            width: 104,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: purple.withValues(alpha: 0.10),
                              boxShadow: [
                                BoxShadow(
                                  color: purple.withValues(alpha: 0.16),
                                  blurRadius: 30,
                                  spreadRadius: 5,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.add_rounded,
                              size: 58,
                              color: purple,
                            ),
                          ),
                          const SizedBox(height: 30),
                          const Text(
                            'Create something\nworth sharing.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 29,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF29212D),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Bring your ideas, projects and creative\nopportunities to the CLAP community.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.6,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 34),
                          SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: ElevatedButton(
                              onPressed: () => _showCreateOptions(context),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: purple,
                                foregroundColor: Colors.white,
                                elevation: 5,
                                shadowColor: purple.withValues(alpha: 0.3),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Start creating',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Icon(Icons.arrow_forward_rounded),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glow(double size) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: purple.withValues(alpha: 0.12),
      ),
    );
  }
}
