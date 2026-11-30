
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const ClapApp());
}

// --------------------------------------------------
// CLAP THEME
// --------------------------------------------------

const Color clapPurple = Color(0xFF704477);
const Color clapBackground = Color(0xFFF8F8F9);
const Color clapText = Color(0xFF202027);
const Color clapMuted = Color(0xFF85858F);

class ClapApp extends StatelessWidget {
  const ClapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CLAP',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: clapBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: clapPurple,
          brightness: Brightness.light,
        ),
        fontFamily: 'Arial',
      ),
      home: const AuthGate(),
    );
  }
}

// --------------------------------------------------
// AUTHENTICATION GATE
// --------------------------------------------------

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: clapPurple),
            ),
          );
        }

        if (snapshot.hasData) {
          return const ClapHomePage();
        }

        return const AuthPage();
      },
    );
  }
}

// --------------------------------------------------
// LOGIN AND SIGNUP PAGE
// --------------------------------------------------

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController otpController = TextEditingController();

  bool isLogin = true;
  bool usePhone = false;
  bool obscurePassword = true;
  bool loading = false;
  bool otpSent = false;

  String? verificationId;
  String errorMessage = '';

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    phoneController.dispose();
    otpController.dispose();
    super.dispose();
  }

  void showError(String message) {
    if (!mounted) return;
    setState(() {
      errorMessage = message;
    });
  }

  String readableError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'This email is already registered. Please log in.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Please choose a stronger password.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }

  Future<void> emailAuthentication() async {
    FocusScope.of(context).unfocus();

    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      showError('Please enter your email and password.');
      return;
    }

    setState(() {
      loading = true;
      errorMessage = '';
    });

    try {
      if (isLogin) {
        await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      showError(readableError(e));
    } catch (_) {
      showError('Something went wrong. Please try again.');
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      showError('Enter your email address first.');
      return;
    }

    try {
      await _auth.sendPasswordResetEmail(email: email);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset email sent. Check your inbox.'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      showError(readableError(e));
    }
  }

  Future<void> sendPhoneOtp() async {
    FocusScope.of(context).unfocus();

    final phone = phoneController.text.trim();

    if (phone.isEmpty || !phone.startsWith('+')) {
      showError('Enter your phone number with country code, e.g. +91.');
      return;
    }

    setState(() {
      loading = true;
      errorMessage = '';
    });

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phone,
        timeout: const Duration(seconds: 60),

        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            await _auth.signInWithCredential(credential);
          } on FirebaseAuthException catch (e) {
            showError(readableError(e));
          }
        },

        verificationFailed: (FirebaseAuthException e) {
          showError(readableError(e));
          if (mounted) setState(() => loading = false);
        },

        codeSent: (String id, int? resendToken) {
          if (!mounted) return;

          setState(() {
            verificationId = id;
            otpSent = true;
            loading = false;
            errorMessage = '';
          });
        },

        codeAutoRetrievalTimeout: (String id) {
          verificationId = id;
        },
      );
    } on FirebaseAuthException catch (e) {
      showError(readableError(e));
      if (mounted) setState(() => loading = false);
    } catch (_) {
      showError('Unable to send OTP. Please try again.');
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> verifyPhoneOtp() async {
    final code = otpController.text.trim();

    if (code.isEmpty || verificationId == null) {
      showError('Enter the OTP sent to your phone.');
      return;
    }

    setState(() {
      loading = true;
      errorMessage = '';
    });

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId!,
        smsCode: code,
      );

      await _auth.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      showError(readableError(e));
    } catch (_) {
      showError('OTP verification failed. Please try again.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget inputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool password = false,
    TextInputType keyboard = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      obscureText: password && obscurePassword,
      keyboardType: keyboard,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: clapMuted, size: 20),
        suffixIcon: password
            ? IconButton(
                onPressed: () {
                  setState(() => obscurePassword = !obscurePassword);
                },
                icon: Icon(
                  obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFEAEAEA)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFEAEAEA)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: clapPurple),
        ),
      ),
    );
  }

  Widget primaryButton(String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 53,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: clapPurple,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: loading
            ? const SizedBox(
                height: 21,
                width: 21,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Text(
                text,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 27, vertical: 25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 25),
                const Center(
                  child: Text(
                    'CLAP',
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 7,
                      color: clapPurple,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Center(
                  child: Text(
                    'Your creative industry network.',
                    style: TextStyle(fontSize: 14, color: clapMuted),
                  ),
                ),
                const SizedBox(height: 48),

                Text(
                  usePhone
                      ? 'Continue with phone'
                      : isLogin
                          ? 'Welcome back'
                          : 'Create your account',
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                    color: clapText,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  usePhone
                      ? 'Verify your phone number to continue.'
                      : isLogin
                          ? 'Log in to discover your next opportunity.'
                          : 'Join the creative community on CLAP.',
                  style: const TextStyle(fontSize: 14, color: clapMuted),
                ),
                const SizedBox(height: 27),

                if (!usePhone) ...[
                  inputField(
                    controller: emailController,
                    hint: 'Email address',
                    icon: Icons.email_outlined,
                    keyboard: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 15),
                  inputField(
                    controller: passwordController,
                    hint: 'Password',
                    icon: Icons.lock_outline,
                    password: true,
                  ),
                  if (isLogin)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: resetPassword,
                        child: const Text(
                          'Forgot password?',
                          style: TextStyle(color: clapPurple),
                        ),
                      ),
                    ),
                  const SizedBox(height: 15),
                  primaryButton(
                    isLogin ? 'Log in' : 'Create account',
                    emailAuthentication,
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        setState(() {
                          usePhone = true;
                          errorMessage = '';
                        });
                      },
                      icon: const Icon(Icons.phone_outlined, size: 19),
                      label: const Text('Continue with phone number'),
                      style: TextButton.styleFrom(
                        foregroundColor: clapPurple,
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        setState(() {
                          isLogin = !isLogin;
                          errorMessage = '';
                        });
                      },
                      child: Text.rich(
                        TextSpan(
                          style: const TextStyle(color: clapMuted),
                          children: [
                            TextSpan(
                              text: isLogin
                                  ? "Don't have an account? "
                                  : 'Already have an account? ',
                            ),
                            TextSpan(
                              text: isLogin ? 'Sign up' : 'Log in',
                              style: const TextStyle(
                                color: clapPurple,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  inputField(
                    controller: phoneController,
                    hint: 'Phone number (e.g. +919876543210)',
                    icon: Icons.phone_outlined,
                    keyboard: TextInputType.phone,
                  ),
                  if (otpSent) ...[
                    const SizedBox(height: 15),
                    inputField(
                      controller: otpController,
                      hint: 'Enter 6-digit OTP',
                      icon: Icons.sms_outlined,
                      keyboard: TextInputType.number,
                    ),
                  ],
                  const SizedBox(height: 22),
                  primaryButton(
                    otpSent ? 'Verify OTP' : 'Send OTP',
                    otpSent ? verifyPhoneOtp : sendPhoneOtp,
                  ),
                  const SizedBox(height: 12),
                  if (otpSent)
                    Center(
                      child: TextButton(
                        onPressed: loading
                            ? null
                            : () {
                                setState(() {
                                  otpSent = false;
                                  otpController.clear();
                                });
                              },
                        child: const Text(
                          'Change phone number',
                          style: TextStyle(color: clapPurple),
                        ),
                      ),
                    ),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        setState(() {
                          usePhone = false;
                          otpSent = false;
                          errorMessage = '';
                        });
                      },
                      child: const Text(
                        'Back to email login',
                        style: TextStyle(color: clapPurple),
                      ),
                    ),
                  ),
                ],

                if (errorMessage.isNotEmpty) ...[
                  const SizedBox(height: 15),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEEEE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      errorMessage,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 25),
                const Center(
                  child: Text(
                    'A network for people who create.',
                    style: TextStyle(fontSize: 12, color: clapMuted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// HOME PAGE AND NAVIGATION
// --------------------------------------------------

class ClapHomePage extends StatefulWidget {
  const ClapHomePage({super.key});

  @override
  State<ClapHomePage> createState() => _ClapHomePageState();
}

class _ClapHomePageState extends State<ClapHomePage> {
  int selectedTab = 0;
  String selectedCategory = 'All';

  final List<String> categories = [
    'All', 'Casting', 'Crew', 'Projects', 'Internships',
  ];

  final List<Map<String, String>> opportunities = [
    {
      'type': 'CASTING',
      'title': 'Lead Actress Required',
      'project': 'Independent Short Film',
      'location': 'Hyderabad, India',
      'details': 'Female actor • 20–28 years',
      'payment': 'Paid',
      'category': 'Casting',
      'initials': 'SF',
    },
    {
      'type': 'CREW',
      'title': 'Looking for a Cinematographer',
      'project': 'The Last Frame',
      'location': 'Mumbai, India',
      'details': '2–3 years experience preferred',
      'payment': 'Negotiable',
      'category': 'Crew',
      'initials': 'LF',
    },
    {
      'type': 'PROJECT',
      'title': 'Independent Documentary Project',
      'project': 'Stories of India',
      'location': 'Remote / India',
      'details': 'Open to creative collaborators',
      'payment': 'Collaboration',
      'category': 'Projects',
      'initials': 'SI',
    },
    {
      'type': 'INTERNSHIP',
      'title': 'Film Production Intern',
      'project': 'Studio Collective',
      'location': 'Hyderabad, India',
      'details': 'Students and freshers welcome',
      'payment': 'Internship',
      'category': 'Internships',
      'initials': 'SC',
    },
  ];

  List<Map<String, String>> get filteredOpportunities {
    if (selectedCategory == 'All') return opportunities;
    return opportunities
        .where((item) => item['category'] == selectedCategory)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(bottom: false, child: _buildSelectedPage()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (index) {
          setState(() => selectedTab = index);
        },
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFF0EAF2),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline, size: 28),
            selectedIcon: Icon(Icons.add_circle, size: 28),
            label: 'Post',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Messages',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedPage() {
    switch (selectedTab) {
      case 0:
        return _buildHomeFeed();
      case 1:
        return const ExplorePage();
      case 2:
        return const PlaceholderPage(
          title: 'Create a post',
          subtitle: 'Share an opportunity or project on CLAP.',
          icon: Icons.add_circle_outline,
        );
      case 3:
        return const PlaceholderPage(
          title: 'Messages',
          subtitle: 'Your conversations will appear here.',
          icon: Icons.chat_bubble_outline,
        );
      case 4:
        return const ProfilePage();
      default:
        return _buildHomeFeed();
    }
  }

  Widget _buildHomeFeed() {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                const Text(
                  'CLAP',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3,
                    color: clapPurple,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.notifications_none_rounded),
                ),
                IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.chat_bubble_outline_rounded),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Opportunities',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: clapText,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Find your next creative opportunity.',
                  style: TextStyle(fontSize: 14, color: clapMuted),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 9),
              itemBuilder: (context, index) {
                final category = categories[index];
                final isSelected = selectedCategory == category;
                return ChoiceChip(
                  label: Text(category),
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() => selectedCategory = category);
                  },
                  showCheckmark: false,
                  selectedColor: clapPurple,
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : clapText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  side: BorderSide(
                    color: isSelected
                        ? clapPurple
                        : const Color(0xFFEAEAEA),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                );
              },
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 27, 20, 14),
            child: Row(
              children: [
                const Text(
                  'Latest opportunities',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: clapText,
                  ),
                ),
                const Spacer(),
                Text(
                  '${filteredOpportunities.length} listings',
                  style: const TextStyle(fontSize: 12, color: clapMuted),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => OpportunityCard(
                opportunity: filteredOpportunities[index],
              ),
              childCount: filteredOpportunities.length,
            ),
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------
// EXPLORE PAGE
// --------------------------------------------------

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final TextEditingController searchController = TextEditingController();
  String searchText = '';

  final List<Map<String, dynamic>> exploreCategories = [
    {'title': 'Projects', 'icon': Icons.movie_outlined},
    {'title': 'People', 'icon': Icons.person_search_outlined},
    {'title': 'Casting', 'icon': Icons.campaign_outlined},
    {'title': 'Crew', 'icon': Icons.groups_outlined},
    {'title': 'Internships', 'icon': Icons.school_outlined},
    {'title': 'Collaborations', 'icon': Icons.handshake_outlined},
  ];

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredCategories = exploreCategories.where((item) {
      return item['title']
          .toString()
          .toLowerCase()
          .contains(searchText.toLowerCase());
    }).toList();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 25, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Explore',
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                    color: clapText,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Discover people, projects and opportunities.',
                  style: TextStyle(fontSize: 14, color: clapMuted),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: searchController,
                  onChanged: (value) {
                    setState(() => searchText = value);
                  },
                  decoration: InputDecoration(
                    hintText: 'Search anything on CLAP...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: clapMuted,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: clapPurple,
                    ),
                    suffixIcon: searchText.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              searchController.clear();
                              setState(() => searchText = '');
                            },
                            icon: const Icon(Icons.close),
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                const Text(
                  'Discover categories',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: clapText,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final item = filteredCategories[index];
                return ExploreCategoryCard(
                  title: item['title'],
                  icon: item['icon'],
                );
              },
              childCount: filteredCategories.length,
            ),
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.65,
            ),
          ),
        ),
        if (filteredCategories.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(25),
              child: Center(
                child: Text(
                  'No matching categories found.',
                  style: TextStyle(color: clapMuted),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// --------------------------------------------------
// EXPLORE CATEGORY CARD
// --------------------------------------------------

class ExploreCategoryCard extends StatelessWidget {
  final String title;
  final IconData icon;

  const ExploreCategoryCard({
    super.key,
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEDEDEF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: clapPurple, size: 25),
          const SizedBox(height: 11),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: clapText,
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------
// OPPORTUNITY CARD
// --------------------------------------------------

class OpportunityCard extends StatelessWidget {
  final Map<String, String> opportunity;

  const OpportunityCard({
    super.key,
    required this.opportunity,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFEDEDEF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0EAF2),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  opportunity['initials']!,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: clapPurple,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      opportunity['project']!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: clapText,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      opportunity['type']!,
                      style: const TextStyle(
                        fontSize: 10,
                        letterSpacing: 1,
                        fontWeight: FontWeight.bold,
                        color: clapPurple,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {},
                icon: const Icon(
                  Icons.bookmark_border,
                  color: clapMuted,
                  size: 22,
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Text(
            opportunity['title']!,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: clapText,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 15,
                color: clapMuted,
              ),
              const SizedBox(width: 5),
              Text(
                opportunity['location']!,
                style: const TextStyle(fontSize: 12, color: clapMuted),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            opportunity['details']!,
            style: const TextStyle(fontSize: 12, color: clapMuted),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F1F4),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  opportunity['payment']!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: clapPurple,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Opportunity details will be added next.',
                      ),
                    ),
                  );
                },
                child: const Text(
                  'View details',
                  style: TextStyle(
                    color: clapPurple,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------
// PROFILE PAGE WITH SIGN OUT
// --------------------------------------------------

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.person_outline, size: 55, color: clapPurple),
            const SizedBox(height: 18),
            const Text(
              'Your profile',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: clapText,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              user?.email ?? user?.phoneNumber ?? 'Signed in to CLAP',
              textAlign: TextAlign.center,
              style: const TextStyle(color: clapMuted, fontSize: 14),
            ),
            const SizedBox(height: 25),
            OutlinedButton.icon(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: clapPurple,
                side: const BorderSide(color: clapPurple),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------
// PLACEHOLDER PAGES
// --------------------------------------------------

class PlaceholderPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  const PlaceholderPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 55, color: clapPurple),
            const SizedBox(height: 18),
            Text(
              title,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: clapText,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: clapMuted, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
