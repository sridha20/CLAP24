import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:country_state_city/country_state_city.dart' as csc;
import 'package:url_launcher/url_launcher.dart';

import 'models/project_model.dart';
import 'services/project_service.dart';

import 'screens/post.dart';

import 'firebase_options.dart';
import 'models/user_model.dart';
import 'services/user_service.dart';
import 'pages_explore.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Initialize Google Sign-In exactly once.
  await GoogleSignIn.instance.initialize();

  runApp(const ClapApp());
}
// --------------------------------------------------
// CLAP THEME
// --------------------------------------------------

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
      (match) =>
          String.fromCharCode(match.group(0)!.codeUnitAt(0) - 0x0966 + 0x0030),
    );

    return newValue.copyWith(text: converted, selection: newValue.selection);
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
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: clapPurple)),
          );
        }

        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('Unable to check your login status.')),
          );
        }

        final user = snapshot.data;

        if (user == null) {
          return const AuthPage();
        }

        final isEmailPasswordUser = user.providerData.any(
          (provider) => provider.providerId == 'password',
        );

        if (isEmailPasswordUser && !user.emailVerified) {
          return const EmailVerificationPage();
        }

        return AuthenticatedUserGate(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

// Checks Firestore and creates a profile only when one does not exist.
class AuthenticatedUserGate extends StatefulWidget {
  final User user;

  const AuthenticatedUserGate({super.key, required this.user});

  @override
  State<AuthenticatedUserGate> createState() => _AuthenticatedUserGateState();
}

class _AuthenticatedUserGateState extends State<AuthenticatedUserGate> {
  late Future<UserModel> profileFuture;

  @override
  void initState() {
    super.initState();
    profileFuture = loadOrCreateUserProfile();
  }

  Future<UserModel> loadOrCreateUserProfile() async {
    final userService = UserService();

    var profile = await userService.getUserProfile(widget.user.uid);

    if (profile == null) {
      final user = widget.user;

      final userModel = UserModel(
        uid: user.uid,
        email: user.email ?? '',
        phoneNumber: user.phoneNumber ?? '',
        createdAt: DateTime.now(),
        fullName:
            user.displayName ??
            (user.email != null ? user.email!.split('@').first : 'CLAP Member'),
      );

      await userService.createUserProfile(userModel);

      profile = await userService.getUserProfile(widget.user.uid);
    }

    if (profile == null) {
      throw Exception('Unable to load user profile.');
    }

    return profile;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserModel>(
      future: profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: clapPurple)),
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
                          profileFuture = loadOrCreateUserProfile();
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

        final profile = snapshot.data!;

        if (!profile.profileCompleted) {
          return ProfileSetupPage(
            profile: profile,
            onCompleted: () {
              setState(() {
                profileFuture = loadOrCreateUserProfile();
              });
            },
          );
        }

        return ClapHomePage(profile: profile);
      },
    );
  }
}

// EMAIL VERIFICATION PAGE
// --------------------------------------------------

class EmailVerificationPage extends StatefulWidget {
  const EmailVerificationPage({super.key});

  @override
  State<EmailVerificationPage> createState() => _EmailVerificationPageState();
}

class _EmailVerificationPageState extends State<EmailVerificationPage> {
  bool loading = false;

  Future<void> resendVerification() async {
    setState(() => loading = true);

    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Verification email sent. Check your inbox.'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Could not send verification email.'),
        ),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> checkVerification() async {
    setState(() => loading = true);

    try {
      await FirebaseAuth.instance.currentUser?.reload();

      final user = FirebaseAuth.instance.currentUser;

      if (!mounted) return;

      if (user != null && user.emailVerified) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Email verified successfully!')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Your email is not verified yet. Please check your inbox.',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not check verification. Try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final email =
        FirebaseAuth.instance.currentUser?.email ?? 'your email address';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.mark_email_unread_outlined,
                  size: 75,
                  color: clapPurple,
                ),
                const SizedBox(height: 25),
                const Text(
                  'Verify your email',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: clapText,
                  ),
                ),
                const SizedBox(height: 15),
                const Text(
                  'We sent a verification link to:',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: clapMuted),
                ),
                const SizedBox(height: 8),
                Text(
                  email,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: clapPurple,
                  ),
                ),
                const SizedBox(height: 15),
                const Text(
                  'Open the email and click the verification link. '
                  'After verifying, return here and tap the button below.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: clapMuted, height: 1.5),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 53,
                  child: FilledButton(
                    onPressed: loading ? null : checkVerification,
                    style: FilledButton.styleFrom(
                      backgroundColor: clapPurple,
                      foregroundColor: Colors.white,
                    ),
                    child: loading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('I have verified my email'),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: loading ? null : resendVerification,
                  child: const Text(
                    'Resend verification email',
                    style: TextStyle(color: clapPurple),
                  ),
                ),
                TextButton(
                  onPressed: signOut,
                  child: const Text(
                    'Sign out',
                    style: TextStyle(color: clapMuted),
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
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using another sign-in method.';
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }

  // ------------------------------------------------
  // EMAIL SIGNUP AND LOGIN
  // ------------------------------------------------

  Future<void> emailAuthentication() async {
    FocusScope.of(context).unfocus();

    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      showError('Please enter your email and password.');
      return;
    }

    if (!email.contains('@')) {
      showError('Please enter a valid email address.');
      return;
    }

    if (!isLogin && password.length < 6) {
      showError('Password must contain at least 6 characters.');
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
        final credential = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        // Send verification email after creating the account.
        await credential.user?.sendEmailVerification();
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

  // ------------------------------------------------
  // GOOGLE SIGN-IN
  // ------------------------------------------------

  Future<void> signInWithGoogle() async {
    FocusScope.of(context).unfocus();

    setState(() {
      loading = true;
      errorMessage = '';
    });

    try {
      final GoogleSignInAccount googleUser = await GoogleSignIn.instance
          .authenticate();

      final googleAuth = googleUser.authentication;

      final idToken = googleAuth.idToken;

      if (idToken == null) {
        throw Exception('Google did not return an ID token.');
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);

      await _auth.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      showError(readableError(e));
    } catch (e) {
      showError('Google sign-in was cancelled or failed. Please try again.');
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // ------------------------------------------------
  // PASSWORD RESET
  // ------------------------------------------------

  Future<void> resetPassword() async {
    final email = emailController.text.trim().toLowerCase();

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

  // ------------------------------------------------
  // PHONE OTP
  // ------------------------------------------------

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

          if (mounted) {
            setState(() => loading = false);
          }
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

      if (mounted) {
        setState(() => loading = false);
      }
    } catch (_) {
      showError('Unable to send OTP. Please try again.');

      if (mounted) {
        setState(() => loading = false);
      }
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
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // ------------------------------------------------
  // INPUT FIELD
  // ------------------------------------------------

  // ------------------------------------------------
  // REFERENCE-MATCH INPUT FIELD
  // ------------------------------------------------

  Widget inputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool password = false,
    TextInputType keyboard = TextInputType.text,
  }) {
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        obscureText: password && obscurePassword,
        keyboardType: keyboard,
        style: const TextStyle(color: Color(0xFF34243B), fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFF82758A), fontSize: 12),
          prefixIcon: Icon(icon, color: const Color(0xFF382344), size: 17),
          suffixIcon: password
              ? IconButton(
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    setState(() => obscurePassword = !obscurePassword);
                  },
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: const Color(0xFF382344),
                    size: 17,
                  ),
                )
              : null,
          filled: true,
          fillColor: const Color(0x42FFFFFF),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: Color(0xBFFFFFFF), width: 1),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: Color(0xBFFFFFFF), width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: Color(0xFF7C2687), width: 1.3),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------
  // REFERENCE-MATCH BUTTONS
  // ------------------------------------------------

  Widget primaryButton(String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 43,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF762080), Color(0xFF4E155F)],
          ),
          borderRadius: BorderRadius.circular(25),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26701A7A),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: FilledButton(
          onPressed: loading ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(25),
            ),
          ),
          child: loading
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : Text(
                  text,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
        ),
      ),
    );
  }

  Widget googleButton() {
    return SizedBox(
      width: double.infinity,
      height: 42,
      child: OutlinedButton(
        onPressed: loading ? null : signInWithGoogle,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF24182C),
          backgroundColor: Colors.white.withValues(alpha: 0.96),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) => const LinearGradient(
                colors: [
                  Color(0xFF4285F4),
                  Color(0xFF34A853),
                  Color(0xFFFBBC05),
                  Color(0xFFEA4335),
                  Color(0xFF4285F4),
                ],
                stops: [0, 0.25, 0.5, 0.75, 1],
              ).createShader(bounds),
              child: const Text(
                'G',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'Arial',
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Continue with Google',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 11,
                color: Color(0xFF24182C),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget phoneButton() {
    return SizedBox(
      width: double.infinity,
      height: 42,
      child: OutlinedButton(
        onPressed: loading
            ? null
            : () {
                setState(() {
                  usePhone = true;
                  otpSent = false;
                  errorMessage = '';
                });
              },
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF4E155F),
          backgroundColor: Colors.white.withValues(alpha: 0.96),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.phone_rounded, color: Color(0xFF4E155F), size: 17),
            SizedBox(width: 12),
            Text(
              'Continue with Phone',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 11,
                color: Color(0xFF24182C),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------
  // CINEMATIC AUTH SCREEN — MATCHING USER REFERENCE
  // ------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/clap_cinematic_bg.png',
            fit: BoxFit.fitWidth,
            alignment: Alignment.topCenter,
            errorBuilder: (context, error, stackTrace) {
              return const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFB66BC2),
                      Color(0xFF704477),
                      Color(0xFF24132E),
                    ],
                  ),
                ),
              );
            },
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.38, 0.72, 1.0],
                colors: [
                  Color(0x1A5A1A70),
                  Color(0x385B246E),
                  Color(0x66451A57),
                  Color(0xB51E102B),
                ],
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: screenHeight < 700 ? 90 : 100),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 13),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CLAP',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 50,
                                  height: 1.0,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.2,
                                  shadows: [
                                    Shadow(
                                      color: Color(0x55310E40),
                                      blurRadius: 12,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Create. Collaborate. Grow.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 0.1,
                                  shadows: [
                                    Shadow(
                                      color: Color(0x66310E40),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: screenHeight < 700 ? 78 : 99),
                        const Padding(
                          padding: EdgeInsets.fromLTRB(13, 0, 13, 46),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Welcome back!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  height: 1.15,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  shadows: [
                                    Shadow(
                                      color: Color(0x55310E40),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: 5),
                              Text(
                                'Sign in to continue your creative world',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  shadows: [
                                    Shadow(
                                      color: Color(0x66310E40),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          constraints: BoxConstraints(
                            minHeight: screenHeight * 0.62,
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 13),
                          decoration: BoxDecoration(
                            color: const Color(0xE8F5EDF8),
                            borderRadius: BorderRadius.circular(27),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.62),
                              width: 1,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33230D31),
                                blurRadius: 20,
                                offset: Offset(0, -5),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (usePhone) ...[
                                const Text(
                                  'Continue with phone',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFF34243B),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 15),
                                inputField(
                                  controller: phoneController,
                                  hint: 'Phone number (e.g. +919876543210)',
                                  icon: Icons.phone_iphone_rounded,
                                  keyboard: TextInputType.phone,
                                ),
                                if (otpSent) ...[
                                  const SizedBox(height: 9),
                                  inputField(
                                    controller: otpController,
                                    hint: 'Enter 6-digit OTP',
                                    icon: Icons.lock_outline_rounded,
                                    keyboard: TextInputType.number,
                                  ),
                                ],
                                const SizedBox(height: 13),
                                primaryButton(
                                  otpSent ? 'Verify OTP' : 'Continue',
                                  otpSent ? verifyPhoneOtp : sendPhoneOtp,
                                ),
                                if (otpSent)
                                  Center(
                                    child: TextButton(
                                      onPressed: loading
                                          ? null
                                          : () {
                                              setState(() {
                                                otpSent = false;
                                                verificationId = null;
                                                otpController.clear();
                                              });
                                            },
                                      child: const Text(
                                        'Change phone number',
                                        style: TextStyle(
                                          color: Color(0xFF6D237A),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ),
                                TextButton(
                                  onPressed: loading
                                      ? null
                                      : () {
                                          setState(() {
                                            usePhone = false;
                                            otpSent = false;
                                            verificationId = null;
                                            errorMessage = '';
                                          });
                                        },
                                  child: const Text(
                                    'Back to email login',
                                    style: TextStyle(
                                      color: Color(0xFF6D237A),
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ] else ...[
                                inputField(
                                  controller: emailController,
                                  hint: 'Email address',
                                  icon: Icons.mail_outline_rounded,
                                  keyboard: TextInputType.emailAddress,
                                ),
                                const SizedBox(height: 8),
                                inputField(
                                  controller: passwordController,
                                  hint: 'Password',
                                  icon: Icons.lock_outline_rounded,
                                  password: true,
                                ),
                                if (isLogin)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: SizedBox(
                                      height: 30,
                                      child: TextButton(
                                        onPressed: loading
                                            ? null
                                            : resetPassword,
                                        style: TextButton.styleFrom(
                                          foregroundColor: const Color(
                                            0xFF762080,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 3,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text(
                                          'Forgot password?',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  const SizedBox(height: 8),
                                const SizedBox(height: 3),
                                primaryButton(
                                  isLogin ? 'Log In' : 'Create account',
                                  emailAuthentication,
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: const [
                                    Expanded(
                                      child: Divider(
                                        color: Color(0xA99E8FA5),
                                        thickness: 0.8,
                                      ),
                                    ),
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 9,
                                      ),
                                      child: Text(
                                        'OR',
                                        style: TextStyle(
                                          color: Color(0xFF59445F),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Divider(
                                        color: Color(0xA99E8FA5),
                                        thickness: 0.8,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 9),
                                googleButton(),
                                const SizedBox(height: 6),
                                phoneButton(),
                                const SizedBox(height: 5),
                                Center(
                                  child: TextButton(
                                    onPressed: loading
                                        ? null
                                        : () {
                                            setState(() {
                                              isLogin = !isLogin;
                                              errorMessage = '';
                                            });
                                          },
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFF59445F),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 3,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text: isLogin
                                                ? "Don't have an account? "
                                                : 'Already have an account? ',
                                          ),
                                          TextSpan(
                                            text: isLogin
                                                ? 'Sign up'
                                                : 'Log in',
                                            style: const TextStyle(
                                              color: Color(0xFF762080),
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ),
                                ),
                              ],
                              if (errorMessage.isNotEmpty) ...[
                                const SizedBox(height: 7),
                                Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFEEEE),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    errorMessage,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFFB3261E),
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// HOME PAGE AND NAVIGATION
// --------------------------------------------------

class ClapHomePage extends StatefulWidget {
  final UserModel profile;

  const ClapHomePage({super.key, required this.profile});

  @override
  State<ClapHomePage> createState() => _ClapHomePageState();
}

class _ClapHomePageState extends State<ClapHomePage> {
  late UserModel _profile;

  int selectedTab = 0;
  String selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
  }

  Future<void> _refreshProfile() async {
    final updatedProfile = await UserService().getUserProfile(_profile.uid);

    if (!mounted || updatedProfile == null) return;

    setState(() {
      _profile = updatedProfile;
    });
  }

  Future<void> _editProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileSetupPage(
          profile: _profile,
          isEditing: true,
          onCompleted: () {
            Navigator.of(context).pop();
          },
        ),
      ),
    );

    await _refreshProfile();
  }

  final List<String> categories = [
    'All',
    'Casting',
    'Crew',
    'Projects',
    'Internships',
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
        return ExplorePage(currentUser: _profile);
      case 2:
        return PostLandingPage(profile: _profile);
      case 3:
        return const PlaceholderPage(
          title: 'Messages',
          subtitle: 'Your conversations will appear here.',
          icon: Icons.chat_bubble_outline,
        );
      case 4:
        return ProfilePage(
          profile: _profile,
          onEdit: _editProfile,
          onProfileChanged: _refreshProfile,
        );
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
              separatorBuilder: (_, _) => const SizedBox(width: 9),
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
                    color: isSelected ? clapPurple : const Color(0xFFEAEAEA),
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
              (context, index) =>
                  OpportunityCard(opportunity: filteredOpportunities[index]),
              childCount: filteredOpportunities.length,
            ),
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------
// OPPORTUNITY CARD
// --------------------------------------------------

class OpportunityCard extends StatelessWidget {
  final Map<String, String> opportunity;

  const OpportunityCard({super.key, required this.opportunity});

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
                      content: Text('Opportunity details will be added next.'),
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
  final UserModel profile;
  final VoidCallback onEdit;
  final Future<void> Function() onProfileChanged;

  const ProfilePage({
    super.key,
    required this.profile,
    required this.onEdit,
    required this.onProfileChanged,
  });

  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Continue with Firebase sign-out.
    }

    await FirebaseAuth.instance.signOut();
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: clapText,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: clapMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFECE8EE)),
      ),
      child: child,
    );
  }

  Widget _chips(List<String> values) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values.map((value) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF3EDF5),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            value,
            style: const TextStyle(
              color: clapPurple,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _detailRow(String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: clapMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: clapText,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(String title, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFECE8EE)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: clapPurple, size: 21),
            const SizedBox(height: 11),
            Text(
              value.isEmpty ? 'Not added' : value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: clapText,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(title, style: const TextStyle(color: clapMuted, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _portfolioLinks() {
    final links = <Map<String, dynamic>>[
      if (profile.portfolioUrl.isNotEmpty)
        {'platform': 'Portfolio website', 'url': profile.portfolioUrl},
      ...profile.portfolioLinks,
    ];

    if (links.isEmpty) return const SizedBox.shrink();

    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Portfolio & Links'),
          ...links.map((link) {
            final platform = (link['platform'] ?? 'Portfolio').toString();
            final url = (link['url'] ?? '').toString();

            if (url.isEmpty) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.link, color: clapPurple, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          platform.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: clapText,
                          ),
                        ),
                        const SizedBox(height: 3),
                        InkWell(
                          onTap: () async {
                            final normalizedUrl =
                                url.startsWith('http://') ||
                                    url.startsWith('https://')
                                ? url
                                : 'https://$url';

                            final uri = Uri.tryParse(normalizedUrl);

                            if (uri != null &&
                                (uri.scheme == 'https' ||
                                    uri.scheme == 'http') &&
                                uri.host.isNotEmpty) {
                              try {
                                final launched = await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );

                                if (!launched) {
                                  debugPrint('Unable to open link: $url');
                                }
                              } catch (e) {
                                debugPrint('Link opening failed: $e');
                              }
                            }
                          },
                          child: Text(
                            url,
                            style: const TextStyle(
                              fontSize: 12,
                              color: clapPurple,
                              decoration: TextDecoration.underline,
                              decorationColor: clapPurple,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _featuredProjects() {
    if (profile.featuredProjects.isEmpty) {
      return const SizedBox.shrink();
    }

    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Featured Projects',
            subtitle: 'Selected work and creative contributions',
          ),
          ...profile.featuredProjects.map((project) {
            final title = (project['title'] ?? 'Untitled project').toString();
            final category = (project['category'] ?? '').toString();
            final role = (project['role'] ?? '').toString();
            final description = (project['description'] ?? '').toString();

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF8FB),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: clapText,
                    ),
                  ),
                  if (category.isNotEmpty || role.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      [
                        category,
                        role,
                      ].where((item) => item.isNotEmpty).join(' • '),
                      style: const TextStyle(
                        color: clapPurple,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      description,
                      style: const TextStyle(
                        color: clapMuted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteProject(
    BuildContext context,
    ProjectModel project,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete project?'),
        content: Text(
          'Are you sure you want to delete "${project.title}"? '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ProjectService().deleteProject(project.id);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Project deleted successfully.')),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to delete project.')),
      );

      debugPrint('Delete project error: $e');
    }
  }

  Widget _myProjects() {
    return StreamBuilder<List<ProjectModel>>(
      stream: ProjectService().watchProjectsByCreator(profile.uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _sectionCard(
            child: const Center(
              child: CircularProgressIndicator(color: clapPurple),
            ),
          );
        }

        if (snapshot.hasError) {
          return _sectionCard(
            child: const Text(
              'Unable to load your projects. Please try again.',
              style: TextStyle(color: clapMuted),
            ),
          );
        }

        final projects = snapshot.data ?? [];

        return _sectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(
                'My Projects',
                subtitle: '${projects.length} projects created',
              ),

              if (projects.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.movie_creation_outlined,
                          size: 38,
                          color: clapMuted,
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Your creative journey starts here.',
                          style: TextStyle(
                            color: clapText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Projects you create will appear here.',
                          style: TextStyle(color: clapMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...projects.map((project) {
                  final hasImage = project.mediaUrls.isNotEmpty;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF8FB),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: hasImage
                              ? Image.network(
                                  project.mediaUrls.first,
                                  width: 85,
                                  height: 85,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    width: 85,
                                    height: 85,
                                    color: const Color(0xFFF0EAF2),
                                    child: const Icon(
                                      Icons.image_outlined,
                                      color: clapPurple,
                                    ),
                                  ),
                                )
                              : Container(
                                  width: 85,
                                  height: 85,
                                  color: const Color(0xFFF0EAF2),
                                  child: const Icon(
                                    Icons.movie_creation_outlined,
                                    color: clapPurple,
                                    size: 30,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                project.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: clapText,
                                ),
                              ),

                              const SizedBox(height: 5),
                              Text(
                                project.category,
                                style: const TextStyle(
                                  color: clapPurple,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                project.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: clapMuted,
                                  fontSize: 11,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete project',
                          onPressed: () =>
                              _confirmDeleteProject(context, project),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.redAccent,
                            size: 21,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final location = [
      profile.city,
      profile.region,
      profile.country,
    ].where((item) => item.trim().isNotEmpty).join(', ');

    final roles = {
      if (profile.primaryRole.isNotEmpty) profile.primaryRole,
      ...profile.creativeRoles,
    }.toList();

    return Scaffold(
      backgroundColor: clapBackground,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'My Profile',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: clapText,
                        ),
                      ),
                      IconButton(
                        onPressed: signOut,
                        tooltip: 'Log out',
                        icon: const Icon(Icons.logout, color: clapMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  _sectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 39,
                              backgroundColor: const Color(0xFFF0EAF2),
                              backgroundImage:
                                  profile.profileImageUrl.isNotEmpty
                                  ? NetworkImage(profile.profileImageUrl)
                                  : null,
                              child: profile.profileImageUrl.isEmpty
                                  ? const Icon(
                                      Icons.person,
                                      size: 39,
                                      color: clapPurple,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 15),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile.fullName,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: clapText,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    profile.primaryRole,
                                    style: const TextStyle(
                                      color: clapPurple,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (location.isNotEmpty) ...[
                                    const SizedBox(height: 5),
                                    Text(
                                      location,
                                      style: const TextStyle(
                                        color: clapMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 47,
                          child: FilledButton.icon(
                            onPressed: onEdit,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Edit Profile'),
                            style: FilledButton.styleFrom(
                              backgroundColor: clapPurple,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (profile.bio.isNotEmpty)
                    _sectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionTitle('About Me'),
                          Text(
                            profile.bio,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.6,
                              color: clapText,
                            ),
                          ),
                        ],
                      ),
                    ),

                  Row(
                    children: [
                      _summaryCard(
                        'Experience',
                        profile.experienceLevel,
                        Icons.workspace_premium_outlined,
                      ),
                      const SizedBox(width: 9),
                      _summaryCard(
                        'Skills',
                        '${profile.skills.length} skills',
                        Icons.auto_awesome_outlined,
                      ),
                      const SizedBox(width: 9),
                      _summaryCard(
                        'Availability',
                        profile.availability,
                        Icons.calendar_month_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  if (roles.isNotEmpty)
                    _sectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionTitle('Professional Roles'),
                          _chips(roles),
                        ],
                      ),
                    ),

                  if (profile.skills.isNotEmpty)
                    _sectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionTitle('Skills'),
                          _chips(profile.skills),
                        ],
                      ),
                    ),

                  if (profile.lookingFor.isNotEmpty ||
                      profile.preferredProjectTypes.isNotEmpty ||
                      profile.workArrangement.isNotEmpty)
                    _sectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionTitle('Professional Details'),
                          _detailRow(
                            'LOOKING FOR',
                            profile.lookingFor.join(', '),
                          ),
                          _detailRow(
                            'PREFERRED PROJECT TYPES',
                            profile.preferredProjectTypes.join(', '),
                          ),
                          _detailRow(
                            'WORK ARRANGEMENT',
                            profile.workArrangement.join(', '),
                          ),
                        ],
                      ),
                    ),

                  _portfolioLinks(),
                  _featuredProjects(),
                  _myProjects(),

                  ProfileVisibilityCard(
                    profile: profile,
                    onChanged: onProfileChanged,
                  ),
                  Center(
                    child: TextButton.icon(
                      onPressed: signOut,
                      icon: const Icon(Icons.logout, size: 17),
                      label: const Text('Log out of CLAP24'),
                      style: TextButton.styleFrom(foregroundColor: clapMuted),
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

class ProfileSetupPage extends StatefulWidget {
  final UserModel profile;
  final VoidCallback onCompleted;
  final bool isEditing;

  const ProfileSetupPage({
    super.key,
    required this.profile,
    required this.onCompleted,
    this.isEditing = false,
  });

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _formKey = GlobalKey<FormState>();
  int currentStep = 0;
  bool loading = false;
  bool _bioExpanded = false;

  late final TextEditingController fullNameController;
  late final TextEditingController bioController;
  late final TextEditingController ageController;
  late final TextEditingController countryController;
  late final TextEditingController regionController;
  late final TextEditingController cityController;
  late final TextEditingController primaryRoleController;
  late final TextEditingController primaryRoleCustomController;
  late final TextEditingController experienceController;
  late final TextEditingController lookingForController;
  late final TextEditingController availabilityController;
  late final TextEditingController projectTypesController;
  late final TextEditingController workArrangementController;
  late final TextEditingController portfolioController;
  late final TextEditingController showreelController;
  late final TextEditingController instagramController;
  late final TextEditingController youtubeController;
  late final TextEditingController linkedinController;
  late final TextEditingController behanceController;
  late final TextEditingController vimeoController;
  final ImagePicker _imagePicker = ImagePicker();
  String _profileImageUrl = '';
  bool _uploadingPhoto = false;
  final List<Map<String, String>> _featuredProjects = [];
  final Set<String> selectedLookingFor = {};
  final Set<String> selectedProjectTypes = {};
  final Set<String> selectedWorkArrangement = {};

  final Set<String> selectedAdditionalRoles = {};
  final Set<String> selectedSkills = {};

  List<csc.State> _states = [];
  List<csc.City> _cities = [];
  csc.Country? _selectedCountry;
  csc.State? _selectedRegion;

  static const List<String> _roles = [
    'Actor',
    'Director',
    'Cinematographer',
    'Film Editor',
    'Screenwriter',
    'Producer',
    'Photographer',
    'Musician',
    'Singer',
    'Composer',
    'VFX Artist',
    'Animator',
    'Production Designer',
    'Art Director',
    'Sound Designer',
    'Dancer',
    'Choreographer',
    'Model',
    'Makeup Artist',
    'Stylist',
    'Content Creator',
    'Creative Director',
    'Writer',
    'Other',
  ];

  static const List<String> _opportunityOptions = [
    'Film projects',
    'Collaborations',
    'Paid opportunities',
    'Internships',
    'Networking',
    'Team members',
    'Casting opportunities',
    'Freelance work',
  ];
  static const List<String> _availabilityOptions = [
    'Available now',
    'Available soon',
    'Currently working',
    'Open to opportunities',
  ];
  static const List<String> _projectTypeOptions = [
    'Short films',
    'Feature films',
    'Web series',
    'Documentaries',
    'Advertisements',
    'Music videos',
    'Photography projects',
    'Theatre',
    'Digital content',
  ];
  static const List<String> _workArrangementOptions = [
    'On-site',
    'Remote',
    'Hybrid',
    'Flexible',
  ];

  static const List<String> _experienceLevels = [
    'Student',
    'Beginner',
    'Intermediate',
    'Experienced',
    'Professional',
    'Expert',
  ];

  static const List<String> _skillOptions = [
    'Video editing',
    'Camera operation',
    'Color grading',
    'Scriptwriting',
    'Storyboarding',
    'Photography',
    'Lighting',
    'Sound mixing',
    '3D modelling',
    'Animation',
    'Motion graphics',
    'Visual effects',
    'Direction',
    'Acting',
    'Cinematography',
    'Production management',
    'Set design',
    'Makeup',
    'Costume design',
    'Music composition',
    'Choreography',
    'Content creation',
    'Graphic design',
    'Copywriting',
  ];

  Widget _buildEditProfileScreen() {
    final sections = [
      {
        'title': 'Personal Information',
        'subtitle': 'Your name, photo, bio and location',
        'icon': Icons.person_outline,
      },
      {
        'title': 'Creative Identity',
        'subtitle': 'Your roles, skills and experience',
        'icon': Icons.movie_creation_outlined,
      },
      {
        'title': 'Work Preferences',
        'subtitle': 'Opportunities and availability',
        'icon': Icons.work_outline,
      },
      {
        'title': 'Portfolio & Projects',
        'subtitle': 'Your work, links and featured projects',
        'icon': Icons.collections_bookmark_outlined,
      },
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F7F9),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: clapText),
          onPressed: loading ? null : () => Navigator.pop(context),
        ),
        title: const Text(
          'Edit Profile',
          style: TextStyle(
            color: clapText,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFEAE5ED)),
              ),
              child: Row(
                children: [
                  _profilePhotoPicker(),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your professional identity',
                          style: TextStyle(
                            color: clapText,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          fullNameController.text,
                          style: const TextStyle(
                            color: clapMuted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Keep your profile up to date.',
                          style: TextStyle(color: clapMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            ...List.generate(sections.length, (index) {
              final section = sections[index];

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEAE5ED)),
                ),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      initiallyExpanded: index == 0,
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 7,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                      leading: Icon(
                        section['icon'] as IconData,
                        color: clapPurple,
                        size: 23,
                      ),
                      title: Text(
                        section['title'] as String,
                        style: const TextStyle(
                          color: clapText,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        section['subtitle'] as String,
                        style: const TextStyle(color: clapMuted, fontSize: 11),
                      ),
                      children: [
                        _stepContent(step: index, editingLayout: true),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),

      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: loading ? null : () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: clapPurple,
                  minimumSize: const Size.fromHeight(50),
                  side: const BorderSide(color: clapPurple),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: loading ? null : _saveProfile,
                style: FilledButton.styleFrom(
                  backgroundColor: clapPurple,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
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
                    : const Text(
                        'Save Changes',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    fullNameController = TextEditingController(text: widget.profile.fullName);
    bioController = TextEditingController(text: widget.profile.bio);
    ageController = TextEditingController(
      text: widget.profile.age?.toString() ?? '',
    );
    countryController = TextEditingController(text: widget.profile.country);
    regionController = TextEditingController(text: widget.profile.region);
    cityController = TextEditingController(text: widget.profile.city);
    primaryRoleController = TextEditingController(
      text: widget.profile.primaryRole == 'Other'
          ? 'Other'
          : widget.profile.primaryRole,
    );
    primaryRoleCustomController = TextEditingController();
    experienceController = TextEditingController(
      text: widget.profile.experienceLevel,
    );
    lookingForController = TextEditingController(
      text: widget.profile.lookingFor.join(', '),
    );
    availabilityController = TextEditingController(
      text: widget.profile.availability,
    );
    projectTypesController = TextEditingController(
      text: widget.profile.preferredProjectTypes.join(', '),
    );
    workArrangementController = TextEditingController(
      text: widget.profile.workArrangement.join(', '),
    );
    portfolioController = TextEditingController(
      text: widget.profile.portfolioUrl,
    );
    showreelController = TextEditingController();
    instagramController = TextEditingController();
    youtubeController = TextEditingController();
    linkedinController = TextEditingController();
    behanceController = TextEditingController();
    vimeoController = TextEditingController();
    _profileImageUrl = widget.profile.profileImageUrl;
    selectedLookingFor.addAll(widget.profile.lookingFor);
    selectedProjectTypes.addAll(widget.profile.preferredProjectTypes);
    selectedWorkArrangement.addAll(widget.profile.workArrangement);
    _featuredProjects.addAll(
      widget.profile.featuredProjects.map(
        (project) =>
            project.map((key, value) => MapEntry(key, value.toString())),
      ),
    );
    for (final link in widget.profile.portfolioLinks) {
      final platform = (link['platform'] ?? '').toString().toLowerCase();
      final url = (link['url'] ?? '').toString();
      switch (platform) {
        case 'instagram':
          instagramController.text = url;
          break;
        case 'youtube':
          youtubeController.text = url;
          break;
        case 'linkedin':
          linkedinController.text = url;
          break;
        case 'showreel':
          showreelController.text = url;
          break;
      }
    }
    selectedAdditionalRoles.addAll(widget.profile.creativeRoles);
    selectedSkills.addAll(widget.profile.skills);
    _loadLocationData();
  }

  Future<void> _loadLocationData() async {
    try {
      final countries = await csc.getAllCountries();
      if (!mounted) return;

      final indiaMatches = countries.where(
        (country) => country.isoCode == 'IN',
      );

      if (indiaMatches.isEmpty) {
        throw Exception('India not found in location dataset');
      }

      final india = indiaMatches.first;
      final states = await csc.getStatesOfCountry('IN');

      if (!mounted) return;

      final savedStateName = regionController.text.trim();
      final savedCityName = cityController.text.trim();

      final savedStates = states.where(
        (state) => state.name.toLowerCase() == savedStateName.toLowerCase(),
      );

      setState(() {
        _selectedCountry = india;
        countryController.text = 'India';
        _states = states;
        _cities = [];
        _selectedRegion = null;
      });

      if (savedStates.isNotEmpty) {
        final selectedState = savedStates.first;
        final cities = await csc.getStateCities('IN', selectedState.isoCode);

        if (!mounted) return;

        final validCity = cities.any(
          (city) => city.name.toLowerCase() == savedCityName.toLowerCase(),
        );

        setState(() {
          _selectedRegion = selectedState;
          _cities = cities;

          if (!validCity) {
            cityController.clear();
          }
        });
      } else {
        regionController.clear();
        cityController.clear();
      }
    } catch (e) {
      debugPrint('Location loading failed: $e');
    }
  }

  Future<void> _selectCountry() async {
    // Country is fixed to India.dart format lib/main.dart
    countryController.text = 'India';
  }

  Future<void> _selectRegion() async {
    if (countryController.text.trim().isEmpty) {
      _showMessage('Select a country first.');
      return;
    }
    await _showLocationSelect(
      title: 'Select state / region',
      options: _states.map((item) => item.name).toList(),
      selected: regionController.text,
      onSelected: (value) async {
        final matches = _states.where(
          (item) => item.name.toLowerCase() == value.toLowerCase(),
        );
        setState(() {
          regionController.text = value;
          _selectedRegion = matches.isEmpty ? null : matches.first;
          cityController.clear();
          _cities = [];
        });
        if (_selectedCountry != null && _selectedRegion != null) {
          try {
            final cities = await csc.getStateCities(
              _selectedCountry!.isoCode,
              _selectedRegion!.isoCode,
            );
            if (!mounted) return;
            setState(() => _cities = cities);
          } catch (_) {
            // User can enter a city manually from the picker.
          }
        }
      },
    );
  }

  Future<void> _selectCity() async {
    if (countryController.text.trim().isEmpty) {
      _showMessage('Select a country first.');
      return;
    }
    if (regionController.text.trim().isEmpty) {
      _showMessage('Select a state or region first.');
      return;
    }
    if (_cities.isEmpty && _selectedCountry != null) {
      try {
        final cities = _selectedRegion != null
            ? await csc.getStateCities(
                _selectedCountry!.isoCode,
                _selectedRegion!.isoCode,
              )
            : await csc.getCountryCities(_selectedCountry!.isoCode);
        if (!mounted) return;
        setState(() => _cities = cities);
      } catch (_) {
        // Manual entry remains available.
      }
    }
    await _showLocationSelect(
      title: 'Select city',
      options: _cities.map((item) => item.name).toList(),
      selected: cityController.text,
      onSelected: (value) => setState(() => cityController.text = value),
    );
  }

  Future<void> _showLocationSelect({
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) async {
    String customValue = '';
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        String query = '';
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final filtered = options
                .where(
                  (item) => item.toLowerCase().contains(query.toLowerCase()),
                )
                .toList();
            return SafeArea(
              child: Container(
                height: MediaQuery.of(context).size.height * 0.78,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'Search $title',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onChanged: (value) => setSheetState(() => query = value),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text(
                                'No matches. Enter your location below.',
                              ),
                            )
                          : ListView.builder(
                              itemCount: filtered.length,
                              itemBuilder: (_, index) {
                                final option = filtered[index];
                                return Material(
                                  color: Colors.transparent,
                                  child: ListTile(
                                    dense: true,
                                    title: Text(option),
                                    trailing: option == selected
                                        ? const Icon(
                                            Icons.check_circle,
                                            color: clapPurple,
                                          )
                                        : null,
                                    onTap: () =>
                                        Navigator.pop(sheetContext, option),
                                  ),
                                );
                              },
                            ),
                    ),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Can’t find it? Enter manually',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText: 'Enter location',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (value) => customValue = value,
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            final value = customValue.trim();
                            if (value.isNotEmpty) {
                              Navigator.pop(sheetContext, value);
                            }
                          },
                          icon: const Icon(
                            Icons.check_circle,
                            color: clapPurple,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (mounted && result != null && result.trim().isNotEmpty) {
      onSelected(result.trim());
    }
  }

  @override
  void dispose() {
    fullNameController.dispose();
    bioController.dispose();
    ageController.dispose();
    countryController.dispose();
    regionController.dispose();
    cityController.dispose();
    primaryRoleController.dispose();
    primaryRoleCustomController.dispose();
    experienceController.dispose();
    lookingForController.dispose();
    availabilityController.dispose();
    projectTypesController.dispose();
    workArrangementController.dispose();
    portfolioController.dispose();
    showreelController.dispose();
    instagramController.dispose();
    youtubeController.dispose();
    linkedinController.dispose();
    behanceController.dispose();
    vimeoController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _nextStep() {
    if (currentStep == 0) {
      if (fullNameController.text.trim().isEmpty) {
        _showMessage('Please enter your full professional name.');
        return;
      }

      if (countryController.text.trim().isEmpty) {
        _showMessage('Please select your country.');
        return;
      }

      if (regionController.text.trim().isEmpty) {
        _showMessage('Please select your state or region.');
        return;
      }

      if (cityController.text.trim().isEmpty) {
        _showMessage('Please select your city.');
        return;
      }

      if (bioController.text.trim().isEmpty) {
        _showMessage('Please enter a short bio.');
        return;
      }
    } else if (currentStep == 1) {
      if (primaryRoleController.text.trim().isEmpty ||
          (primaryRoleController.text == 'Other' &&
              primaryRoleCustomController.text.trim().isEmpty)) {
        _showMessage('Please choose your primary creative role.');
        return;
      }

      if (experienceController.text.trim().isEmpty) {
        _showMessage('Please select your experience level.');
        return;
      }
    } else if (currentStep == 2) {
      if (selectedLookingFor.isEmpty) {
        _showMessage('Select at least one thing you are looking for.');
        return;
      }

      if (availabilityController.text.trim().isEmpty) {
        _showMessage('Please select your availability.');
        return;
      }

      if (selectedProjectTypes.isEmpty) {
        _showMessage('Please select at least one preferred project type.');
        return;
      }

      if (selectedWorkArrangement.isEmpty) {
        _showMessage('Please select at least one work arrangement.');
        return;
      }
    }

    setState(() {
      if (currentStep < 3) currentStep++;
    });
  }

  List<Map<String, dynamic>> _buildPortfolioLinks() {
    final links = <Map<String, dynamic>>[];
    void add(String platform, TextEditingController controller) {
      final url = controller.text.trim();
      if (url.isNotEmpty) links.add({'platform': platform, 'url': url});
    }

    add('showreel', showreelController);
    add('instagram', instagramController);
    add('youtube', youtubeController);
    add('linkedin', linkedinController);

    return links;
  }

  Future<void> _pickProfilePhoto() async {
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1400,
      );
      if (image == null || !mounted) return;
      setState(() => _uploadingPhoto = true);
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Please sign in again.');
      final photoFile = File(image.path);
      if (await photoFile.length() > 5 * 1024 * 1024) {
        throw Exception('Choose an image smaller than 5 MB.');
      }
      final reference = FirebaseStorage.instance
          .ref()
          .child('profileImages')
          .child(user.uid)
          .child('profile.jpg');
      await reference.putFile(
        photoFile,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final url = await reference.getDownloadURL();
      if (!mounted) return;
      setState(() => _profileImageUrl = url);
    } catch (error) {
      if (mounted) _showMessage('Could not upload photo: $error');
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _addFeaturedProject() async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => const _FeaturedProjectDialog(),
    );

    if (!mounted || result == null) return;

    setState(() {
      _featuredProjects.add(result);
    });
  }

  Widget _profilePhotoPicker() {
    return Semantics(
      button: true,
      label: 'Add or change profile photo',
      child: InkWell(
        onTap: _uploadingPhoto ? null : _pickProfilePhoto,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 96,
          height: 96,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _DashedCirclePainter(
                    color: const Color(0xFF9A6AA0),
                    strokeWidth: 1.5,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: ClipOval(
                      child: _profileImageUrl.isNotEmpty
                          ? Image.network(
                              _profileImageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _emptyProfilePhoto(),
                            )
                          : _emptyProfilePhoto(),
                    ),
                  ),
                ),
              ),
              if (_uploadingPhoto)
                const Positioned.fill(
                  child: Center(
                    child: CircularProgressIndicator(color: clapPurple),
                  ),
                ),
              Positioned(
                right: 2,
                bottom: 5,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: clapPurple,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFFFF7F7),
                      width: 3,
                    ),
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyProfilePhoto() {
    return Container(
      color: const Color(0xFFFFF9FC),
      alignment: Alignment.center,
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_a_photo_outlined, color: Color(0xFF57145D), size: 30),
          SizedBox(height: 5),
          Text(
            'Add profile photo',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF57145D),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '(optional)',
            style: TextStyle(color: Color(0xFF57145D), fontSize: 9),
          ),
        ],
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (fullNameController.text.trim().isEmpty ||
        bioController.text.trim().isEmpty ||
        countryController.text.trim().isEmpty ||
        regionController.text.trim().isEmpty ||
        cityController.text.trim().isEmpty ||
        primaryRoleController.text.trim().isEmpty ||
        (primaryRoleController.text == 'Other' &&
            primaryRoleCustomController.text.trim().isEmpty) ||
        selectedLookingFor.isEmpty) {
      _showMessage(
        'Please complete your name, bio, country, state, city and required fields.',
      );
      return;
    }
    if (experienceController.text.trim().isEmpty) {
      _showMessage('Please select your experience level.');
      return;
    }

    if (availabilityController.text.trim().isEmpty) {
      _showMessage('Please select your availability.');
      return;
    }

    if (selectedProjectTypes.isEmpty) {
      _showMessage('Please select at least one preferred project type.');
      return;
    }

    if (selectedWorkArrangement.isEmpty) {
      _showMessage('Please select at least one work arrangement.');
      return;
    }

    final portfolioUrls = <String, TextEditingController>{
      'Portfolio website': portfolioController,
      'Showreel URL': showreelController,
      'Instagram': instagramController,
      'YouTube': youtubeController,
      'LinkedIn': linkedinController,
    };

    for (final entry in portfolioUrls.entries) {
      final value = entry.value.text.trim();

      if (value.isEmpty) continue;

      final uri = Uri.tryParse(value);
      final isValid =
          uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.contains('.') &&
          !value.contains(RegExp(r'\s'));

      if (!isValid) {
        _showMessage(
          'Please enter a valid URL for ${entry.key}, starting with https:// or http://.',
        );
        return;
      }
    }
    final ageText = ageController.text.trim();
    final age = ageText.isEmpty ? null : int.tryParse(ageText);
    if (ageText.isNotEmpty && (age == null || age < 18 || age > 100)) {
      _showMessage('Enter a valid age between 18 and 100.');
      return;
    }

    setState(() => loading = true);
    try {
      final authUser = FirebaseAuth.instance.currentUser;
      await UserService().updateUserProfile(
        uid: widget.profile.uid,
        fullName: fullNameController.text.trim(),
        phoneNumber: authUser?.phoneNumber ?? widget.profile.phoneNumber,
        bio: bioController.text.trim(),
        creativeRoles: selectedAdditionalRoles.toList(),
        lookingFor: selectedLookingFor.toList(),
        skills: selectedSkills.toList(),
        portfolioUrl: portfolioController.text.trim(),
        profileImageUrl: _profileImageUrl,
        age: age,
        country: countryController.text.trim(),
        region: regionController.text.trim(),
        city: cityController.text.trim(),
        primaryRole: primaryRoleController.text.trim() == 'Other'
            ? primaryRoleCustomController.text.trim()
            : primaryRoleController.text.trim(),
        experienceLevel: experienceController.text.trim(),
        availability: availabilityController.text.trim(),
        preferredProjectTypes: selectedProjectTypes.toList(),
        workArrangement: selectedWorkArrangement.toList(),
        portfolioLinks: _buildPortfolioLinks(),
        featuredProjects: _featuredProjects,
        onboardingCompleted: true,
        onboardingStep: 4,
      );

      if (!mounted) return;
      _showMessage(
        widget.isEditing
            ? 'Your profile has been updated successfully.'
            : 'Your profile has been saved privately.',
      );
      widget.onCompleted();
    } catch (error) {
      if (!mounted) return;
      _showMessage('Unable to save profile: $error');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget _expandableBioField() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: Color(0xFFCDAFCF), width: 1.15),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        child: SizedBox(
          height: _bioExpanded ? 115 : 56,
          child: TextFormField(
            controller: bioController,
            textCapitalization: TextCapitalization.sentences,
            maxLines: _bioExpanded ? 3 : 1,
            minLines: 1,
            maxLength: 300,
            onChanged: (value) {
              setState(() {});
            },
            keyboardType: _bioExpanded
                ? TextInputType.multiline
                : TextInputType.text,
            textAlignVertical: _bioExpanded
                ? TextAlignVertical.top
                : TextAlignVertical.center,
            onTap: () {
              if (!_bioExpanded) {
                setState(() => _bioExpanded = true);
              }
            },
            style: const TextStyle(
              color: Color(0xFF393440),
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            decoration: InputDecoration(
              labelText: 'Short bio *',
              floatingLabelBehavior: FloatingLabelBehavior.always,
              hintText: 'Tell the creative community about yourself',
              prefixIcon: Icon(
                Icons.edit_note_outlined,
                color: const Color(0xFF75427B),
                size: 25,
              ),
              suffixIcon: IconButton(
                tooltip: _bioExpanded ? 'Collapse bio' : 'Expand bio',
                onPressed: () {
                  if (_bioExpanded) {
                    FocusScope.of(context).unfocus();
                  }
                  setState(() => _bioExpanded = !_bioExpanded);
                },
                icon: Icon(
                  _bioExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: const Color(0xFF75427B),
                ),
              ),
              counterText: _bioExpanded
                  ? '${bioController.text.length}/300'
                  : '',
              counterStyle: const TextStyle(
                color: Color(0xFF89838F),
                fontSize: 10,
              ),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.82),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              labelStyle: const TextStyle(
                color: Color(0xFF5A245F),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              floatingLabelStyle: const TextStyle(
                color: Color(0xFF5A245F),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              hintStyle: const TextStyle(
                color: Color(0xFF89838F),
                fontSize: 13,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: const BorderSide(color: clapPurple, width: 1.8),
              ),
              errorBorder: border.copyWith(
                borderSide: const BorderSide(color: Colors.redAccent),
              ),
              focusedErrorBorder: border.copyWith(
                borderSide: const BorderSide(
                  color: Colors.redAccent,
                  width: 1.5,
                ),
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a short bio';
              }
              return null;
            },
          ),
        ),
      ),
    );
  }

  Widget _textField({
    required String label,
    required TextEditingController controller,
    String? hint,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    bool requiredField = false,
    bool compact = false,
  }) {
    final key = label.toLowerCase();
    final IconData fieldIcon = key.contains('name')
        ? Icons.person_outline
        : key.contains('bio') || key.contains('description')
        ? Icons.edit_note_outlined
        : key.contains('age')
        ? Icons.cake_outlined
        : key.contains('email')
        ? Icons.email_outlined
        : key.contains('phone')
        ? Icons.phone_outlined
        : key.contains('instagram')
        ? Icons.camera_alt_outlined
        : key.contains('youtube') || key.contains('showreel')
        ? Icons.play_circle_outline
        : key.contains('linkedin')
        ? Icons.work_outline
        : key.contains('website') || key.contains('url')
        ? Icons.link_outlined
        : Icons.edit_outlined;

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: Color(0xFFCDAFCF), width: 1.15),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 5 : 10),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        minLines: maxLines > 1 ? maxLines : 1,
        keyboardType: keyboardType,
        textAlignVertical: maxLines > 1
            ? TextAlignVertical.top
            : TextAlignVertical.center,
        style: const TextStyle(
          color: Color(0xFF393440),
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Padding(
            padding: EdgeInsets.only(top: maxLines > 1 ? 5 : 0),
            child: Icon(
              fieldIcon,
              color: const Color(0xFF75427B),
              size: compact ? 22 : 25,
            ),
          ),
          alignLabelWithHint: maxLines > 1,
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.82),
          constraints: maxLines == 1
              ? BoxConstraints(minHeight: compact ? 56 : 64)
              : null,
          contentPadding: maxLines > 1
              ? EdgeInsets.fromLTRB(
                  12,
                  compact ? 10 : 18,
                  16,
                  compact ? 10 : 18,
                )
              : EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: compact ? 10 : 14,
                ),

          labelStyle: const TextStyle(
            color: Color(0xFF5A245F),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          floatingLabelStyle: const TextStyle(
            color: Color(0xFF5A245F),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          hintStyle: const TextStyle(color: Color(0xFF89838F), fontSize: 14),
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: clapPurple, width: 1.8),
          ),
          errorBorder: border.copyWith(
            borderSide: const BorderSide(color: Colors.redAccent),
          ),
          focusedErrorBorder: border.copyWith(
            borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
          ),
        ),
        validator: requiredField
            ? (value) => value == null || value.trim().isEmpty
                  ? 'Please enter $label'
                  : null
            : null,
      ),
    );
  }

  Future<void> _showSingleSelect({
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        String query = '';
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final filtered = options
                .where(
                  (item) => item.toLowerCase().contains(query.toLowerCase()),
                )
                .toList();
            return SafeArea(
              child: Container(
                height: MediaQuery.of(context).size.height * 0.72,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    TextField(
                      autofocus: false,
                      decoration: InputDecoration(
                        hintText: 'Search $title',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onChanged: (value) => setSheetState(() => query = value),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, index) {
                          final option = filtered[index];
                          return Material(
                            color: Colors.transparent,
                            child: ListTile(
                              dense: true,
                              title: Text(option),
                              trailing: option == selected
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: clapPurple,
                                    )
                                  : null,
                              onTap: () => Navigator.pop(sheetContext, option),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (result != null) onSelected(result);
  }

  Future<void> _showMultiSelect({
    required String title,
    required List<String> options,
    required Set<String> selected,
    required ValueChanged<Set<String>> onChanged,
    bool allowCustom = true,
  }) async {
    final working = Set<String>.from(selected);
    final customController = TextEditingController();

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) {
          String query = '';

          return StatefulBuilder(
            builder: (context, setSheetState) {
              final filtered = options
                  .where(
                    (item) => item.toLowerCase().contains(query.toLowerCase()),
                  )
                  .toList();

              void addCustom() {
                final value = customController.text.trim();
                if (value.isNotEmpty) {
                  setSheetState(() => working.add(value));
                  customController.clear();
                }
              }

              return SafeArea(
                child: Container(
                  height: MediaQuery.of(context).size.height * 0.78,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Search $title',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: (value) =>
                            setSheetState(() => query = value),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView(
                          children: [
                            if (working.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Wrap(
                                  spacing: 7,
                                  runSpacing: 6,
                                  children: working
                                      .map(
                                        (item) => InputChip(
                                          label: Text(item),
                                          selected: true,
                                          onDeleted: () => setSheetState(
                                            () => working.remove(item),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ...filtered.map(
                              (option) => CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(option),
                                value: working.contains(option),
                                activeColor: clapPurple,
                                onChanged: (checked) => setSheetState(() {
                                  checked == true
                                      ? working.add(option)
                                      : working.remove(option);
                                }),
                              ),
                            ),
                            if (allowCustom) ...[
                              const Divider(),
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Add your own',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: customController,
                                      decoration: const InputDecoration(
                                        hintText: 'Enter a custom option',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: addCustom,
                                    icon: const Icon(
                                      Icons.add_circle,
                                      color: clapPurple,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: clapPurple,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(sheetContext),
                          child: Text('Done (${working.length} selected)'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      customController.dispose();
    }

    onChanged(working);
  }

  Widget _selectionField({
    required String label,
    required String value,
    required String hint,
    required VoidCallback onTap,
    List<String> selectedItems = const [],
    ValueChanged<String>? onRemove,
    bool compact = false,
  }) {
    final hasItems = selectedItems.isNotEmpty;
    final key = label.toLowerCase();
    final isLocationField =
        key.contains('country') ||
        key.contains('state') ||
        key.contains('region') ||
        key.contains('city');
    final IconData fieldIcon = key.contains('country')
        ? Icons.language
        : key.contains('state') || key.contains('region')
        ? Icons.location_on_outlined
        : key.contains('city')
        ? Icons.location_city_outlined
        : key.contains('role')
        ? Icons.badge_outlined
        : key.contains('skill')
        ? Icons.auto_awesome_outlined
        : key.contains('experience')
        ? Icons.workspace_premium_outlined
        : key.contains('availability')
        ? Icons.calendar_month_outlined
        : key.contains('project')
        ? Icons.movie_outlined
        : key.contains('work arrangement')
        ? Icons.work_outline
        : Icons.tune;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: Color(0xFFBFA7C2), width: 1.15),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 4 : 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: InputDecorator(
          isEmpty: false,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(
              fieldIcon,
              color: const Color(0xFF75427B),
              size: 25,
            ),
            suffixIcon: Icon(
              isLocationField && value.trim().isNotEmpty
                  ? Icons.check_circle_rounded
                  : Icons.keyboard_arrow_down_rounded,
              color: const Color(0xFF75427B),
              size: 23,
            ),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.82),
            contentPadding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: compact ? 7 : 14,
            ),
            constraints: BoxConstraints(minHeight: compact ? 49 : 64),
            labelStyle: const TextStyle(
              color: Color(0xFF5A245F),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            floatingLabelStyle: const TextStyle(
              color: Color(0xFF5A245F),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: const BorderSide(color: clapPurple, width: 1.8),
            ),
          ),
          child: hasItems
              ? SizedBox(
                  height: 34,
                  child: ClipRect(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: selectedItems
                            .map(
                              (item) => Padding(
                                padding: const EdgeInsets.only(right: 7),
                                child: InputChip(
                                  label: Text(
                                    item,
                                    maxLines: 1,
                                    softWrap: false,
                                  ),
                                  onDeleted: onRemove == null
                                      ? null
                                      : () => onRemove(item),
                                  selected: true,
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  selectedColor: const Color(0xFFF0E5F1),
                                  checkmarkColor: clapPurple,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                )
              : Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value.isEmpty ? hint : value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: value.isEmpty
                          ? const Color(0xFF89838F)
                          : const Color(0xFF393440),
                      fontSize: 14,
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _editorialAccent({
    required String eyebrow,
    required String title,
    bool compact = false,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: compact ? 10 : 22),
      padding: EdgeInsets.all(compact ? 10 : 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF4EAF4), Color(0xFFFFF8F3)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE9DDEB)),
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 40 : 48,
            height: compact ? 40 : 48,
            decoration: BoxDecoration(
              color: clapPurple,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.movie_creation_outlined,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow.toUpperCase(),
                  style: const TextStyle(
                    color: clapPurple,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: const TextStyle(
                    color: clapText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.auto_awesome, color: clapPurple, size: 20),
        ],
      ),
    );
  }

  Widget _sectionHeading(String title, String helper, {bool compact = false}) {
    return Padding(
      padding: EdgeInsets.only(top: compact ? 7 : 16, bottom: compact ? 8 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: clapText,
              fontSize: 15,
            ),
          ),
          SizedBox(height: compact ? 2 : 5),
          Text(
            helper,
            style: TextStyle(
              color: clapMuted,
              fontSize: compact ? 11 : 12,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepContent({int? step, bool editingLayout = false}) {
    switch (step ?? currentStep) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!editingLayout)
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final heroHeight = (width * 0.42).clamp(138.0, 158.0);
                  return SizedBox(
                    height: heroHeight + 58,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          top: 8,
                          right: -18,
                          width: width * 0.76,
                          height: heroHeight,
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (bounds) => const LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Colors.transparent,
                                Color(0x44FFFFFF),
                                Colors.white,
                              ],
                              stops: [0.0, 0.24, 0.55],
                            ).createShader(bounds),
                            child: Image.asset(
                              'assets/images/onboarding_hero.png',
                              fit: BoxFit.contain,
                              alignment: Alignment.centerRight,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          top: -10,
                          width: width * 0.48,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.isEditing ? 'Edit Your' : 'Create Your',
                                style: TextStyle(
                                  fontFamily: 'Georgia',
                                  fontSize: width < 370 ? 23 : 25,
                                  height: 1.0,
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF421044),
                                ),
                              ),
                              Text(
                                widget.isEditing
                                    ? 'Creative Profile'
                                    : 'Creative Identity',
                                style: TextStyle(
                                  fontFamily: 'Georgia',
                                  fontSize: width < 370 ? 23 : 25,
                                  height: 1.0,
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF421044),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                widget.isEditing
                                    ? 'Update your professional identity and creative journey.'
                                    : 'Where creative talent meets endless possibilities.',
                                style: TextStyle(
                                  color: Color(0xFF66516D),
                                  fontSize: 12,
                                  height: 1.38,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: width * 0.05,
                          bottom: 3,
                          child: _profilePhotoPicker(),
                        ),
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 4),
            _textField(
              label: 'Full professional name *',
              controller: fullNameController,
              hint: 'Enter your professional name',
              requiredField: true,
              compact: true,
            ),
            _selectionField(
              label: 'Country *',
              value: 'India',
              hint: 'India',
              onTap: _selectCountry,
              compact: true,
            ),
            _selectionField(
              label: 'State / Region *',
              value: regionController.text,
              hint: 'Select your state or region',
              onTap: _selectRegion,
              compact: true,
            ),
            _selectionField(
              label: 'City *',
              value: cityController.text,
              hint: 'Select your city',
              onTap: _selectCity,
              compact: true,
            ),
            _expandableBioField(),

            const Padding(
              padding: EdgeInsets.only(top: 1, bottom: 8),
              child: Text(
                'Your contact details stay private. You decide when your professional profile becomes visible.',
                style: TextStyle(color: clapMuted, fontSize: 11, height: 1.4),
              ),
            ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _editorialAccent(
              eyebrow: 'Step 02 · Creative identity',
              title: 'Show the craft, disciplines and skills you bring to a project',
            ),
            const Text(
              'Your creative identity',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: clapText,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Choose your main discipline, add other roles and select the skills you bring to a project.',
              style: TextStyle(color: clapMuted, height: 1.2),
            ),
            const SizedBox(height: 20),
            _selectionField(
              label: 'Primary creative role *',
              value: primaryRoleController.text,
              hint: 'Choose your primary role',

              onTap: () => _showSingleSelect(
                title: 'Primary creative role',
                options: _roles,
                selected: primaryRoleController.text,
                onSelected: (value) => setState(() {
                  primaryRoleController.text = value;
                }),
              ),
            ),
            if (primaryRoleController.text == 'Other')
              _textField(
                label: 'Enter your primary role *',
                controller: primaryRoleCustomController,
                hint: 'e.g. Stunt performer',
              ),
            _sectionHeading(
              'Additional creative roles',
              'Select all that apply.',
            ),
            _selectionField(
              label: 'Add additional roles',
              value: '',
              selectedItems: selectedAdditionalRoles.toList(),
              onRemove: (item) =>
                  setState(() => selectedAdditionalRoles.remove(item)),
              hint: 'Actor, Editor, Photographer and more',

              onTap: () => _showMultiSelect(
                title: 'Additional creative roles',
                options: _roles.where((r) => r != 'Other').toList(),
                selected: selectedAdditionalRoles,
                onChanged: (values) => setState(() {
                  selectedAdditionalRoles
                    ..clear()
                    ..addAll(values);
                }),
              ),
            ),
            _sectionHeading(
              'Skills and specialisations',
              'Examples: Video editing, lighting, scriptwriting, colour grading.',
            ),
            _selectionField(
              label: 'Select skills',
              value: '',
              selectedItems: selectedSkills.toList(),
              onRemove: (item) => setState(() => selectedSkills.remove(item)),
              hint: 'Choose skills and specialisations',

              onTap: () => _showMultiSelect(
                title: 'Skills and specialisations',
                options: _skillOptions,
                selected: selectedSkills,
                onChanged: (values) => setState(() {
                  selectedSkills
                    ..clear()
                    ..addAll(values);
                }),
              ),
            ),
            _selectionField(
              label: 'Experience level *',
              value: experienceController.text,
              hint: 'Choose your experience level',

              onTap: () => _showSingleSelect(
                title: 'Experience level',
                options: _experienceLevels,
                selected: experienceController.text,
                onSelected: (value) =>
                    setState(() => experienceController.text = value),
              ),
            ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _editorialAccent(
              eyebrow: 'Step 03 · Aspirations',
              title: 'Tell us what you want to create next',
            ),
            const Text(
              'Your next opportunity',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: clapText,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose the opportunities, productions and working styles that fit your ambitions.',
              style: TextStyle(color: clapMuted, height: 1.5),
            ),
            const SizedBox(height: 20),
            _sectionHeading(
              'What are you looking for? ',
              'Choose at least one. You can select multiple interests.',
            ),
            _selectionField(
              label: 'Opportunity interests *',
              value: '',
              selectedItems: selectedLookingFor.toList(),
              onRemove: (item) =>
                  setState(() => selectedLookingFor.remove(item)),
              hint: 'Film projects, collaborations, paid work…',
              onTap: () => _showMultiSelect(
                title: 'Opportunity interests',
                options: _opportunityOptions,
                selected: selectedLookingFor,
                onChanged: (values) => setState(() {
                  selectedLookingFor
                    ..clear()
                    ..addAll(values);
                  lookingForController.text = values.join(', ');
                }),
              ),
            ),
            _sectionHeading(
              'Availability',
              'Let collaborators know when you are ready to work.',
            ),
            _selectionField(
              label: 'Current availability *',
              value: availabilityController.text,
              hint: 'Choose your availability',
              onTap: () => _showSingleSelect(
                title: 'Availability',
                options: _availabilityOptions,
                selected: availabilityController.text,
                onSelected: (value) =>
                    setState(() => availabilityController.text = value),
              ),
            ),
            _sectionHeading(
              'Preferred project types',
              'Select the kinds of productions you would like to be part of.',
            ),
            _selectionField(
              label: 'Project types *',
              value: '',
              selectedItems: selectedProjectTypes.toList(),
              onRemove: (item) =>
                  setState(() => selectedProjectTypes.remove(item)),
              hint: 'Short films, web series, documentaries…',
              onTap: () => _showMultiSelect(
                title: 'Preferred project types',
                options: _projectTypeOptions,
                selected: selectedProjectTypes,
                onChanged: (values) => setState(() {
                  selectedProjectTypes
                    ..clear()
                    ..addAll(values);
                  projectTypesController.text = values.join(', ');
                }),
              ),
            ),
            _sectionHeading(
              'Work arrangement',
              'Choose every arrangement you are open to.',
            ),
            _selectionField(
              label: 'Work arrangement *',
              value: '',
              selectedItems: selectedWorkArrangement.toList(),
              onRemove: (item) =>
                  setState(() => selectedWorkArrangement.remove(item)),
              hint: 'On-site, remote, hybrid…',
              onTap: () => _showMultiSelect(
                title: 'Work arrangement',
                allowCustom: false,
                options: _workArrangementOptions,
                selected: selectedWorkArrangement,
                onChanged: (values) => setState(() {
                  selectedWorkArrangement
                    ..clear()
                    ..addAll(values);
                  workArrangementController.text = values.join(', ');
                }),
              ),
            ),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _editorialAccent(
              eyebrow: 'Step 04 · Portfolio',
              title: 'Bring your best work into the spotlight',
            ),
            const Text(
              'Your creative portfolio',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: clapText,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add links and featured projects that help collaborators understand your work. Everything here is optional.',
              style: TextStyle(color: clapMuted, height: 1.5),
            ),
            const SizedBox(height: 22),
            _textField(
              label: 'Portfolio website',
              controller: portfolioController,
              hint: 'https://yourportfolio.com',
              keyboardType: TextInputType.url,
            ),
            _sectionHeading(
              'Showreel / demo reel',
              'Add a link to your best work on YouTube or another video platform.',
            ),
            _textField(
              label: 'Showreel URL',
              controller: showreelController,
              hint: 'https://…',
              keyboardType: TextInputType.url,
            ),
            _sectionHeading(
              'Professional links',
              'Add the platforms where people can discover your work.',
            ),
            _textField(
              label: 'Instagram',
              controller: instagramController,
              hint: 'https://instagram.com/…',
              keyboardType: TextInputType.url,
            ),
            _textField(
              label: 'YouTube',
              controller: youtubeController,
              hint: 'https://youtube.com/…',
              keyboardType: TextInputType.url,
            ),
            _textField(
              label: 'LinkedIn',
              controller: linkedinController,
              hint: 'https://linkedin.com/in/…',
              keyboardType: TextInputType.url,
            ),

            _sectionHeading(
              'Featured projects',
              'Highlight selected projects and describe the role you played.',
            ),
            ..._featuredProjects.asMap().entries.map((entry) {
              final project = entry.value;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE7E1E9)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.movie_outlined,
                      color: clapPurple,
                      size: 25,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            project['title'] ?? 'Untitled project',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: clapText,
                            ),
                          ),
                          if ((project['role'] ?? '').isNotEmpty)
                            Text(
                              project['role']!,
                              style: const TextStyle(
                                color: clapMuted,
                                fontSize: 12,
                              ),
                            ),
                          if ((project['category'] ?? '').isNotEmpty)
                            Text(
                              project['category']!,
                              style: const TextStyle(
                                color: clapMuted,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove project',
                      onPressed: () =>
                          setState(() => _featuredProjects.removeAt(entry.key)),
                      icon: const Icon(Icons.delete_outline, color: clapMuted),
                    ),
                  ],
                ),
              );
            }),
            OutlinedButton.icon(
              onPressed: _addFeaturedProject,
              icon: const Icon(Icons.add),
              label: const Text('Add a featured project'),
              style: OutlinedButton.styleFrom(
                foregroundColor: clapPurple,
                side: const BorderSide(color: clapPurple),
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            const SizedBox(height: 22),
            _sectionHeading(
              'Profile preview',
              'A private preview of how your professional identity is taking shape.',
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: const Color(0xFFE7E1E9)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0D24152B),
                    blurRadius: 16,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 27,
                        backgroundColor: const Color(0xFFEDE5F2),
                        backgroundImage: _profileImageUrl.isNotEmpty
                            ? NetworkImage(_profileImageUrl)
                            : null,
                        child: _profileImageUrl.isEmpty
                            ? const Icon(
                                Icons.person_outline,
                                color: clapPurple,
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fullNameController.text.trim().isEmpty
                                  ? 'Your professional name'
                                  : fullNameController.text.trim(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: clapText,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              primaryRoleController.text.isEmpty
                                  ? 'Your primary creative role'
                                  : primaryRoleController.text,
                              style: const TextStyle(
                                color: clapPurple,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              [
                                cityController.text,
                                countryController.text,
                              ].where((e) => e.trim().isNotEmpty).join(', '),
                              style: const TextStyle(
                                color: clapMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.lock_outline,
                        color: clapPurple,
                        size: 18,
                      ),
                    ],
                  ),
                  if (bioController.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 13),
                    Text(
                      bioController.text.trim(),
                      style: const TextStyle(color: clapText, height: 1.4),
                    ),
                  ],
                  if (selectedSkills.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: selectedSkills
                          .take(5)
                          .map(
                            (skill) => Chip(
                              label: Text(
                                skill,
                                style: const TextStyle(fontSize: 10),
                              ),
                              backgroundColor: const Color(0xFFF2EAF4),
                              visualDensity: VisualDensity.compact,
                              side: BorderSide.none,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    '${_featuredProjects.length} featured project(s) · Saved privately',
                    style: const TextStyle(
                      color: clapMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF1E8F3), Color(0xFFFFF7F1)],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE7DCEB)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline, color: clapPurple, size: 22),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Your profile will be saved privately. You can review it and publish it later from your Profile page. Nothing becomes public automatically.',
                      style: TextStyle(color: clapText, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      return _buildEditProfileScreen();
    }
    final stepNames = [
      widget.isEditing ? 'Personal Information' : 'Introduction',
      'Creative identity',
      'Aspirations',
      'Portfolio',
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFFFF7F7),
      appBar: currentStep == 0
          ? null
          : AppBar(
              automaticallyImplyLeading: false,
              backgroundColor: const Color(0xFFFFF7F7),
              elevation: 0,
              title: Text(
                stepNames[currentStep],
                style: const TextStyle(
                  color: clapText,
                  fontWeight: FontWeight.bold,
                ),
              ),
              actions: const [
                Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Center(
                    child: Text(
                      'CLAP24',
                      style: TextStyle(
                        color: clapPurple,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),

      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 12),
                  children: [
                    if (currentStep == 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Center(
                          child: Image.asset(
                            'assets/images/clap24_logo.png',
                            height: 42,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    Text(
                      'STEP 0${currentStep + 1} OF 04',
                      style: const TextStyle(
                        color: clapPurple,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: (currentStep + 1) / 4,
                        minHeight: 6,
                        backgroundColor: const Color(0xFFE8E3EB),
                        color: clapPurple,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      stepNames[currentStep],
                      style: const TextStyle(color: clapMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    _stepContent(),
                    const SizedBox(height: 6),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (currentStep > 0)
                      OutlinedButton(
                        onPressed: loading
                            ? null
                            : () => setState(() => currentStep--),
                        child: const Text('Back'),
                      ),
                    SizedBox(
                      height: 52,
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: loading
                            ? null
                            : currentStep == 3
                            ? _saveProfile
                            : _nextStep,
                        style: FilledButton.styleFrom(
                          backgroundColor: clapPurple,
                          foregroundColor: Colors.white,
                          overlayColor: Colors.white.withValues(alpha: 0.12),
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: loading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                currentStep == 3
                                    ? (widget.isEditing
                                          ? 'Save Changes'
                                          : 'Save profile privately')
                                    : 'Continue',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                    if (currentStep == 3)
                      TextButton(
                        onPressed: loading ? null : _saveProfile,
                        child: const Text(
                          'Skip portfolio and save',
                          style: TextStyle(color: clapPurple),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    const dashCount = 42;
    const sweep = (2 * 3.141592653589793) / dashCount;
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweep,
        sweep * 0.58,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

class _FeaturedProjectDialog extends StatefulWidget {
  const _FeaturedProjectDialog();

  @override
  State<_FeaturedProjectDialog> createState() => _FeaturedProjectDialogState();
}

class _FeaturedProjectDialogState extends State<_FeaturedProjectDialog> {
  final title = TextEditingController();
  final category = TextEditingController();
  final role = TextEditingController();
  final link = TextEditingController();
  final description = TextEditingController();
  final cover = TextEditingController();

  @override
  void dispose() {
    title.dispose();
    category.dispose();
    role.dispose();
    link.dispose();
    description.dispose();
    cover.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  void _submit() {
    if (title.text.trim().isEmpty) return;

    Navigator.pop(context, {
      'title': title.text.trim(),
      'category': category.text.trim(),
      'role': role.text.trim(),
      'url': link.text.trim(),
      'description': description.text.trim(),
      'coverImageUrl': cover.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add featured project'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(title, 'Project title *'),
            _field(category, 'Category'),
            _field(role, 'Your role in the project'),
            _field(link, 'Project link', keyboardType: TextInputType.url),
            _field(description, 'Short description', maxLines: 3),
            _field(
              cover,
              'Cover image URL (optional)',
              keyboardType: TextInputType.url,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add project')),
      ],
    );
  }
}

class ProfileVisibilityCard extends StatefulWidget {
  final UserModel profile;
  final Future<void> Function() onChanged;

  const ProfileVisibilityCard({
    super.key,
    required this.profile,
    required this.onChanged,
  });

  @override
  State<ProfileVisibilityCard> createState() => _ProfileVisibilityCardState();
}

class _ProfileVisibilityCardState extends State<ProfileVisibilityCard> {
  late bool isPublic;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    isPublic = widget.profile.visibility == 'public';
  }

  Future<void> changeVisibility(bool value) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(value ? 'Publish your profile?' : 'Make profile private?'),
        content: Text(
          value
              ? 'Other CLAP24 users will be able to discover your profile.'
              : 'Your profile will be removed from public discovery.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(value ? 'Publish' : 'Make Private'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => isSaving = true);

    try {
      if (value) {
        await UserService().publishProfile(widget.profile.uid);
      } else {
        await UserService().unpublishProfile(widget.profile.uid);
      }

      if (!mounted) return;

      await widget.onChanged();

      if (!mounted) return;

      setState(() {
        isPublic = value;
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value
                ? 'Your profile is now public.'
                : 'Your profile is now private.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() => isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update visibility: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFECE8EE)),
      ),
      child: Row(
        children: [
          Icon(
            isPublic ? Icons.public : Icons.lock_outline,
            color: clapPurple,
            size: 23,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Profile visibility',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: clapText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isSaving
                      ? 'Updating visibility...'
                      : isPublic
                      ? 'Your profile is publicly visible'
                      : 'Your profile is saved privately',
                  style: const TextStyle(fontSize: 11, color: clapMuted),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: isPublic,
            activeTrackColor: clapPurple,
            onChanged: isSaving ? null : changeVisibility,
          ),
        ],
      ),
    );
  }
}
