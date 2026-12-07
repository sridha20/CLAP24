
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_options.dart';
import 'models/user_model.dart';
import 'services/user_service.dart';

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
      (match) => String.fromCharCode(
        match.group(0)!.codeUnitAt(0) - 0x0966 + 0x0030,
      ),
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

class _AuthenticatedUserGateState extends State<AuthenticatedUserGate> {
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

    if (existingProfile != null) return;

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
  const ClapHomePage({super.key});

  @override
  State<ClapHomePage> createState() => _ClapHomePageState();
}

class _ClapHomePageState extends State<ClapHomePage> {
  int selectedTab = 0;
  String selectedCategory = 'All';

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
      return item['title'].toString().toLowerCase().contains(
        searchText.toLowerCase(),
      );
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
                    hintStyle: const TextStyle(fontSize: 13, color: clapMuted),
                    prefixIcon: const Icon(Icons.search, color: clapPurple),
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
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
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
            delegate: SliverChildBuilderDelegate((context, index) {
              final item = filteredCategories[index];

              return ExploreCategoryCard(
                title: item['title'],
                icon: item['icon'],
              );
            }, childCount: filteredCategories.length),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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
  const ProfilePage({super.key});

  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Continue with Firebase sign-out even if Google sign-out fails.
    }

    await FirebaseAuth.instance.signOut();
  }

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
              onPressed: signOut,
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

