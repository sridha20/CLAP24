
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'models/user_model.dart';
import 'services/user_service.dart';

const Color clapPurple = Color(0xFF704477);
const Color clapBackground = Color(0xFFF8F8F9);
const Color clapText = Color(0xFF202027);
const Color clapMuted = Color(0xFF85858F);

// Converts Hindi numerals into English numerals.
class EnglishDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final converted = newValue.text.replaceAllMapped(
      RegExp(r'[\u0966-\u096F]'),
      (match) {
        return String.fromCharCode(
          match.group(0)!.codeUnitAt(0) - 0x0966 + 0x0030,
        );
      },
    );

    return newValue.copyWith(
      text: converted,
      selection: newValue.selection,
    );
  }
}

// Forces all email input to lowercase.
class LowerCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toLowerCase(),
      selection: newValue.selection,
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Connect to local Firebase emulators during development only.
  if (kDebugMode) {
    await FirebaseAuth.instance.useAuthEmulator(
      '127.0.0.1',
      9099,
    );

    FirebaseFirestore.instance.useFirestoreEmulator(
      '127.0.0.1',
      8080,
    );
  }

  runApp(const ClapApp());
}

class ClapApp extends StatelessWidget {
  const ClapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CLAP',
      debugShowCheckedModeBanner: false,
      locale: const Locale('en', 'US'),
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: clapBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: clapPurple,
          brightness: Brightness.light,
        ),
        fontFamily: 'Roboto',
      ),
      home: const AuthGate(),
    );
  }
}

// Checks whether the user is logged in.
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

        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text('Unable to check your login status.'),
            ),
          );
        }

        final user = snapshot.data;

        if (user == null) {
          return const AuthPage();
        }

        return AuthenticatedUserGate(
          key: ValueKey(user.uid),
          user: user,
        );
      },
    );
  }
}

// Checks Firestore and creates a profile only when one does not exist.
class AuthenticatedUserGate extends StatefulWidget {
  final User user;

  const AuthenticatedUserGate({
    super.key,
    required this.user,
  });

  @override
  State<AuthenticatedUserGate> createState() =>
      _AuthenticatedUserGateState();
}

class _AuthenticatedUserGateState
    extends State<AuthenticatedUserGate> {
  late Future<void> profileFuture;

  @override
  void initState() {
    super.initState();
    profileFuture = ensureUserProfile();
  }

  Future<void> ensureUserProfile() async {
    final userService = UserService();

    final existingProfile =
        await userService.getUserProfile(widget.user.uid);

    if (existingProfile != null) {
      return;
    }

    final user = widget.user;

    final userModel = UserModel(
      uid: user.uid,
      email: user.email ?? '',
      phoneNumber: user.phoneNumber ?? '',
      createdAt: DateTime.now(),
      fullName: user.displayName ??
          (user.email != null
              ? user.email!.split('@').first
              : 'CLAP Member'),
    );

    await userService.createUserProfile(userModel);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: clapPurple),
            ),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_outlined,
                      size: 48,
                      color: clapPurple,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Unable to create or load your profile.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Please check your connection and try again.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: clapMuted),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          profileFuture = ensureUserProfile();
                        });
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: clapPurple,
                      ),
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return const ClapHomePage();
      },
    );
  }
}

// Authentication screen.
class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final phoneController = TextEditingController();
  final otpController = TextEditingController();

  bool isLogin = true;
  bool isLoading = false;
  bool obscurePassword = true;
  bool otpSent = false;

  String verificationId = '';

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    phoneController.dispose();
    otpController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> authenticateWithEmail() async {
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      showMessage('Please enter your email and password.');
      return;
    }

    if (!email.contains('@')) {
      showMessage('Please enter a valid email address.');
      return;
    }

    if (!isLogin && password.length < 6) {
      showMessage('Password must contain at least 6 characters.');
      return;
    }

    setState(() => isLoading = true);

    try {
      if (isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Authentication failed.');
    } catch (e) {
      showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> resetPassword() async {
    final email = emailController.text.trim().toLowerCase();

    if (email.isEmpty) {
      showMessage('Enter your email address first.');
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      showMessage('Password reset email sent. Check your inbox.');
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Could not send reset email.');
    }
  }

  Future<void> sendPhoneOTP() async {
    final phone = phoneController.text.trim();

    if (phone.isEmpty || phone.length < 10) {
      showMessage('Enter a valid phone number.');
      return;
    }

    setState(() => isLoading = true);

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (PhoneAuthCredential credential) async {
          await FirebaseAuth.instance.signInWithCredential(credential);
        },
        verificationFailed: (FirebaseAuthException e) {
          showMessage(e.message ?? 'Phone verification failed.');
        },
        codeSent: (String id, int? resendToken) {
          if (!mounted) return;

          setState(() {
            verificationId = id;
            otpSent = true;
          });

          showMessage('Verification code sent.');
        },
        codeAutoRetrievalTimeout: (String id) {
          verificationId = id;
        },
      );
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Could not send OTP.');
    } catch (e) {
      showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> verifyPhoneOTP() async {
    final code = otpController.text.trim();

    if (code.isEmpty || verificationId.isEmpty) {
      showMessage('Enter the verification code.');
      return;
    }

    setState(() => isLoading = true);

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: code,
      );

      await FirebaseAuth.instance.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Invalid verification code.');
    } catch (e) {
      showMessage('Verification failed. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  InputDecoration fieldDecoration(
    String label,
    IconData icon, {
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: clapMuted),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEAE8ED)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: clapPurple, width: 1.5),
      ),
    );
  }

  Widget buildEmailFields() {
    return Column(
      children: [
        TextField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          textCapitalization: TextCapitalization.none,
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [
            LowerCaseTextFormatter(),
          ],
          decoration: fieldDecoration(
            'Email address',
            Icons.email_outlined,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: passwordController,
          obscureText: obscurePassword,
          textDirection: TextDirection.ltr,
          decoration: fieldDecoration(
            'Password',
            Icons.lock_outline,
            suffix: IconButton(
              onPressed: () {
                setState(() => obscurePassword = !obscurePassword);
              },
              icon: Icon(
                obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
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
      ],
    );
  }

  Widget buildPhoneFields() {
    return Column(
      children: [
        TextField(
          controller: phoneController,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          inputFormatters: [
            EnglishDigitsFormatter(),
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
            LengthLimitingTextInputFormatter(16),
          ],
          decoration: fieldDecoration(
            'Phone number (include country code, e.g. +91)',
            Icons.phone_outlined,
          ),
        ),
        if (otpSent) ...[
          const SizedBox(height: 16),
          TextField(
            controller: otpController,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            inputFormatters: [
              EnglishDigitsFormatter(),
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: fieldDecoration(
              'Enter 6-digit OTP',
              Icons.verified_user_outlined,
            ),
          ),
        ],
      ],
    );
  }

  Widget primaryButton(String label, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: clapPurple,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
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
            padding: const EdgeInsets.symmetric(
              horizontal: 26,
              vertical: 30,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 25),
                  const Center(
                    child: Text(
                      'CLAP',
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 5,
                        color: clapPurple,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      isLogin
                          ? 'Welcome back'
                          : 'Create your CLAP account',
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: clapText,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      isLogin
                          ? 'Sign in to connect with the creative industry.'
                          : 'Join a network built for creative professionals.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: clapMuted,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(height: 35),
                  buildEmailFields(),
                  const SizedBox(height: 22),
                  primaryButton(
                    isLogin ? 'Log In' : 'Create Account',
                    authenticateWithEmail,
                  ),
                  const SizedBox(height: 15),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        setState(() {
                          isLogin = !isLogin;
                          otpSent = false;
                        });
                      },
                      child: Text(
                        isLogin
                            ? "Don't have an account? Sign up"
                            : 'Already have an account? Log in',
                        style: const TextStyle(
                          color: clapPurple,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'OR',
                          style: TextStyle(color: clapMuted),
                        ),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 22),
                  buildPhoneFields(),
                  const SizedBox(height: 16),
                  primaryButton(
                    otpSent ? 'Verify OTP' : 'Send OTP',
                    otpSent ? verifyPhoneOTP : sendPhoneOTP,
                  ),
                  const SizedBox(height: 25),
                  const Center(
                    child: Text(
                      'By continuing, you agree to use CLAP responsibly.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: clapMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Main CLAP navigation.
class ClapHomePage extends StatefulWidget {
  const ClapHomePage({super.key});

  @override
  State<ClapHomePage> createState() => _ClapHomePageState();
}

class _ClapHomePageState extends State<ClapHomePage> {
  int selectedIndex = 0;

  final pages = const [
    HomeTab(),
    ExploreTab(),
    PostTab(),
    MessagesTab(),
    ProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: pages[selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        backgroundColor: Colors.white,
        indicatorColor: clapPurple.withValues(alpha: 0.12),
        onDestinationSelected: (index) {
          setState(() => selectedIndex = index);
        },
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
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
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
}

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  static const opportunities = [
    {
      'title': 'Lead Actress Required',
      'project': 'Independent Short Film',
      'location': 'Hyderabad',
      'type': 'Paid',
      'category': 'Casting',
    },
    {
      'title': 'Looking for a Cinematographer',
      'project': 'The Last Frame',
      'location': 'Mumbai',
      'type': 'Negotiable',
      'category': 'Crew',
    },
    {
      'title': 'Independent Documentary Project',
      'project': 'Stories of India',
      'location': 'Remote',
      'type': 'Collaboration',
      'category': 'Projects',
    },
    {
      'title': 'Film Production Intern',
      'project': 'Studio Collective',
      'location': 'Hyderabad',
      'type': 'Internship',
      'category': 'Internships',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              const Text(
                'CLAP',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  color: clapPurple,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.notifications_none),
              ),
            ],
          ),
          const SizedBox(height: 25),
          const Text(
            'Opportunities',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: clapText,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Discover opportunities in the creative industry.',
            style: TextStyle(color: clapMuted),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              'All',
              'Casting',
              'Crew',
              'Projects',
              'Internships',
            ].map((category) {
              return Chip(
                label: Text(category),
                backgroundColor: category == 'All'
                    ? clapPurple.withValues(alpha: 0.12)
                    : Colors.white,
                side: BorderSide(
                  color: category == 'All'
                      ? clapPurple
                      : const Color(0xFFEAE8ED),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 15),
          ...opportunities.map((opportunity) {
            return OpportunityCard(opportunity: opportunity);
          }),
        ],
      ),
    );
  }
}

class OpportunityCard extends StatelessWidget {
  final Map<String, String> opportunity;

  const OpportunityCard({
    super.key,
    required this.opportunity,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: Color(0xFFEAE8ED)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: clapPurple.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    opportunity['category']!,
                    style: const TextStyle(
                      color: clapPurple,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.bookmark_border),
                ),
              ],
            ),
            Text(
              opportunity['title']!,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: clapText,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              opportunity['project']!,
              style: const TextStyle(color: clapMuted),
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 17,
                  color: clapMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  opportunity['location']!,
                  style: const TextStyle(color: clapMuted),
                ),
                const Spacer(),
                Text(
                  opportunity['type']!,
                  style: const TextStyle(
                    color: clapPurple,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Opportunity details coming soon.'),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: clapPurple,
                  side: const BorderSide(color: clapPurple),
                ),
                child: const Text('View details'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExploreTab extends StatelessWidget {
  const ExploreTab({super.key});

  final categories = const [
    'Projects',
    'People',
    'Casting',
    'Crew',
    'Internships',
    'Collaborations',
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Explore',
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.bold,
              color: clapText,
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              hintText: 'Search people, projects and opportunities',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 25),
          const Text(
            'Discover',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: categories.length,
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 13,
              mainAxisSpacing: 13,
              childAspectRatio: 1.65,
            ),
            itemBuilder: (context, index) {
              return Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEAE8ED)),
                ),
                child: Text(
                  categories[index],
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class PostTab extends StatelessWidget {
  const PostTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderPage(
      title: 'Create a post',
      subtitle: 'Share a project or opportunity with the CLAP community.',
      icon: Icons.add_circle_outline,
    );
  }
}

class MessagesTab extends StatelessWidget {
  const MessagesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderPage(
      title: 'Messages',
      subtitle: 'Your conversations will appear here.',
      icon: Icons.chat_bubble_outline,
    );
  }
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Profile',
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.bold,
                color: clapText,
              ),
            ),
            const SizedBox(height: 25),
            const CircleAvatar(
              radius: 36,
              backgroundColor: Color(0xFFEDE5F0),
              child: Icon(
                Icons.person,
                size: 40,
                color: clapPurple,
              ),
            ),
            const SizedBox(height: 17),
            Text(
              user?.displayName ?? 'CLAP Member',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              user?.email ?? user?.phoneNumber ?? 'No contact information',
              style: const TextStyle(color: clapMuted),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                },
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: clapPurple,
                  padding: const EdgeInsets.all(15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                style: const TextStyle(color: clapMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

