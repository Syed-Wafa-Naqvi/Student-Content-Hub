import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show Uint8List, kDebugMode;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:academia_sync/core/app_core.dart';
import 'package:academia_sync/features/ai/ai_providers.dart';
import 'package:academia_sync/features/ai/models/ai_models.dart';
import 'package:academia_sync/features/ai/presentation/admin_ai_panel.dart';
import 'package:academia_sync/features/ai/presentation/ai_hub_screen.dart';
import 'package:academia_sync/features/ai/presentation/ai_study_studio_sheet.dart';
import 'package:academia_sync/features/viewer/presentation/screens/viewer_screen.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

export 'package:academia_sync/core/app_core.dart';

Future<void> _initializeFirebaseAppCheck() async {
  final enabled = dotenv.isInitialized
      ? (dotenv.env['FIREBASE_APPCHECK_ENABLED']?.trim().toLowerCase() !=
          'false')
      : true;
  if (!enabled) {
    AppLogger.warning('FirebaseAppCheck',
        'Skipped App Check activation (FIREBASE_APPCHECK_ENABLED=false).');
    return;
  }

  final webDebugToken = dotenv.isInitialized
      ? dotenv.env['FIREBASE_APPCHECK_WEB_DEBUG_TOKEN']?.trim()
      : null;
  final androidDebugToken = dotenv.isInitialized
      ? dotenv.env['FIREBASE_APPCHECK_ANDROID_DEBUG_TOKEN']?.trim()
      : null;
  final recaptchaKey = dotenv.isInitialized
      ? dotenv.env['FIREBASE_APPCHECK_RECAPTCHA_SITE_KEY']?.trim()
      : null;
  final windowsDebugToken = dotenv.isInitialized
      ? dotenv.env['FIREBASE_APPCHECK_WINDOWS_DEBUG_TOKEN']?.trim()
      : null;

  final WebProvider webProvider;
  if (!kDebugMode && recaptchaKey != null && recaptchaKey.isNotEmpty) {
    webProvider = ReCaptchaV3Provider(recaptchaKey);
  } else {
    webProvider = WebDebugProvider(
      debugToken: (webDebugToken != null && webDebugToken.isNotEmpty)
          ? webDebugToken
          : null,
    );
    if (kDebugMode && (webDebugToken == null || webDebugToken.isEmpty)) {
      AppLogger.warning(
        'FirebaseAppCheck',
        'FIREBASE_APPCHECK_WEB_DEBUG_TOKEN is empty in .env. Register the debug token from Chrome DevTools Console in Firebase Console > App Check > Apps > Manage debug tokens.',
      );
    }
  }

  await FirebaseAppCheck.instance.activate(
    providerWeb: webProvider,
    providerAndroid: kDebugMode
        ? AndroidDebugProvider(
            debugToken:
                (androidDebugToken != null && androidDebugToken.isNotEmpty)
                    ? androidDebugToken
                    : null,
          )
        : (androidDebugToken != null && androidDebugToken.isNotEmpty)
            ? AndroidDebugProvider(debugToken: androidDebugToken)
            : const AndroidPlayIntegrityProvider(),
    providerApple: kDebugMode
        ? const AppleDebugProvider()
        : const AppleDeviceCheckProvider(),
    providerWindows: WindowsDebugProvider(
      debugToken: (windowsDebugToken != null && windowsDebugToken.isNotEmpty)
          ? windowsDebugToken
          : null,
    ),
  );
  AppLogger.info(
      'FirebaseAppCheck', 'Activated Firebase App Check (debug=$kDebugMode).');
}

////////////////////////////////////////////////////////////////// -------------------------------------------------------------
// App Entrypoint
// -------------------------------------------------------------
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: '.env');
  } catch (e, st) {
    AppLogger.warning('DotEnv', 'Could not load .env asset: $e');
    AppLogger.error('DotEnv', 'DotEnv load warning', error: e, stackTrace: st);
  }

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    AppLogger.info('FirebaseInit',
        'Firebase initialized for ${DefaultFirebaseOptions.currentPlatform.projectId}.');
    if (Firebase.apps.isNotEmpty) {
      await _initializeFirebaseAppCheck();
    }
  } catch (e, st) {
    // Allows running on unsupported desktop platforms (e.g. Linux) or tests while logging why
    AppLogger.error('FirebaseInit',
        'Firebase / App Check initialization failed or unsupported',
        error: e, stackTrace: st);
  }

  runApp(const ProviderScope(child: StudentVaultApp()));
}

class StudentVaultApp extends ConsumerWidget {
  const StudentVaultApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final user = ref.watch(userProvider);

    return MaterialApp(
      title: 'Student Vault',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        fontFamily: 'Inter',
        colorScheme: ColorScheme.fromSeed(
          // @color App: UI color styling
          seedColor: VaultColors.terracotta,
          // @color App: UI color styling
          primary: VaultColors.terracotta,
          // @color App: UI color styling
          secondary: VaultColors.forestGreen,
          // @color App: UI color styling
          surface: VaultColors.cream,
          brightness: Brightness.light,
        ),
        // @color App: UI color styling
        scaffoldBackgroundColor: VaultColors.cream,
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          // @color App: UI color styling
          backgroundColor: VaultColors.cream,
          // @color App: UI color styling
          foregroundColor: VaultColors.charcoal,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            // @color App: UI color styling
            side: BorderSide(color: Colors.black.withValues(alpha: 0.05)),
          ),
          // @color App: UI color styling
          color: VaultColors.creamCard,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        fontFamily: 'Inter',
        colorScheme: ColorScheme.fromSeed(
          // @color App: UI color styling
          seedColor: VaultColors.terracotta,
          // @color App: UI color styling
          primary: VaultColors.terracotta,
          // @color App: UI color styling
          secondary: VaultColors.forestGreen,
          // @color App: UI color styling
          surface: VaultColors.darkBackground,
          brightness: Brightness.dark,
        ),
        // @color App: UI color styling
        scaffoldBackgroundColor: VaultColors.darkBackground,
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          // @color App: UI color styling
          backgroundColor: VaultColors.darkBackground,
          // @color App: UI color styling
          foregroundColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            // @color App: UI color styling
            side: const BorderSide(color: VaultColors.darkBorder),
          ),
          // @color App: UI color styling
          color: VaultColors.darkCard,
        ),
      ),
      home: user.isAuthenticated ? const MainAppScaffold() : const AuthScreen(),
    );
  }
}

// ============================================================================
// AUTHENTICATION SCREEN (Sign In & OTP Registration)
// ============================================================================
// @screen AuthScreen: AuthScreen widget
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final _loginUserCtrl = TextEditingController();
  final _loginPassCtrl = TextEditingController();
  bool _obscureLoginPass = true;

  String _registerRole = 'student'; // 'student' or 'admin'
  final _studentFirstCtrl = TextEditingController();
  final _studentLastCtrl = TextEditingController();
  String _selectedDepartment = kAvailableDepartments.first;
  String _selectedSemester = kAvailableSemesters.first;
  final _studentIdCtrl = TextEditingController();
  final _studentEmailCtrl = TextEditingController();
  final _studentPassCtrl = TextEditingController();
  bool _obscureStudentPass = true;

  bool _isOtpStep = false;
  final _otpController = TextEditingController();
  int _otpRemainingSeconds = 60;
  Timer? _otpTimer;

  final _adminFirstCtrl = TextEditingController();
  final _adminLastCtrl = TextEditingController();
  final _adminEmailCtrl = TextEditingController();
  final _adminPassCtrl = TextEditingController();
  bool _obscureAdminPass = true;

  bool _loading = false;
  String? _errorMsg;
  String? _successMsg;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_handleTabChange);
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) {
      setState(() {
        _errorMsg = null;
        _successMsg = null;
      });
      if (_tabController.index == 0) {
        // Switched from Register to Sign In: reset unsubmitted registration state
        _resetRegisterForm();
      } else {
        // Switched from Sign In to Register: reset login form
        _resetLoginForm();
      }
    }
  }

  void _resetLoginForm() {
    _loginUserCtrl.clear();
    _loginPassCtrl.clear();
  }

  void _resetRegisterForm() {
    _studentFirstCtrl.clear();
    _studentLastCtrl.clear();
    _studentIdCtrl.clear();
    _studentEmailCtrl.clear();
    _studentPassCtrl.clear();
    _otpController.clear();
    _adminFirstCtrl.clear();
    _adminLastCtrl.clear();
    _adminEmailCtrl.clear();
    _adminPassCtrl.clear();
    _otpTimer?.cancel();
    _isOtpStep = false;
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    _otpTimer?.cancel();
    _loginUserCtrl.dispose();
    _loginPassCtrl.dispose();
    _studentFirstCtrl.dispose();
    _studentLastCtrl.dispose();
    _studentIdCtrl.dispose();
    _studentEmailCtrl.dispose();
    _studentPassCtrl.dispose();
    _otpController.dispose();
    _adminFirstCtrl.dispose();
    _adminLastCtrl.dispose();
    _adminEmailCtrl.dispose();
    _adminPassCtrl.dispose();
    super.dispose();
  }

  void _startOtpTimer() {
    _otpTimer?.cancel();
    setState(() => _otpRemainingSeconds = 60);
    _otpTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_otpRemainingSeconds > 0) {
        setState(() => _otpRemainingSeconds--);
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _showForgotPasswordDialog() async {
    final emailCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    bool otpSent = false;
    bool busy = false;
    String? msg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Reset Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                enabled: !otpSent,
                decoration: const InputDecoration(
                    labelText: 'University Email',
                    border: OutlineInputBorder()),
              ),
              if (otpSent) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: otpCtrl,
                  decoration: const InputDecoration(
                      labelText: '6-digit OTP', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'New Password (min 8 chars)',
                      border: OutlineInputBorder()),
                ),
              ],
              if (msg != null) ...[
                const SizedBox(height: 10),
                Text(msg!,
                    style: const TextStyle(
                        // @color AuthScreen: UI color styling
                        fontSize: 12, color: VaultColors.terracotta)),
              ],
            ],
          ),
          actions: [
            TextButton(
                // @button AuthScreen: user tap action
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  // @color AuthScreen: UI color styling
                  backgroundColor: VaultColors.terracotta,
                  // @color AuthScreen: UI color styling
                  foregroundColor: Colors.white),
              // @button AuthScreen: user tap action
              onPressed: busy
                  ? null
                  : () async {
                      setDialogState(() {
                        busy = true;
                        msg = null;
                      });
                      try {
                        final dio = ref.read(dioProvider);
                        if (!otpSent) {
                          // @api AuthScreen: backend API request
                          final res = await dio.post<dynamic>(
                              'auth/forgot-password/',
                              data: {'email': emailCtrl.text.trim()});
                          final debugOtp = res.data is Map
                              ? res.data['debug_otp']?.toString()
                              : null;
                          setDialogState(() {
                            otpSent = true;
                            busy = false;
                            msg = debugOtp != null
                                ? 'OTP sent (Debug OTP: $debugOtp)'
                                : 'OTP sent to your email.';
                          });
                        } else {
                          await dio
                              // @api AuthScreen: backend API request
                              .post<dynamic>('auth/reset-password/', data: {
                            'email': emailCtrl.text.trim(),
                            'otp': otpCtrl.text.trim(),
                            'new_password': newPassCtrl.text,
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'Password reset! You can now sign in.'),
                                  // @color AuthScreen: UI color styling
                                  backgroundColor: VaultColors.forestGreen),
                            );
                          }
                        }
                      } catch (e) {
                        setDialogState(() {
                          busy = false;
                          msg = 'Error: $e';
                        });
                      }
                    },
              child: Text(otpSent ? 'Reset Password' : 'Send OTP'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (_loginUserCtrl.text.trim().isEmpty ||
        _loginPassCtrl.text.trim().isEmpty) {
      setState(() => _errorMsg = 'Please enter username/email and password.');
      return;
    }

    setState(() {
      _loading = true;
      _errorMsg = null;
      _successMsg = null;
    });

    final res = await ref.read(userProvider.notifier).login(
          _loginUserCtrl.text.trim(),
          _loginPassCtrl.text.trim(),
        );

    if (mounted) {
      setState(() {
        _loading = false;
        if (res['success'] != true) {
          _errorMsg =
              res['message']?.toString() ?? 'Invalid login credentials.';
        }
      });
    }
  }

  Future<void> _handleSendStudentOtp() async {
    if (_studentFirstCtrl.text.trim().isEmpty ||
        _studentLastCtrl.text.trim().isEmpty ||
        _studentIdCtrl.text.trim().isEmpty ||
        _studentEmailCtrl.text.trim().isEmpty ||
        _studentPassCtrl.text.trim().isEmpty) {
      setState(
          () => _errorMsg = 'Please fill out all required student fields.');
      return;
    }

    if (_studentPassCtrl.text.trim().length < 8) {
      setState(
          () => _errorMsg = 'Password must be at least 8 characters long.');
      return;
    }

    setState(() {
      _loading = true;
      _errorMsg = null;
      _successMsg = null;
    });

    try {
      final dio = ref.read(dioProvider);
      // @api AuthScreen: backend API request
      final res = await dio.post<dynamic>('auth/send-otp/', data: {
        'email': _studentEmailCtrl.text.trim().toLowerCase(),
        'first_name': _studentFirstCtrl.text.trim(),
        'last_name': _studentLastCtrl.text.trim(),
        'department': _selectedDepartment,
        'semester': _selectedSemester,
        'student_id': _studentIdCtrl.text.trim(),
        'password': _studentPassCtrl.text.trim(),
      });

      if (res.statusCode == 200 || res.statusCode == 201) {
        _otpController.clear();
        setState(() {
          _isOtpStep = true;
          _successMsg =
              'Verification code sent to ${_studentEmailCtrl.text.trim()}. Please enter the 6-digit code from your email.';
        });
        _startOtpTimer();
      }
    } on DioException catch (e) {
      final msg = extractApiErrorMessage(e.response?.data,
          fallback: 'Could not send verification code.');
      setState(() => _errorMsg = msg);
    } catch (e) {
      setState(() => _errorMsg = 'Error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleVerifyOtpAndRegister() async {
    if (_otpController.text.trim().length != 6) {
      setState(() => _errorMsg = 'Please enter the 6-digit OTP code.');
      return;
    }

    setState(() {
      _loading = true;
      _errorMsg = null;
      _successMsg = null;
    });

    try {
      final dio = ref.read(dioProvider);
      // @api AuthScreen: backend API request
      final res = await dio.post<dynamic>('auth/verify-otp-register/', data: {
        'email': _studentEmailCtrl.text.trim().toLowerCase(),
        'otp': _otpController.text.trim(),
        'first_name': _studentFirstCtrl.text.trim(),
        'last_name': _studentLastCtrl.text.trim(),
        'department': _selectedDepartment,
        'semester': _selectedSemester,
        'student_id': _studentIdCtrl.text.trim(),
        'password': _studentPassCtrl.text.trim(),
      });

      if (res.statusCode == 200 || res.statusCode == 201) {
        final data = res.data as Map<String, dynamic>;
        final access = data['access'] ??
            data['data']?['access'] ??
            data['tokens']?['access'];
        final refresh = data['refresh'] ??
            data['data']?['refresh'] ??
            data['tokens']?['refresh'];
        final userData =
            (data['user'] ?? data['data']?['user']) as Map<String, dynamic>;
        if (access != null) {
          ref.read(userProvider.notifier).setLoggedInUser(
                userData,
                access.toString(),
                refresh?.toString(),
              );
        }
      }
    } on DioException catch (e) {
      final msg = extractApiErrorMessage(e.response?.data,
          fallback: 'OTP verification failed.');
      setState(() => _errorMsg = msg);
    } catch (e) {
      setState(() => _errorMsg = 'Error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleRegisterAdmin() async {
    if (_adminFirstCtrl.text.trim().isEmpty ||
        _adminLastCtrl.text.trim().isEmpty ||
        _adminEmailCtrl.text.trim().isEmpty ||
        _adminPassCtrl.text.trim().isEmpty) {
      setState(
          () => _errorMsg = 'Please fill out all admin registration fields.');
      return;
    }

    if (_adminPassCtrl.text.trim().length < 8) {
      setState(() =>
          _errorMsg = 'Admin password must be at least 8 characters long.');
      return;
    }

    setState(() {
      _loading = true;
      _errorMsg = null;
      _successMsg = null;
    });

    try {
      final dio = ref.read(dioProvider);
      // @api AuthScreen: backend API request
      final res = await dio.post<dynamic>('auth/register-admin/', data: {
        'first_name': _adminFirstCtrl.text.trim(),
        'last_name': _adminLastCtrl.text.trim(),
        'email': _adminEmailCtrl.text.trim().toLowerCase(),
        'password': _adminPassCtrl.text.trim(),
      });

      if (res.statusCode == 201 || res.statusCode == 200) {
        if (mounted) {
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              // @color AuthScreen: UI color styling
              backgroundColor: VaultColors.creamCard,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              icon: const Icon(Icons.mark_email_read_outlined,
                  // @color AuthScreen: UI color styling
                  size: 48, color: VaultColors.forestGreen),
              title: const Text('Admin Request Submitted',
                  style: TextStyle(
                      fontFamily: 'serif', fontWeight: FontWeight.bold)),
              content: const Text(
                'Your admin registration request has been submitted to the super administrator.\n\nYou will be notified and able to sign in once your request is approved in the Admin Hub.',
              ),
              actions: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    // @color AuthScreen: UI color styling
                    backgroundColor: VaultColors.forestGreen,
                    // @color AuthScreen: UI color styling
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  // @button AuthScreen: user tap action
                  onPressed: () {
                    Navigator.pop(ctx);
                    _tabController.animateTo(0);
                  },
                  child: const Text('Back to Sign In'),
                ),
              ],
            ),
          );
        }
      }
    } on DioException catch (e) {
      final msg = extractApiErrorMessage(e.response?.data,
          fallback: 'Admin registration failed.');
      setState(() => _errorMsg = msg);
    } catch (e) {
      setState(() => _errorMsg = 'Error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      // @color AuthScreen: UI color styling
      backgroundColor: isDark ? VaultColors.darkBackground : VaultColors.cream,
      appBar: AppBar(
        title: const Text(
          'Student Vault',
          style: TextStyle(
              fontFamily: 'serif', fontSize: 24, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Toggle Theme',
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode,
                // @color AuthScreen: UI color styling
                color: VaultColors.terracotta),
            // @button AuthScreen: user tap action
            onPressed: () => ref.read(themeModeProvider.notifier).toggleTheme(),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              // @color AuthScreen: UI color styling
              color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(
                    color: isDark
                        // @color AuthScreen: UI color styling
                        ? VaultColors.darkBorder
                        // @color AuthScreen: UI color styling
                        : Colors.black.withValues(alpha: 0.06)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(28.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        // @color AuthScreen: UI color styling
                        color: VaultColors.terracotta.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.school,
                          // @color AuthScreen: UI color styling
                          size: 40, color: VaultColors.terracotta),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Student Vault',
                      style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 26,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Access, share & review academic resources',
                      style:
                          // @color AuthScreen: UI color styling
                          TextStyle(color: VaultColors.mutedText, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark
                            // @color AuthScreen: UI color styling
                            ? VaultColors.darkCardElevated
                            // @color AuthScreen: UI color styling
                            : VaultColors.softPeach,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicator: BoxDecoration(
                          // @color AuthScreen: UI color styling
                          color: VaultColors.terracotta,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        indicatorSize: TabBarIndicatorSize.tab,
                        // @color AuthScreen: UI color styling
                        labelColor: Colors.white,
                        unselectedLabelColor:
                            // @color AuthScreen: UI color styling
                            isDark ? Colors.white70 : VaultColors.charcoal,
                        labelStyle: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                        tabs: const [
                          Tab(text: 'Sign In'),
                          Tab(text: 'Register'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_errorMsg != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          // @color AuthScreen: UI color styling
                          color: Colors.red.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              // @color AuthScreen: UI color styling
                              color: Colors.red.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline,
                                // @color AuthScreen: UI color styling
                                color: Colors.red, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(_errorMsg!,
                                    style: const TextStyle(
                                        // @color AuthScreen: UI color styling
                                        color: Colors.red, fontSize: 13))),
                          ],
                        ),
                      ),
                    if (_successMsg != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          // @color AuthScreen: UI color styling
                          color: Colors.green.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              // @color AuthScreen: UI color styling
                              color: Colors.green.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_outline,
                                // @color AuthScreen: UI color styling
                                color: Colors.green, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(_successMsg!,
                                    style: const TextStyle(
                                        // @color AuthScreen: UI color styling
                                        color: Colors.green, fontSize: 13))),
                          ],
                        ),
                      ),
                    SizedBox(
                      height: 520,
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildSignInTab(),
                          _buildRegisterTab(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignInTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        TextField(
          controller: _loginUserCtrl,
          decoration: InputDecoration(
            labelText: 'Username or Email',
            prefixIcon: const Icon(Icons.person_outline),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _loginPassCtrl,
          obscureText: _obscureLoginPass,
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              icon: Icon(
                  _obscureLoginPass ? Icons.visibility_off : Icons.visibility),
              // @button AuthScreen: user tap action
              onPressed: () =>
                  setState(() => _obscureLoginPass = !_obscureLoginPass),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            // @color AuthScreen: UI color styling
            backgroundColor: VaultColors.terracotta,
            // @color AuthScreen: UI color styling
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          // @button AuthScreen: user tap action
          onPressed: _loading ? null : _handleLogin,
          child: _loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      // @color AuthScreen: UI color styling
                      color: Colors.white, strokeWidth: 2))
              : const Text('Sign In to Vault',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            // @button AuthScreen: user tap action
            onPressed: _showForgotPasswordDialog,
            child: const Text('Forgot Password?',
                // @color AuthScreen: UI color styling
                style: TextStyle(color: VaultColors.terracotta, fontSize: 13)),
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('Student (OTP)')),
                selected: _registerRole == 'student',
                // @color AuthScreen: UI color styling
                selectedColor: VaultColors.terracotta.withValues(alpha: 0.2),
                onSelected: (sel) {
                  if (sel) {
                    setState(() {
                      _registerRole = 'student';
                      _isOtpStep = false;
                      _errorMsg = null;
                      _successMsg = null;
                      _adminFirstCtrl.clear();
                      _adminLastCtrl.clear();
                      _adminEmailCtrl.clear();
                      _adminPassCtrl.clear();
                    });
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('Admin (Approval)')),
                selected: _registerRole == 'admin',
                // @color AuthScreen: UI color styling
                selectedColor: VaultColors.forestGreen.withValues(alpha: 0.2),
                onSelected: (sel) {
                  if (sel) {
                    setState(() {
                      _registerRole = 'admin';
                      _isOtpStep = false;
                      _errorMsg = null;
                      _successMsg = null;
                      _studentFirstCtrl.clear();
                      _studentLastCtrl.clear();
                      _studentIdCtrl.clear();
                      _studentEmailCtrl.clear();
                      _studentPassCtrl.clear();
                      _otpController.clear();
                      _otpTimer?.cancel();
                    });
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _registerRole == 'student'
              ? (_isOtpStep ? _buildStudentOtpStep() : _buildStudentFormStep())
              : _buildAdminFormStep(),
        ),
      ],
    );
  }

  Widget _buildStudentFormStep() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _studentFirstCtrl,
                  decoration: InputDecoration(
                    labelText: 'First Name *',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _studentLastCtrl,
                  decoration: InputDecoration(
                    labelText: 'Last Name *',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: const Key('register_department_dropdown'),
            isExpanded: true,
            initialValue: _selectedDepartment,
            decoration: InputDecoration(
              labelText: 'Department *',
              prefixIcon: const Icon(Icons.school_outlined),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            items: kAvailableDepartments.map((dept) {
              return DropdownMenuItem<String>(
                value: dept,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.asset(
                        getDepartmentLogo(dept),
                        width: 18,
                        height: 18,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.school, size: 16),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                          dept == 'IT' ? 'IT (Information Technology)' : dept,
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedDepartment = val);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: const Key('register_semester_dropdown'),
            isExpanded: true,
            initialValue: _selectedSemester,
            decoration: InputDecoration(
              labelText: 'Semester *',
              prefixIcon: const Icon(Icons.calendar_today_outlined),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            items: kAvailableSemesters.map((sem) {
              return DropdownMenuItem<String>(
                value: sem,
                child: Text(sem),
              );
            }).toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedSemester = val);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _studentIdCtrl,
            decoration: InputDecoration(
              labelText: 'Student ID *',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _studentEmailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'University Email *',
              prefixIcon: const Icon(Icons.email_outlined),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _studentPassCtrl,
            obscureText: _obscureStudentPass,
            decoration: InputDecoration(
              labelText: 'Password (min 8 chars) *',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(_obscureStudentPass
                    ? Icons.visibility_off
                    : Icons.visibility),
                // @button AuthScreen: user tap action
                onPressed: () =>
                    setState(() => _obscureStudentPass = !_obscureStudentPass),
              ),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              // @color AuthScreen: UI color styling
              backgroundColor: VaultColors.terracotta,
              // @color AuthScreen: UI color styling
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            // @button AuthScreen: user tap action
            onPressed: _loading ? null : _handleSendStudentOtp,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        // @color AuthScreen: UI color styling
                        color: Colors.white, strokeWidth: 2))
                : const Text('Send 6-Digit OTP',
                    style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentOtpStep() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.mark_email_unread_outlined,
            // @color AuthScreen: UI color styling
            size: 50, color: VaultColors.terracotta),
        const SizedBox(height: 8),
        Text(
          'Enter the 6-digit code sent to ${_studentEmailCtrl.text.trim()}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _otpController,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            counterText: '',
            hintText: '••••••',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.timer_outlined,
                // @color AuthScreen: UI color styling
                size: 16, color: VaultColors.terracotta),
            const SizedBox(width: 6),
            Text(
              _otpRemainingSeconds > 0
                  ? 'Expires in $_otpRemainingSeconds s'
                  : 'OTP Expired',
              style: TextStyle(
                color: _otpRemainingSeconds > 0
                    // @color AuthScreen: UI color styling
                    ? VaultColors.terracotta
                    // @color AuthScreen: UI color styling
                    : Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            // @color AuthScreen: UI color styling
            backgroundColor: VaultColors.terracotta,
            // @color AuthScreen: UI color styling
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          // @button AuthScreen: user tap action
          onPressed: _loading ? null : _handleVerifyOtpAndRegister,
          child: _loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      // @color AuthScreen: UI color styling
                      color: Colors.white, strokeWidth: 2))
              : const Text('Verify & Register',
                  style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              // @button AuthScreen: user tap action
              onPressed: _loading
                  ? null
                  : () {
                      _otpTimer?.cancel();
                      setState(() {
                        _isOtpStep = false;
                        _errorMsg = null;
                      });
                    },
              child:
                  const Text('← Edit Details', style: TextStyle(fontSize: 12)),
            ),
            TextButton(
              // @button AuthScreen: user tap action
              onPressed: (_otpRemainingSeconds == 0 && !_loading)
                  ? _handleSendStudentOtp
                  : null,
              child: Text(
                _otpRemainingSeconds == 0
                    ? 'Resend Code'
                    : 'Wait ($_otpRemainingSeconds s)',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAdminFormStep() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _adminFirstCtrl,
                  decoration: InputDecoration(
                    labelText: 'First Name *',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _adminLastCtrl,
                  decoration: InputDecoration(
                    labelText: 'Last Name *',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _adminEmailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'Admin Email *',
              prefixIcon: const Icon(Icons.email_outlined),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _adminPassCtrl,
            obscureText: _obscureAdminPass,
            decoration: InputDecoration(
              labelText: 'Password (min 8 chars) *',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(_obscureAdminPass
                    ? Icons.visibility_off
                    : Icons.visibility),
                // @button AuthScreen: user tap action
                onPressed: () =>
                    setState(() => _obscureAdminPass = !_obscureAdminPass),
              ),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              // @color AuthScreen: UI color styling
              backgroundColor: VaultColors.forestGreen,
              // @color AuthScreen: UI color styling
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            // @button AuthScreen: user tap action
            onPressed: _loading ? null : _handleRegisterAdmin,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        // @color AuthScreen: UI color styling
                        color: Colors.white, strokeWidth: 2))
                : const Text('Submit Admin Request',
                    style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// MAIN APP SCAFFOLD WITH FLOATING 4-TAB NAVIGATION
// ============================================================================
// @screen MainAppScaffold: MainAppScaffold widget
class MainAppScaffold extends ConsumerStatefulWidget {
  const MainAppScaffold({super.key});

  @override
  ConsumerState<MainAppScaffold> createState() => _MainAppScaffoldState();
}

class _MainAppScaffoldState extends ConsumerState<MainAppScaffold> {
  int _currentIndex = 0;
  List<dynamic> _resources = <dynamic>[];
  List<dynamic> _allResources = <dynamic>[];
  bool _loadingResources = false;
  String? _fetchError;
  String _activeSearchQuery = '';
  String _activeTypeFilter = 'all';
  String _activeTrustBadge = 'all';
  bool _sortByTrusted = false;

  // Local storage for bookmarked resources and downloads
  final Set<int> _bookmarkedIds = {};
  final Set<int> _downloadedIds = {};
  int _myDownloadsCount = 0;
  int _globalVaultCount = 0;

  // AI Hub, Tutor handoff, and AI Smart Search state
  Map<String, dynamic>? _aiTutorResource;
  int _aiHubInitialTab = 0;
  bool _aiSearchMode = false;
  Map<int, String> _aiSearchReasons = <int, String>{};

  @override
  void initState() {
    super.initState();
    _fetchResources();
    _loadLocalStats();
  }

  Future<void> _loadLocalStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('vault_bookmarks') ?? [];
      _bookmarkedIds
          .addAll(saved.map((e) => int.tryParse(e) ?? 0).where((e) => e != 0));

      final downloaded = prefs.getStringList('vault_downloaded_ids') ?? [];
      _downloadedIds.addAll(
          downloaded.map((e) => int.tryParse(e) ?? 0).where((e) => e != 0));
      _myDownloadsCount = _downloadedIds.isNotEmpty
          ? _downloadedIds.length
          : (prefs.getInt('vault_download_count') ?? 0);
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _toggleBookmark(int resId) async {
    setState(() {
      if (_bookmarkedIds.contains(resId)) {
        _bookmarkedIds.remove(resId);
      } else {
        _bookmarkedIds.add(resId);
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          'vault_bookmarks', _bookmarkedIds.map((e) => e.toString()).toList());
    } catch (_) {}
  }

  List<dynamic> _extractResourceList(dynamic payload) {
    if (payload is Map && payload['results'] is List) {
      return (payload['results'] as List).toList();
    } else if (payload is Map && payload['data'] is List) {
      return (payload['data'] as List).toList();
    } else if (payload is List) {
      return payload.toList();
    }
    return <dynamic>[];
  }

  Future<void> _refreshAllResourcesSnapshot() async {
    try {
      final dio = ref.read(dioProvider);
      // @api MainAppScaffold: backend API request
      final res = await dio.get<dynamic>('resources/');
      if (res.statusCode == 200 && res.data != null) {
        final list = _extractResourceList(res.data);
        final count = (res.data is Map && res.data['count'] is num)
            ? (res.data['count'] as num).toInt()
            : list.length;
        if (mounted) {
          setState(() {
            _allResources = list;
            _globalVaultCount = count;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchResources([String? search, String? type]) async {
    setState(() {
      _loadingResources = true;
      _fetchError = null;
    });
    final bool isUnfiltered = (search == null || search.trim().isEmpty) &&
        (type == null || type == 'all');
    try {
      final dio = ref.read(dioProvider);
      final params = <String, dynamic>{};
      if (search != null && search.trim().isNotEmpty) {
        final query = search.trim();
        if (kAvailableDepartments.contains(query)) {
          params['department'] = query;
        } else {
          params['search'] = query;
        }
      }
      if (type != null && type != 'all') {
        params['resource_type'] = type;
      }
      if (_activeTrustBadge != 'all') {
        params['trust_badge'] = _activeTrustBadge;
      }
      if (_sortByTrusted) {
        params['ordering'] = 'trust_badge';
      }
      // @api MainAppScaffold: backend API request
      final res = await dio.get<dynamic>('resources/', queryParameters: params);
      if (res.statusCode == 200 && res.data != null) {
        _resources = _extractResourceList(res.data);
        final int? serverCount = (res.data is Map && res.data['count'] is num)
            ? (res.data['count'] as num).toInt()
            : null;
        if (isUnfiltered) {
          _allResources = List<dynamic>.from(_resources);
          _globalVaultCount = serverCount ?? _resources.length;
        } else if (_globalVaultCount == 0) {
          _globalVaultCount = serverCount ?? _resources.length;
        }
      }
      if (!isUnfiltered && _allResources.isEmpty) {
        await _refreshAllResourcesSnapshot();
      }
    } on DioException catch (e) {
      _fetchError = extractApiErrorMessage(e.response?.data,
          fallback: 'Unable to load resources. Please try again.');
    } catch (_) {
      _fetchError = 'Unable to connect to the server.';
    }
    if (mounted) setState(() => _loadingResources = false);
  }

  void _openUploadDialog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // @color MainAppScaffold: UI color styling
      backgroundColor: Colors.transparent,
      builder: (ctx) => UploadNoteModal(
        onUploaded: () {
          _refreshAllResourcesSnapshot();
          _fetchResources(_activeSearchQuery, _activeTypeFilter);
        },
      ),
    );
  }

  Future<void> _runAISmartSearch(String query, String type) async {
    setState(() {
      _loadingResources = true;
      _fetchError = null;
      _aiSearchReasons = <int, String>{};
    });
    try {
      if (_allResources.isEmpty) {
        await _refreshAllResourcesSnapshot();
      }
      final searchCtx =
          await ref.read(aiRepositoryProvider).fetchSearchContext();
      final filteredCtx = type == 'all'
          ? searchCtx
          : searchCtx
              .where((item) => item['resource_type']?.toString() == type)
              .toList();
      final matches = await ref.read(vaultAiServiceProvider).semanticSearch(
            query: query,
            catalogItems: filteredCtx.isNotEmpty ? filteredCtx : searchCtx,
          );
      final sortedMatches = List.of(matches)
        ..sort((a, b) => b.score.compareTo(a.score));

      final baseList = _allResources.isNotEmpty ? _allResources : _resources;
      final byId = <int, Map<String, dynamic>>{};
      for (final r in baseList) {
        if (r is Map<String, dynamic>) {
          final id = (r['id'] as num?)?.toInt();
          if (id != null) byId[id] = r;
        }
      }

      final ranked = <dynamic>[];
      final reasons = <int, String>{};
      for (final m in sortedMatches) {
        final item = byId[m.resourceId];
        if (item != null) {
          ranked.add(item);
          if (m.reason.isNotEmpty) {
            reasons[m.resourceId] = m.reason;
          }
        }
      }

      if (mounted && ranked.isNotEmpty) {
        setState(() {
          _resources = ranked;
          _aiSearchReasons = reasons;
          _loadingResources = false;
        });
        return;
      }
    } catch (e, st) {
      formatUserFacingAIError(e, contextTag: 'AISmartSearch', stackTrace: st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'AI Smart Search is currently unavailable (showing keyword results). Please try again later or report to an admin.',
            ),
          ),
        );
      }
    }
    if (mounted) {
      await _fetchResources(query, type);
    }
  }

  void _openDocInspector(Map<String, dynamic> resource) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // @color MainAppScaffold: UI color styling
      backgroundColor: Colors.transparent,
      builder: (ctx) => DocInspectorModal(
        resource: resource,
        isBookmarked: _bookmarkedIds.contains(resource['id']),
        onBookmarkToggle: () => _toggleBookmark(resource['id'] as int),
        onUpdated: () {
          _refreshAllResourcesSnapshot();
          _fetchResources(_activeSearchQuery, _activeTypeFilter);
        },
        onOpenTutor: (res) {
          Navigator.of(ctx).pop();
          setState(() {
            _aiTutorResource = res;
            _aiHubInitialTab = 0;
            _currentIndex = 2;
          });
        },
        onDownloaded: () async {
          final resId = (resource['id'] as num?)?.toInt();
          if (resId != null) {
            _downloadedIds.add(resId);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setStringList(
              'vault_downloaded_ids',
              _downloadedIds.map((e) => e.toString()).toList(),
            );
          }
          setState(() => _myDownloadsCount = _downloadedIds.isNotEmpty
              ? _downloadedIds.length
              : (_myDownloadsCount + 1));
          final prefs = await SharedPreferences.getInstance();
          await prefs.setInt('vault_download_count', _myDownloadsCount);
        },
      ),
    );
  }

  void _navigateToSearchWithFilter(String category) {
    setState(() {
      _currentIndex = 1;
      _activeSearchQuery = category;
      _activeTypeFilter = 'all';
    });
    if (_aiSearchMode && category.trim().isNotEmpty) {
      _runAISmartSearch(category.trim(), 'all');
    } else {
      if (_aiSearchReasons.isNotEmpty) {
        setState(() => _aiSearchReasons = <int, String>{});
      }
      _fetchResources(category, 'all');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final workspaceResources =
        _allResources.isNotEmpty ? _allResources : _resources;

    final pages = [
      // 01 / Student Vault (Home Dashboard)
      VaultHomeScreen(
        resources: _allResources.isNotEmpty ? _allResources : _resources,
        loading: _loadingResources,
        downloadsCount: _myDownloadsCount,
        globalVaultCount: _globalVaultCount,
        onSearchSubmit: (q) => _navigateToSearchWithFilter(q),
        onUploadTap: _openUploadDialog,
        onCategoryTap: (cat) => _navigateToSearchWithFilter(cat),
        onNoteTap: (res) => _openDocInspector(res),
        onProfileTap: () => setState(() => _currentIndex = 4),
        onDownloadsTap: () => setState(() => _currentIndex = 3),
        onGlobalVaultTap: () => _navigateToSearchWithFilter(''),
        onOpenAIHubTap: () => setState(() {
          _aiHubInitialTab = 0;
          _currentIndex = 2;
        }),
        onOpenHelpdeskTap: () => setState(() {
          _aiHubInitialTab = 3;
          _currentIndex = 2;
        }),
      ),
      // 03 / Search Feed (Keyword + AI Smart Search)
      SearchFeedScreen(
        resources: _resources,
        loading: _loadingResources,
        errorMessage: _fetchError,
        initialQuery: _activeSearchQuery,
        initialType: _activeTypeFilter,
        aiSearchMode: _aiSearchMode,
        aiSearchReasons: _aiSearchReasons,
        onAISearchModeChanged: (enabled) {
          setState(() => _aiSearchMode = enabled);
          if (!enabled) {
            if (_aiSearchReasons.isNotEmpty) {
              setState(() => _aiSearchReasons = <int, String>{});
            }
            _fetchResources(_activeSearchQuery, _activeTypeFilter);
          } else if (_activeSearchQuery.trim().isNotEmpty) {
            _runAISmartSearch(_activeSearchQuery.trim(), _activeTypeFilter);
          }
        },
        onFilterChanged: (query, type) {
          _activeSearchQuery = query;
          _activeTypeFilter = type;
          if (_aiSearchMode && query.trim().isNotEmpty) {
            _runAISmartSearch(query.trim(), type);
          } else {
            if (_aiSearchReasons.isNotEmpty) {
              setState(() => _aiSearchReasons = <int, String>{});
            }
            _fetchResources(query, type);
          }
        },
        initialTrustBadge: _activeTrustBadge,
        sortByTrusted: _sortByTrusted,
        onTrustFilterChanged: (badge, sortTrusted) {
          setState(() {
            _activeTrustBadge = badge;
            _sortByTrusted = sortTrusted;
          });
          _fetchResources(_activeSearchQuery, _activeTypeFilter);
        },
        onNoteTap: (res) => _openDocInspector(res),
      ),
      // AI Hub (Course Tutor, Quizzes & Weak Topics, Study Planner, Portal Helpdesk)
      AIHubScreen(
        resources: workspaceResources,
        initialTutorResource: _aiTutorResource,
        initialTab: _aiHubInitialTab,
        isActive: _currentIndex == 2,
      ),
      // 04 / Student Workspace (Stats & Tasks & Admin Hub)
      StudentWorkspaceScreen(
        resources: workspaceResources,
        savedCount: _bookmarkedIds.length,
        downloadedCount: _myDownloadsCount,
        downloadedIds: _downloadedIds,
        onNoteTap: (res) => _openDocInspector(res),
        onRefresh: () {
          _refreshAllResourcesSnapshot();
          _fetchResources(_activeSearchQuery, _activeTypeFilter);
        },
        onFilterByCourse: (code) => _navigateToSearchWithFilter(code),
        onBrowseVault: () => setState(() => _currentIndex = 1),
      ),
      // 05 / My Settings & Customization
      MySettingsScreen(
        onProfileUpdated: () => setState(() {}),
      ),
    ];

    return Scaffold(
      // @color MainAppScaffold: UI color styling
      backgroundColor: isDark ? VaultColors.darkBackground : VaultColors.cream,
      body: SafeArea(
        child: IndexedStack(
          index: _currentIndex,
          children: pages,
        ),
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          // @color MainAppScaffold: UI color styling
          color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              // @color MainAppScaffold: UI color styling
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
          border: Border.all(
            color: isDark
                // @color MainAppScaffold: UI color styling
                ? VaultColors.darkBorder
                // @color MainAppScaffold: UI color styling
                : Colors.black.withValues(alpha: 0.05),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(0, Icons.home_rounded, 'Vault', isDark),
            _buildNavItem(1, Icons.menu_book_rounded, 'Feed', isDark),
            _buildNavItem(2, Icons.auto_awesome_rounded, 'AI Hub', isDark),
            _buildNavItem(3, Icons.analytics_outlined, 'Workspace', isDark),
            _buildNavItem(4, Icons.person_outline_rounded, 'Settings', isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label, bool isDark) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      // @button MainAppScaffold: user tap action
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark
                  // @color MainAppScaffold: UI color styling
                  ? VaultColors.terracotta.withValues(alpha: 0.25)
                  // @color MainAppScaffold: UI color styling
                  : VaultColors.terracottaSoft)
              // @color MainAppScaffold: UI color styling
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected
                  // @color MainAppScaffold: UI color styling
                  ? VaultColors.terracotta
                  : (isDark
                      // @color MainAppScaffold: UI color styling
                      ? Colors.white60
                      // @color MainAppScaffold: UI color styling
                      : VaultColors.charcoal.withValues(alpha: 0.6)),
              size: 22,
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  // @color MainAppScaffold: UI color styling
                  color: VaultColors.terracotta,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 01 / STUDENT VAULT (Home Dashboard)
// ============================================================================
// @screen Dashboard: Main home screen (header, search bar, metrics, department cards, recent notes).
// @api Dashboard: GET /api/resources/ -> loads recent resources
// @nav Dashboard: Tapping a note opens Resource Details; tapping a department filters Search Feed
/// [DASHBOARD / VAULT HOME PAGE] Main home screen: header, search bar, metrics, department cards, and recent notes.
// @screen Dashboard: VaultHomeScreen widget
class VaultHomeScreen extends StatelessWidget {
  final List<dynamic> resources;
  final bool loading;
  final int downloadsCount;
  final int globalVaultCount;
  final ValueChanged<String> onSearchSubmit;
  final VoidCallback onUploadTap;
  final ValueChanged<String> onCategoryTap;
  final ValueChanged<Map<String, dynamic>> onNoteTap;
  final VoidCallback onProfileTap;
  final VoidCallback? onDownloadsTap;
  final VoidCallback? onGlobalVaultTap;
  final VoidCallback? onOpenAIHubTap;
  final VoidCallback? onOpenHelpdeskTap;

  const VaultHomeScreen({
    super.key,
    required this.resources,
    required this.loading,
    required this.downloadsCount,
    this.globalVaultCount = 0,
    required this.onSearchSubmit,
    required this.onUploadTap,
    required this.onCategoryTap,
    required this.onNoteTap,
    required this.onProfileTap,
    this.onDownloadsTap,
    this.onGlobalVaultTap,
    this.onOpenAIHubTap,
    this.onOpenHelpdeskTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayGlobalCount = globalVaultCount > 0
        ? globalVaultCount
        : (resources.isNotEmpty ? resources.length : 0);
    final totalCountStr = '$displayGlobalCount Docs';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Student Vault',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              if (onOpenHelpdeskTap != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: 'Portal Helpdesk Chatbot',
                    child: InkWell(
                      // @button Dashboard: user tap action
                      onTap: onOpenHelpdeskTap,
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: isDark
                              // @color Dashboard: UI color styling
                              ? VaultColors.darkCard
                              // @color Dashboard: UI color styling
                              : VaultColors.softPeach,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                              // @color Dashboard: UI color styling
                              color: VaultColors.terracotta
                                  .withValues(alpha: 0.25)),
                        ),
                        child: const Icon(Icons.support_agent_rounded,
                            // @color Dashboard: UI color styling
                            size: 18, color: VaultColors.terracotta),
                      ),
                    ),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: NotificationsBellButton(),
              ),
              if (onOpenAIHubTap != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Tooltip(
                    message: 'AI Tutor, Quizzes & Study Planner',
                    child: InkWell(
                      // @button Dashboard: user tap action
                      onTap: onOpenAIHubTap,
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          // @color Dashboard: UI color styling
                          color: VaultColors.terracotta,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_awesome_rounded,
                                // @color Dashboard: UI color styling
                                size: 15, color: Colors.white),
                            SizedBox(width: 4),
                            Text('AI Hub',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    // @color Dashboard: UI color styling
                                    color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Consumer(builder: (context, ref, _) {
                final user = ref.watch(userProvider);
                return GestureDetector(
                  // @button Dashboard: user tap action
                  onTap: onProfileTap,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border:
                          // @color Dashboard: UI color styling
                          Border.all(color: VaultColors.terracotta, width: 2),
                    ),
                    child: CircleAvatar(
                      radius: 20,
                      // @color Dashboard: UI color styling
                      backgroundColor: VaultColors.softPeach,
                      child: Text(
                        user.firstName.isNotEmpty
                            ? user.firstName[0].toUpperCase()
                            : 'U',
                        style: const TextStyle(
                            // @color Dashboard: UI color styling
                            color: VaultColors.terracotta,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 18),

          // Search Field Bar
          Container(
            decoration: BoxDecoration(
              // @color Dashboard: UI color styling
              color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: isDark
                      // @color Dashboard: UI color styling
                      ? VaultColors.darkBorder
                      // @color Dashboard: UI color styling
                      : Colors.black.withValues(alpha: 0.07)),
            ),
            child: TextField(
              onSubmitted: onSearchSubmit,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search for notes...',
                hintStyle:
                    // @color Dashboard: UI color styling
                    TextStyle(color: VaultColors.mutedText, fontSize: 14),
                prefixIcon:
                    // @color Dashboard: UI color styling
                    Icon(Icons.search_rounded, color: VaultColors.mutedText),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Metrics Row (My Downloads & Global Vault)
          Row(
            children: [
              // Terracotta Downloads Card
              Expanded(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    // @button Dashboard: user tap action
                    onTap: onDownloadsTap,
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        // @color Dashboard: UI color styling
                        color: VaultColors.terracotta,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color:
                                // @color Dashboard: UI color styling
                                VaultColors.terracotta.withValues(alpha: 0.25),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'My Downloads',
                                style: TextStyle(
                                    // @color Dashboard: UI color styling
                                    color: Colors.white70,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500),
                              ),
                              Icon(Icons.arrow_forward_rounded,
                                  // @color Dashboard: UI color styling
                                  color: Colors.white70, size: 16),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$downloadsCount',
                            style: const TextStyle(
                                // @color Dashboard: UI color styling
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Cream Global Vault Card
              Expanded(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    // @button Dashboard: user tap action
                    onTap: onGlobalVaultTap,
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark
                            // @color Dashboard: UI color styling
                            ? VaultColors.darkCard
                            // @color Dashboard: UI color styling
                            : VaultColors.softPeach,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              // @color Dashboard: UI color styling
                              ? VaultColors.darkBorder
                              // @color Dashboard: UI color styling
                              : Colors.black.withValues(alpha: 0.05),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Global Vault',
                                style: TextStyle(
                                  color: isDark
                                      // @color Dashboard: UI color styling
                                      ? Colors.white70
                                      // @color Dashboard: UI color styling
                                      : VaultColors.charcoal
                                          .withValues(alpha: 0.7),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Icon(Icons.arrow_forward_rounded,
                                  color: isDark
                                      // @color Dashboard: UI color styling
                                      ? Colors.white70
                                      // @color Dashboard: UI color styling
                                      : VaultColors.charcoal
                                          .withValues(alpha: 0.7),
                                  size: 16),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            totalCountStr,
                            style: TextStyle(
                              color:
                                  // @color Dashboard: UI color styling
                                  isDark ? Colors.white : VaultColors.charcoal,
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Upload Note Wide Button/Card
          GestureDetector(
            // @button Dashboard: user tap action
            onTap: onUploadTap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color:
                    // @color Dashboard: UI color styling
                    isDark ? VaultColors.darkCard : VaultColors.terracottaSoft,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  // @color Dashboard: UI color styling
                  color: VaultColors.terracotta.withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
              child: Column(
                children: [
                  const Icon(Icons.file_upload_outlined,
                      // @color Dashboard: UI color styling
                      color: VaultColors.terracotta, size: 28),
                  const SizedBox(height: 6),
                  Text(
                    'Upload Note',
                    style: TextStyle(
                      // @color Dashboard: UI color styling
                      color: isDark ? Colors.white : VaultColors.charcoal,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Academic Departments Section (Computer Science, Artificial Intelligence, IT)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Academic Departments',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.3,
                ),
              ),
              GestureDetector(
                // @button Dashboard: user tap action
                onTap: () => onCategoryTap(''),
                child: const Text(
                  'Explore All',
                  style: TextStyle(
                    // @color Dashboard: UI color styling
                    color: VaultColors.terracotta,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 720;
              final isNarrowMobile = constraints.maxWidth < 420;

              Widget buildDeptLogoBadge({
                required String assetPath,
                required IconData fallbackIcon,
                required Color fallbackColor,
                double size = 52,
              }) {
                return Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    // @color Dashboard: UI color styling
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        // @color Dashboard: UI color styling
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                    border: Border.all(
                      // @color Dashboard: UI color styling
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 1.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14.5),
                    child: Image.asset(
                      assetPath,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: fallbackColor.withValues(alpha: 0.15),
                        child: Icon(fallbackIcon,
                            size: size * 0.5, color: fallbackColor),
                      ),
                    ),
                  ),
                );
              }

              Widget buildCsCard() {
                final logoSize = isNarrowMobile ? 46.0 : 52.0;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    // @button Dashboard: user tap action
                    onTap: () => onCategoryTap('Computer Science'),
                    child: Container(
                      height: isNarrowMobile ? 140 : 165,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            // @color Dashboard: UI color styling
                            ? VaultColors.darkCard
                            // @color Dashboard: UI color styling
                            : VaultColors.lightBlue,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              // @color Dashboard: UI color styling
                              ? VaultColors.darkBorder
                              // @color Dashboard: UI color styling
                              : Colors.blue.withValues(alpha: 0.18),
                        ),
                        boxShadow: [
                          BoxShadow(
                            // @color Dashboard: UI color styling
                            color: Colors.blue.withValues(alpha: 0.08),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 5),
                                decoration: BoxDecoration(
                                  // @color Dashboard: UI color styling
                                  color: Colors.white.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          // @color Dashboard: UI color styling
                                          Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.code_rounded,
                                        // @color Dashboard: UI color styling
                                        size: 15, color: Colors.blueAccent),
                                    SizedBox(width: 4),
                                    Text('Algorithms & Code',
                                        style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            // @color Dashboard: UI color styling
                                            color: Colors.blueGrey)),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              buildDeptLogoBadge(
                                assetPath: 'assets/images/cs_dept_logo.jpg',
                                fallbackIcon: Icons.code_rounded,
                                // @color Dashboard: UI color styling
                                fallbackColor: Colors.blueAccent,
                                size: logoSize,
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            'Computer Science',
                            style: TextStyle(
                              color:
                                  // @color Dashboard: UI color styling
                                  isDark ? Colors.white : VaultColors.charcoal,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Algorithms, Systems & Software',
                            style: TextStyle(
                              // @color Dashboard: UI color styling
                              color: VaultColors.mutedText,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              Widget buildAiCard() {
                final logoSize = isNarrowMobile ? 46.0 : 52.0;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    // @button Dashboard: user tap action
                    onTap: () => onCategoryTap('Artificial Intelligence'),
                    child: Container(
                      height: isNarrowMobile ? 140 : 165,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        // @color Dashboard: UI color styling
                        color: VaultColors.terracotta,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color:
                                // @color Dashboard: UI color styling
                                VaultColors.terracotta.withValues(alpha: 0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 5),
                                decoration: BoxDecoration(
                                  // @color Dashboard: UI color styling
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome_rounded,
                                        // @color Dashboard: UI color styling
                                        size: 14, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text('ML & Neural Systems',
                                        style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            // @color Dashboard: UI color styling
                                            color: Colors.white)),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              buildDeptLogoBadge(
                                assetPath: 'assets/images/ai_dept_logo.jpg',
                                fallbackIcon: Icons.psychology_rounded,
                                // @color Dashboard: UI color styling
                                fallbackColor: VaultColors.terracotta,
                                size: logoSize,
                              ),
                            ],
                          ),
                          const Spacer(),
                          const Text(
                            'Artificial Intelligence',
                            style: TextStyle(
                              // @color Dashboard: UI color styling
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Deep Learning, Agents & Robotics',
                            style: TextStyle(
                              // @color Dashboard: UI color styling
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              Widget buildItCard({required bool fullWidth}) {
                final logoSize = isNarrowMobile ? 46.0 : 52.0;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    // @button Dashboard: user tap action
                    onTap: () => onCategoryTap('IT'),
                    child: Container(
                      height: fullWidth ? 94 : (isNarrowMobile ? 140 : 165),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: isDark
                            // @color Dashboard: UI color styling
                            ? VaultColors.darkCard
                            // @color Dashboard: UI color styling
                            : VaultColors.softPeach,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              // @color Dashboard: UI color styling
                              ? VaultColors.darkBorder
                              // @color Dashboard: UI color styling
                              : Colors.black.withValues(alpha: 0.06),
                        ),
                        boxShadow: [
                          BoxShadow(
                            // @color Dashboard: UI color styling
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: fullWidth
                          ? Row(
                              children: [
                                buildDeptLogoBadge(
                                  assetPath: 'assets/images/it_dept_logo.jpg',
                                  fallbackIcon: Icons.cloud_sync_rounded,
                                  // @color Dashboard: UI color styling
                                  fallbackColor: VaultColors.forestGreen,
                                  size: 54,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            'IT',
                                            style: TextStyle(
                                              color: isDark
                                                  // @color Dashboard: UI color styling
                                                  ? Colors.white
                                                  // @color Dashboard: UI color styling
                                                  : VaultColors.charcoal,
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 2.5),
                                            decoration: BoxDecoration(
                                              // @color Dashboard: UI color styling
                                              color: VaultColors.forestGreen
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                                'Cloud & Networks',
                                                style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.bold,
                                                    color: VaultColors
                                                        .forestGreen)),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      const Text(
                                        'Information Technology',
                                        style: TextStyle(
                                            // @color Dashboard: UI color styling
                                            color: VaultColors.mutedText,
                                            fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    // @color Dashboard: UI color styling
                                    color: VaultColors.forestGreen
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text('Explore',
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                              // @color Dashboard: UI color styling
                                              color: VaultColors.forestGreen)),
                                      SizedBox(width: 4),
                                      Icon(Icons.arrow_forward_rounded,
                                          size: 14,
                                          // @color Dashboard: UI color styling
                                          color: VaultColors.forestGreen),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 5),
                                      decoration: BoxDecoration(
                                        // @color Dashboard: UI color styling
                                        color: VaultColors.forestGreen
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.cloud_sync_rounded,
                                              size: 15,
                                              // @color Dashboard: UI color styling
                                              color: VaultColors.forestGreen),
                                          SizedBox(width: 4),
                                          Text('Cloud & Networks',
                                              style: TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      // @color Dashboard: UI color styling
                                                      VaultColors.forestGreen)),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    buildDeptLogoBadge(
                                      assetPath:
                                          'assets/images/it_dept_logo.jpg',
                                      fallbackIcon: Icons.cloud_sync_rounded,
                                      // @color Dashboard: UI color styling
                                      fallbackColor: VaultColors.forestGreen,
                                      size: logoSize,
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                Text(
                                  'IT',
                                  style: TextStyle(
                                    color: isDark
                                        // @color Dashboard: UI color styling
                                        ? Colors.white
                                        // @color Dashboard: UI color styling
                                        : VaultColors.charcoal,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Information Technology',
                                  style: TextStyle(
                                      // @color Dashboard: UI color styling
                                      color: VaultColors.mutedText,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                    ),
                  ),
                );
              }

              if (isDesktop) {
                return Row(
                  children: [
                    Expanded(child: buildCsCard()),
                    const SizedBox(width: 14),
                    Expanded(child: buildAiCard()),
                    const SizedBox(width: 14),
                    Expanded(child: buildItCard(fullWidth: false)),
                  ],
                );
              } else if (isNarrowMobile) {
                return Column(
                  children: [
                    buildCsCard(),
                    const SizedBox(height: 12),
                    buildAiCard(),
                    const SizedBox(height: 12),
                    buildItCard(fullWidth: true),
                  ],
                );
              } else {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: buildCsCard()),
                        const SizedBox(width: 14),
                        Expanded(child: buildAiCard()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    buildItCard(fullWidth: true),
                  ],
                );
              }
            },
          ),
          const SizedBox(height: 22),

          // Recent Notes & Documents Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent Notes & Papers',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              GestureDetector(
                // @button Dashboard: user tap action
                onTap: () => onCategoryTap(''),
                child: const Text(
                  'View All',
                  style: TextStyle(
                    // @color Dashboard: UI color styling
                    color: VaultColors.terracotta,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (loading)
            const Center(
                child: Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(
                        // @color Dashboard: UI color styling
                        color: VaultColors.terracotta)))
          else if (resources.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                // @color Dashboard: UI color styling
                color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: isDark
                        // @color Dashboard: UI color styling
                        ? VaultColors.darkBorder
                        // @color Dashboard: UI color styling
                        : Colors.black.withValues(alpha: 0.05)),
              ),
              child: const Center(
                child: Text(
                    'No notes published yet. Tap "Upload Note" above to share!',
                    style:
                        // @color Dashboard: UI color styling
                        TextStyle(color: VaultColors.mutedText, fontSize: 13)),
              ),
            )
          else
            ...resources.take(4).map((item) {
              final note = item as Map<String, dynamic>;
              final title = note['title']?.toString() ?? 'Study Note';
              final course = note['course_code']?.toString() ?? 'GEN101';
              final rating =
                  (note['average_rating'] as num?)?.toDouble() ?? 5.0;
              final dls = (note['download_count'] as num?)?.toInt() ?? 0;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  // @color Dashboard: UI color styling
                  color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: isDark
                          // @color Dashboard: UI color styling
                          ? VaultColors.darkBorder
                          // @color Dashboard: UI color styling
                          : Colors.black.withValues(alpha: 0.05)),
                ),
                child: Material(
                  // @color Dashboard: UI color styling
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isDark
                            // @color Dashboard: UI color styling
                            ? VaultColors.darkCardElevated
                            // @color Dashboard: UI color styling
                            : VaultColors.softPeach,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.picture_as_pdf_outlined,
                          // @color Dashboard: UI color styling
                          color: VaultColors.terracotta, size: 22),
                    ),
                    title: Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    subtitle: Row(
                      children: [
                        Text(course,
                            style: const TextStyle(
                                // @color Dashboard: UI color styling
                                color: VaultColors.mutedText,
                                fontSize: 12,
                                fontWeight: FontWeight.w500)),
                        const SizedBox(width: 8),
                        const Icon(Icons.star,
                            // @color Dashboard: UI color styling
                            size: 12, color: VaultColors.amberOrange),
                        const SizedBox(width: 2),
                        Text(rating.toStringAsFixed(1),
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(width: 8),
                        Text('$dls downloads',
                            style: const TextStyle(
                                // @color Dashboard: UI color styling
                                fontSize: 11, color: VaultColors.forestGreen)),
                        const SizedBox(width: 6),
                        _buildTrustBadgeChip(note['trust_badge']?.toString()),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded,
                        // @color Dashboard: UI color styling
                        color: VaultColors.mutedText),
                    // @button Dashboard: user tap action
                    onTap: () => onNoteTap(note),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ============================================================================
// 03 / SEARCH FEED SCREEN (Notes Feed & Filter Chips)
// ============================================================================
// @screen Search Feed: Browse, filter by department/type/trust badge, AI Smart Search, and Note Requests.
// @api Search Feed: GET /api/resources/?search=&resource_type=&trust_badge=&ordering=
// @nav Search Feed: Tapping "Requests" opens Note Requests; tapping a card opens Resource Details
/// [SEARCH FEED PAGE] Browse, filter by department/type/trust badge, AI Smart Search, and Note Requests.
// @screen Search Feed: SearchFeedScreen widget
class SearchFeedScreen extends StatefulWidget {
  final List<dynamic> resources;
  final bool loading;
  final String? errorMessage;
  final String initialQuery;
  final String initialType;
  final bool aiSearchMode;
  final ValueChanged<bool>? onAISearchModeChanged;
  final Map<int, String> aiSearchReasons;
  final void Function(String query, String type) onFilterChanged;
  final String initialTrustBadge;
  final bool sortByTrusted;
  final void Function(String badge, bool sortTrusted)? onTrustFilterChanged;
  final ValueChanged<Map<String, dynamic>> onNoteTap;

  const SearchFeedScreen({
    super.key,
    required this.resources,
    required this.loading,
    this.errorMessage,
    required this.initialQuery,
    required this.initialType,
    this.aiSearchMode = false,
    this.onAISearchModeChanged,
    this.aiSearchReasons = const <int, String>{},
    required this.onFilterChanged,
    this.initialTrustBadge = 'all',
    this.sortByTrusted = false,
    this.onTrustFilterChanged,
    required this.onNoteTap,
  });

  @override
  State<SearchFeedScreen> createState() => _SearchFeedScreenState();
}

class _SearchFeedScreenState extends State<SearchFeedScreen> {
  late TextEditingController _searchCtrl;
  late String _selectedType;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.initialQuery);
    _selectedType = widget.initialType;
  }

  @override
  void didUpdateWidget(covariant SearchFeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery) {
      _searchCtrl.text = widget.initialQuery;
    }
    if (widget.initialType != oldWidget.initialType) {
      _selectedType = widget.initialType;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _applyFilter(String type) {
    setState(() => _selectedType = type);
    widget.onFilterChanged(_searchCtrl.text.trim(), type);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Student Vault',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Consumer(
                    builder: (ctx, ref, _) => OutlinedButton.icon(
                      // @button Search Feed: user tap action
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => _NoteRequestsSheet(
                            dio: ref.read(dioProvider),
                            currentUsername: ref.read(userProvider).username,
                            currentUserId: ref.read(userProvider).id,
                          ),
                        );
                      },
                      icon: const Icon(Icons.campaign_outlined, size: 18),
                      label: const Text('Requests'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Search Bar
              Container(
                decoration: BoxDecoration(
                  // @color Search Feed: UI color styling
                  color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: isDark
                          // @color Search Feed: UI color styling
                          ? VaultColors.darkBorder
                          // @color Search Feed: UI color styling
                          : Colors.black.withValues(alpha: 0.07)),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onSubmitted: (q) =>
                      widget.onFilterChanged(q.trim(), _selectedType),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search by course, code, or topic...',
                    hintStyle: const TextStyle(
                        // @color Search Feed: UI color styling
                        color: VaultColors.mutedText, fontSize: 13),
                    prefixIcon: IconButton(
                      icon: const Icon(Icons.search_rounded,
                          // @color Search Feed: UI color styling
                          color: VaultColors.mutedText),
                      tooltip: 'Search',
                      // @button Search Feed: user tap action
                      onPressed: () => widget.onFilterChanged(
                          _searchCtrl.text.trim(), _selectedType),
                    ),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            tooltip: 'Clear',
                            // @button Search Feed: user tap action
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                              widget.onFilterChanged('', _selectedType);
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              if (widget.onTrustFilterChanged != null) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in const [
                        ('all', 'All'),
                        ('verified', 'Verified'),
                        ('trusted', 'Trusted'),
                        ('disputed', 'Disputed'),
                        ('unverified', 'Unverified'),
                      ]) ...[
                        ChoiceChip(
                          label: Text(entry.$2,
                              style: const TextStyle(fontSize: 11)),
                          selected: widget.initialTrustBadge == entry.$1,
                          onSelected: (selected) {
                            if (selected) {
                              widget.onTrustFilterChanged!(
                                  entry.$1, widget.sortByTrusted);
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                      ],
                      FilterChip(
                        label: const Text('Most trusted',
                            style: TextStyle(fontSize: 11)),
                        selected: widget.sortByTrusted,
                        onSelected: (selected) {
                          widget.onTrustFilterChanged!(
                              widget.initialTrustBadge, selected);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (widget.onAISearchModeChanged != null) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Keyword Search',
                            style: TextStyle(fontSize: 12)),
                        selected: !widget.aiSearchMode,
                        selectedColor:
                            // @color Search Feed: UI color styling
                            VaultColors.terracotta.withValues(alpha: 0.18),
                        onSelected: (selected) {
                          if (selected && widget.aiSearchMode) {
                            widget.onAISearchModeChanged!(false);
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        avatar: Icon(
                          Icons.auto_awesome_rounded,
                          size: 15,
                          color: widget.aiSearchMode
                              // @color Search Feed: UI color styling
                              ? Colors.white
                              // @color Search Feed: UI color styling
                              : VaultColors.terracotta,
                        ),
                        label: Text(
                          'AI Smart Search',
                          style: TextStyle(
                            fontSize: 12,
                            // @color Search Feed: UI color styling
                            color: widget.aiSearchMode ? Colors.white : null,
                            fontWeight: widget.aiSearchMode
                                ? FontWeight.bold
                                : FontWeight.w500,
                          ),
                        ),
                        selected: widget.aiSearchMode,
                        // @color Search Feed: UI color styling
                        selectedColor: VaultColors.terracotta,
                        onSelected: (selected) {
                          if (selected != widget.aiSearchMode) {
                            widget.onAISearchModeChanged!(selected);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Filter Chips (All, Notes, Papers, Quizzes)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('All', 'all', isDark),
                    const SizedBox(width: 8),
                    _buildFilterChip('Notes', 'lecture_note', isDark),
                    const SizedBox(width: 8),
                    _buildFilterChip('Papers', 'past_paper', isDark),
                    const SizedBox(width: 8),
                    _buildFilterChip('Quizzes', 'assignment', isDark),
                    const SizedBox(width: 8),
                    _buildFilterChip('Syllabus', 'syllabus', isDark),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // List of Note Cards
        Expanded(
          child: widget.loading
              ? const Center(
                  child:
                      // @color Search Feed: UI color styling
                      CircularProgressIndicator(color: VaultColors.terracotta))
              : widget.errorMessage != null && widget.resources.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.cloud_off_rounded,
                                size: 56,
                                // @color Search Feed: UI color styling
                                color: Colors.red.withValues(alpha: 0.7)),
                            const SizedBox(height: 12),
                            Text(
                              widget.errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                // @color Search Feed: UI color styling
                                backgroundColor: VaultColors.terracotta,
                                // @color Search Feed: UI color styling
                                foregroundColor: Colors.white,
                              ),
                              // @button Search Feed: user tap action
                              onPressed: () => widget.onFilterChanged(
                                  _searchCtrl.text.trim(), _selectedType),
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : widget.resources.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.search_off_rounded,
                                  size: 60,
                                  // @color Search Feed: UI color styling
                                  color: VaultColors.mutedText
                                      .withValues(alpha: 0.5)),
                              const SizedBox(height: 12),
                              const Text('No study materials found.',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16)),
                              const SizedBox(height: 4),
                              const Text(
                                  'Try adjusting your search terms or category.',
                                  style: TextStyle(
                                      // @color Search Feed: UI color styling
                                      color: VaultColors.mutedText,
                                      fontSize: 13)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          itemCount: widget.resources.length,
                          itemBuilder: (ctx, i) {
                            final item =
                                widget.resources[i] as Map<String, dynamic>;
                            return _buildNoteFeedCard(item, isDark);
                          },
                        ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, String value, bool isDark) {
    final isSelected = _selectedType == value;
    return GestureDetector(
      // @button Search Feed: user tap action
      onTap: () => _applyFilter(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              // @color Search Feed: UI color styling
              ? VaultColors.terracotta
              // @color Search Feed: UI color styling
              : (isDark ? VaultColors.darkCard : VaultColors.softPeach),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                // @color Search Feed: UI color styling
                ? Colors.white
                // @color Search Feed: UI color styling
                : (isDark ? Colors.white70 : VaultColors.charcoal),
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildNoteFeedCard(Map<String, dynamic> item, bool isDark) {
    final resId = (item['id'] as num?)?.toInt();
    final aiReason = resId != null ? widget.aiSearchReasons[resId] : null;
    final title = item['title']?.toString() ?? 'Study Notes';
    final courseCode = item['course_code']?.toString() ??
        item['subject_code']?.toString() ??
        'CS101';
    final uploaderName = item['uploader_name']?.toString() ??
        item['uploader_username']?.toString() ??
        'Student';
    final rating = (item['average_rating'] as num?)?.toDouble() ?? 5.0;
    final downloadCount = (item['download_count'] as num?)?.toInt() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        // @color Search Feed: UI color styling
        color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark
                // @color Search Feed: UI color styling
                ? VaultColors.darkBorder
                // @color Search Feed: UI color styling
                : Colors.black.withValues(alpha: 0.06)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        // @button Search Feed: user tap action
        onTap: () => widget.onNoteTap(item),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Document Thumbnail Illustration
              Container(
                width: 58,
                height: 72,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isDark
                      // @color Search Feed: UI color styling
                      ? VaultColors.darkCardElevated
                      // @color Search Feed: UI color styling
                      : VaultColors.softPeach,
                  borderRadius: BorderRadius.circular(12),
                  border:
                      // @color Search Feed: UI color styling
                      Border.all(color: Colors.black.withValues(alpha: 0.05)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                        height: 4,
                        width: 28,
                        // @color Search Feed: UI color styling
                        color: VaultColors.terracotta.withValues(alpha: 0.6)),
                    const SizedBox(height: 4),
                    Container(
                        height: 2,
                        width: 40,
                        // @color Search Feed: UI color styling
                        color: VaultColors.mutedText.withValues(alpha: 0.4)),
                    const SizedBox(height: 3),
                    Container(
                        height: 2,
                        width: 34,
                        // @color Search Feed: UI color styling
                        color: VaultColors.mutedText.withValues(alpha: 0.4)),
                    const SizedBox(height: 3),
                    Container(
                        height: 2,
                        width: 38,
                        // @color Search Feed: UI color styling
                        color: VaultColors.mutedText.withValues(alpha: 0.4)),
                    const Spacer(),
                    const Icon(Icons.picture_as_pdf,
                        // @color Search Feed: UI color styling
                        size: 14, color: VaultColors.terracotta),
                  ],
                ),
              ),
              const SizedBox(width: 14),

              // Title, Course Code, Rating & Download
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.more_vert,
                            // @color Search Feed: UI color styling
                            size: 18, color: VaultColors.mutedText),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          courseCode,
                          style: const TextStyle(
                              // @color Search Feed: UI color styling
                              color: VaultColors.mutedText,
                              fontSize: 13,
                              fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(width: 6),
                        const Text('•',
                            style: TextStyle(
                                // @color Search Feed: UI color styling
                                color: VaultColors.mutedText, fontSize: 12)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'by @$uploaderName',
                            style: const TextStyle(
                                // @color Search Feed: UI color styling
                                color: VaultColors.mutedText,
                                fontSize: 12,
                                fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.star,
                            // @color Search Feed: UI color styling
                            size: 14, color: VaultColors.amberOrange),
                        const SizedBox(width: 4),
                        Text(
                          rating.toStringAsFixed(1),
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.arrow_downward_rounded,
                            // @color Search Feed: UI color styling
                            size: 14, color: VaultColors.forestGreen),
                        const SizedBox(width: 3),
                        Text(
                          '$downloadCount Downloads',
                          style: const TextStyle(
                              fontSize: 12,
                              // @color Search Feed: UI color styling
                              color: VaultColors.forestGreen,
                              fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(width: 8),
                        _buildTrustBadgeChip(item['trust_badge']?.toString()),
                      ],
                    ),
                    if (aiReason != null && aiReason.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color:
                              // @color Search Feed: UI color styling
                              VaultColors.forestGreen.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_awesome_rounded,
                                // @color Search Feed: UI color styling
                                size: 12, color: VaultColors.forestGreen),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                aiReason,
                                style: const TextStyle(
                                  fontSize: 11,
                                  // @color Search Feed: UI color styling
                                  color: VaultColors.forestGreen,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Tap to open details',
                          style: TextStyle(
                              // @color Search Feed: UI color styling
                              color: VaultColors.mutedText,
                              fontSize: 11,
                              fontWeight: FontWeight.w500),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color:
                                // @color Search Feed: UI color styling
                                VaultColors.terracotta.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.visibility_outlined,
                                  // @color Search Feed: UI color styling
                                  size: 13, color: VaultColors.terracotta),
                              SizedBox(width: 4),
                              Text(
                                'View',
                                style: TextStyle(
                                  // @color Search Feed: UI color styling
                                  color: VaultColors.terracotta,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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

// ============================================================================
// 04 / STUDENT WORKSPACE (Stats, Course Tasks & Admin Hub)
// ============================================================================
// @screen Admin Panel: Student study tasks, downloaded notes, and Admin Hub moderation/reports.
// @nav Admin Panel: Admins can open Admin AI Panel, Weak-Topic Report, and moderation actions
/// [WORKSPACE / ADMIN HUB PAGE] Student study tasks, downloaded notes, and Admin Hub moderation/reports.
// @screen StudentWorkspaceScreen: StudentWorkspaceScreen widget
class StudentWorkspaceScreen extends ConsumerStatefulWidget {
  final List<dynamic> resources;
  final int savedCount;
  final int downloadedCount;
  final Set<int> downloadedIds;
  final ValueChanged<Map<String, dynamic>> onNoteTap;
  final VoidCallback onRefresh;
  final ValueChanged<String>? onFilterByCourse;
  final VoidCallback? onBrowseVault;

  const StudentWorkspaceScreen({
    super.key,
    required this.resources,
    required this.savedCount,
    this.downloadedCount = 0,
    this.downloadedIds = const {},
    required this.onNoteTap,
    required this.onRefresh,
    this.onFilterByCourse,
    this.onBrowseVault,
  });

  @override
  ConsumerState<StudentWorkspaceScreen> createState() =>
      _StudentWorkspaceScreenState();
}

class _StudentWorkspaceScreenState
    extends ConsumerState<StudentWorkspaceScreen> {
  List<dynamic> _pendingAdmins = [];
  bool _loadingAdmins = false;
  List<dynamic> _reports = [];
  bool _loadingReports = false;

  // Custom Study Tasks
  List<Map<String, dynamic>> _studyTasks = [];

  @override
  void initState() {
    super.initState();
    _loadTaskStates();
    _fetchPendingAdmins();
    _fetchReports();
  }

  Future<void> _loadTaskStates() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('vault_custom_study_tasks');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        if (mounted) {
          setState(() {
            // Remove any legacy starter tasks so workspace is purely user-driven
            _studyTasks = decoded
                .map((e) => Map<String, dynamic>.from(e as Map))
                .where((t) =>
                    t['id'] != 'task_starter_1' && t['id'] != 'task_starter_2')
                .toList();
          });
          return;
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _studyTasks = [];
      });
    }
  }

  Future<void> _persistStudyTasks() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('vault_custom_study_tasks', jsonEncode(_studyTasks));
  }

  void _toggleTaskWorking(String id, bool? val) {
    final isWorking = val ?? false;
    setState(() {
      final idx = _studyTasks.indexWhere((t) => t['id'] == id);
      if (idx != -1) {
        _studyTasks[idx]['is_working'] = isWorking;
      }
    });
    _persistStudyTasks();
  }

  void _completeTask(String id) {
    String completedTitle = '';
    setState(() {
      final idx = _studyTasks.indexWhere((t) => t['id'] == id);
      if (idx != -1) {
        _studyTasks[idx]['is_completed'] = true;
        _studyTasks[idx]['is_working'] = true;
        _studyTasks[idx]['completed_at'] = DateTime.now().toIso8601String();
        completedTitle = _studyTasks[idx]['title']?.toString() ?? 'Task';
      }
    });
    _persistStudyTasks();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Task "$completedTitle" completed and moved to Tasks History!'),
          // @color StudentWorkspaceScreen: UI color styling
          backgroundColor: VaultColors.forestGreen,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _deleteTask(String id) {
    setState(() {
      _studyTasks.removeWhere((t) => t['id'] == id);
    });
    _persistStudyTasks();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Study task deleted.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _showCreateTaskDialog(BuildContext context, bool isDark) async {
    // 1. Gather all notes created by users from the feed (widget.resources)
    final List<Map<String, dynamic>> allNotes = [];
    for (final item in widget.resources) {
      if (item is Map) {
        allNotes.add(Map<String, dynamic>.from(item));
      }
    }

    // 2. If widget.resources has not yet loaded into state, fetch all feed notes directly via API
    if (allNotes.isEmpty) {
      try {
        final dio = ref.read(dioProvider);
        // @api StudentWorkspaceScreen: backend API request
        final res = await dio.get<dynamic>('resources/');
        if (res.statusCode == 200 && res.data != null) {
          List<dynamic> fetched = [];
          if (res.data is Map && res.data['results'] is List) {
            fetched = res.data['results'] as List;
          } else if (res.data is Map && res.data['data'] is List) {
            fetched = res.data['data'] as List;
          } else if (res.data is List) {
            fetched = res.data as List;
          }
          for (final item in fetched) {
            if (item is Map) {
              allNotes.add(Map<String, dynamic>.from(item));
            }
          }
        }
      } catch (_) {}
    }

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dlgContext) => _CreateStudyTaskDialog(
        isDark: isDark,
        allNotes: allNotes,
        onCreateTask: (taskTitle, chosenNote) {
          final noteTitle = chosenNote['title']?.toString() ?? 'Feed Note';
          final courseCode = chosenNote['course_code']?.toString() ??
              chosenNote['subject_code']?.toString() ??
              'GEN101';
          final noteId = (chosenNote['id'] as num?)?.toInt();

          final newTask = {
            'id': 'task_${DateTime.now().millisecondsSinceEpoch}',
            'title': taskTitle,
            'note_id': noteId,
            'note_title': noteTitle,
            'course_code': courseCode,
            'is_working': false,
            'is_completed': false,
            'created_at': DateTime.now().toIso8601String(),
          };

          setState(() {
            _studyTasks.insert(0, newTask);
          });
          _persistStudyTasks();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Created task "$taskTitle"')),
            );
          }
        },
      ),
    );
  }

  Future<void> _fetchPendingAdmins() async {
    final user = ref.read(userProvider);
    if (!user.isAdmin) return;

    setState(() => _loadingAdmins = true);
    try {
      final dio = ref.read(dioProvider);
      // @api StudentWorkspaceScreen: backend API request
      final res = await dio.get<dynamic>('auth/pending-admins/');
      if (res.statusCode == 200 && res.data != null) {
        final data = res.data is Map
            ? res.data as Map<String, dynamic>
            : <String, dynamic>{};
        _pendingAdmins = (data['data'] as List? ?? []).toList();
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingAdmins = false);
  }

  Future<void> _fetchReports() async {
    final user = ref.read(userProvider);
    if (!user.isAdmin) return;

    setState(() => _loadingReports = true);
    try {
      final dio = ref.read(dioProvider);
      dynamic res;
      try {
        // @api StudentWorkspaceScreen: backend API request
        res = await dio.get<dynamic>('admin/reports/');
      } catch (_) {
        // @api StudentWorkspaceScreen: backend API request
        res = await dio.get<dynamic>('reports/');
      }
      if (res != null && res.statusCode == 200 && res.data != null) {
        final data = res.data is Map
            ? res.data as Map<String, dynamic>
            : <String, dynamic>{};
        _reports = (data['results'] as List? ??
                data['data'] as List? ??
                (res.data is List ? res.data as List : []))
            .toList();
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingReports = false);
  }

  Future<void> _handleApproveAdmin(int adminId, String action) async {
    try {
      final dio = ref.read(dioProvider);
      // @api StudentWorkspaceScreen: backend API request
      final res = await dio.post<dynamic>('auth/approve-admin/$adminId/',
          data: {'action': action});
      if (res.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    res.data?['message']?.toString() ?? 'Action completed.')),
          );
        }
        _fetchPendingAdmins();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Approval failed: $e')),
        );
      }
    }
  }

  Future<void> _handleDismissReport(int reportId) async {
    try {
      final dio = ref.read(dioProvider);
      // @api StudentWorkspaceScreen: backend API request
      await dio.post<dynamic>('reports/$reportId/dismiss/');
      widget.onRefresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Report dismissed.'),
              // @color StudentWorkspaceScreen: UI color styling
              backgroundColor: VaultColors.mutedText),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          // @color StudentWorkspaceScreen: UI color styling
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _handleAskOwnerToFix(int reportId) async {
    try {
      final dio = ref.read(dioProvider);
      // @api StudentWorkspaceScreen: backend API request
      await dio.post<dynamic>('reports/$reportId/ask-owner-to-fix/', data: {
        'admin_notes':
            'Please review and fix the reported issue on this resource.',
      });
      widget.onRefresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report marked as reviewed with owner fix note.'),
            // @color StudentWorkspaceScreen: UI color styling
            backgroundColor: VaultColors.terracotta,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          // @color StudentWorkspaceScreen: UI color styling
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _handleRemoveReportedResource(
      int reportId, int? resourceId) async {
    try {
      final dio = ref.read(dioProvider);
      // @api StudentWorkspaceScreen: backend API request
      await dio.post<dynamic>('reports/$reportId/resolve/');
      if (resourceId != null) {
        // @api StudentWorkspaceScreen: backend API request
        await dio.delete<dynamic>('resources/$resourceId/');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Report resolved and resource removed.'),
              // @color StudentWorkspaceScreen: UI color styling
              backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error removing resource: $e'),
              // @color StudentWorkspaceScreen: UI color styling
              backgroundColor: Colors.red),
        );
      }
    } finally {
      widget.onRefresh();
    }
  }

  Future<void> _handleResolveReport(int reportId) async {
    try {
      final dio = ref.read(dioProvider);
      try {
        // @api StudentWorkspaceScreen: backend API request
        await dio.post<dynamic>('admin/reports/$reportId/resolve/');
      } catch (_) {
        // @api StudentWorkspaceScreen: backend API request
        await dio.post<dynamic>('reports/$reportId/resolve/');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report marked as resolved.')),
        );
      }
      _fetchReports();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error resolving report: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = ref.watch(userProvider);

    // Calculate user's uploads
    final myUploads =
        widget.resources.where((r) => r['uploader'] == currentUser.id).length;

    // Calculate user's downloaded notes
    final downloadedNotes = widget.resources.where((r) {
      final id = (r['id'] as num?)?.toInt();
      return id != null && widget.downloadedIds.contains(id);
    }).toList();

    final activeTasks =
        _studyTasks.where((t) => t['is_completed'] != true).toList();
    final completedTasks =
        _studyTasks.where((t) => t['is_completed'] == true).toList();

    final totalStats = myUploads + widget.downloadedCount + widget.savedCount;
    final uploadProgress =
        totalStats > 0 ? (myUploads / totalStats).clamp(0.0, 1.0) : 0.0;
    final downloadProgress = totalStats > 0
        ? (widget.downloadedCount / totalStats).clamp(0.0, 1.0)
        : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Header Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Workspace',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Personal Study Stats',
                    style:
                        // @color StudentWorkspaceScreen: UI color styling
                        TextStyle(color: VaultColors.mutedText, fontSize: 13),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded, size: 24),
                // @button StudentWorkspaceScreen: user tap action
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('All study notifications caught up!')),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Study Progress Donut Chart Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              // @color StudentWorkspaceScreen: UI color styling
              color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                  color: isDark
                      // @color StudentWorkspaceScreen: UI color styling
                      ? VaultColors.darkBorder
                      // @color StudentWorkspaceScreen: UI color styling
                      : Colors.black.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                // Custom Donut Progress
                SizedBox(
                  width: 80,
                  height: 80,
                  child: CustomPaint(
                    painter: DonutProgressPainter(
                      terracottaProgress: uploadProgress,
                      greenProgress: downloadProgress,
                    ),
                    child: const Center(
                      child: Icon(Icons.bar_chart_rounded,
                          // @color StudentWorkspaceScreen: UI color styling
                          size: 28, color: VaultColors.terracotta),
                    ),
                  ),
                ),
                const SizedBox(width: 20),

                // Metrics (Uploads, Downloads, Saved)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Study Progress',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildStatColumn('$myUploads', 'Uploads'),
                          _buildStatColumn(
                              '${widget.downloadedCount}', 'Downloads'),
                          _buildStatColumn('${widget.savedCount}', 'Saved'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.download_done_rounded,
                      // @color StudentWorkspaceScreen: UI color styling
                      color: VaultColors.forestGreen, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'My Downloaded Notes',
                    style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (downloadedNotes.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    // @color StudentWorkspaceScreen: UI color styling
                    color: VaultColors.forestGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${downloadedNotes.length} offline',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        // @color StudentWorkspaceScreen: UI color styling
                        color: VaultColors.forestGreen),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          if (downloadedNotes.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                // @color StudentWorkspaceScreen: UI color styling
                color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: isDark
                        // @color StudentWorkspaceScreen: UI color styling
                        ? VaultColors.darkBorder
                        // @color StudentWorkspaceScreen: UI color styling
                        : Colors.black.withValues(alpha: 0.06)),
              ),
              child: Column(
                children: [
                  Icon(Icons.file_download_outlined,
                      size: 38,
                      // @color StudentWorkspaceScreen: UI color styling
                      color: VaultColors.mutedText.withValues(alpha: 0.7)),
                  const SizedBox(height: 8),
                  const Text(
                    'No downloaded notes yet',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Lecture notes, past papers, and study guides you download from the vault will appear here for quick offline access.',
                    textAlign: TextAlign.center,
                    style:
                        // @color StudentWorkspaceScreen: UI color styling
                        TextStyle(color: VaultColors.mutedText, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      // @color StudentWorkspaceScreen: UI color styling
                      foregroundColor: VaultColors.terracotta,
                      // @color StudentWorkspaceScreen: UI color styling
                      side: const BorderSide(color: VaultColors.terracotta),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                    ),
                    icon: const Icon(Icons.search_rounded, size: 16),
                    label: const Text('Browse Notes in Vault',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    // @button StudentWorkspaceScreen: user tap action
                    onPressed: () => widget.onBrowseVault != null
                        ? widget.onBrowseVault!()
                        : widget.onFilterByCourse?.call(''),
                  ),
                ],
              ),
            )
          else
            ...downloadedNotes.map((note) =>
                _buildDownloadedNoteCard(note as Map<String, dynamic>, isDark)),
          const SizedBox(height: 22),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.checklist_rounded,
                      // @color StudentWorkspaceScreen: UI color styling
                      color: VaultColors.terracotta, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Course Study Tasks',
                    style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  // @color StudentWorkspaceScreen: UI color styling
                  backgroundColor: VaultColors.terracotta,
                  // @color StudentWorkspaceScreen: UI color styling
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                // @button StudentWorkspaceScreen: user tap action
                onPressed: () => _showCreateTaskDialog(context, isDark),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('New Task',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (activeTasks.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                // @color StudentWorkspaceScreen: UI color styling
                color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: isDark
                        // @color StudentWorkspaceScreen: UI color styling
                        ? VaultColors.darkBorder
                        // @color StudentWorkspaceScreen: UI color styling
                        : Colors.black.withValues(alpha: 0.06)),
              ),
              child: Row(
                children: [
                  Icon(Icons.assignment_outlined,
                      // @color StudentWorkspaceScreen: UI color styling
                      color: VaultColors.mutedText.withValues(alpha: 0.6),
                      size: 28),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'No active study tasks. Tap "+ New Task" to plan your next study session!',
                      style:
                          // @color StudentWorkspaceScreen: UI color styling
                          TextStyle(color: VaultColors.mutedText, fontSize: 13),
                    ),
                  ),
                ],
              ),
            )
          else
            ...activeTasks.map((task) => _buildTaskCard(task, isDark)),
          const SizedBox(height: 22),

          Row(
            children: [
              const Icon(Icons.history_rounded,
                  // @color StudentWorkspaceScreen: UI color styling
                  color: VaultColors.forestGreen, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Tasks History',
                style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 18,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  // @color StudentWorkspaceScreen: UI color styling
                  color: VaultColors.forestGreen.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${completedTasks.length}',
                  style: const TextStyle(
                      // @color StudentWorkspaceScreen: UI color styling
                      color: VaultColors.forestGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (completedTasks.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                // @color StudentWorkspaceScreen: UI color styling
                color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: isDark
                        // @color StudentWorkspaceScreen: UI color styling
                        ? VaultColors.darkBorder
                        // @color StudentWorkspaceScreen: UI color styling
                        : Colors.black.withValues(alpha: 0.06)),
              ),
              child: const Text('Completed study tasks will appear here.',
                  // @color StudentWorkspaceScreen: UI color styling
                  style: TextStyle(color: VaultColors.mutedText, fontSize: 13)),
            )
          else
            ...completedTasks.map((task) => _buildTaskCard(task, isDark)),
          const SizedBox(height: 20),

          // ADMIN HUB: Pending Admin Approval Requests & Reported Resources (Only visible to Approved Admins)
          if (currentUser.isAdmin) ...[
            Row(
              children: [
                const Icon(Icons.security_rounded,
                    // @color StudentWorkspaceScreen: UI color styling
                    color: VaultColors.terracotta, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Pending Admin Approvals',
                  style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 18,
                      fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  tooltip: 'Refresh Admin Hub',
                  // @button StudentWorkspaceScreen: user tap action
                  onPressed: () {
                    _fetchPendingAdmins();
                    _fetchReports();
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loadingAdmins)
              const Center(
                  child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator()))
            else if (_pendingAdmins.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  // @color StudentWorkspaceScreen: UI color styling
                  color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text('No pending admin requests at this time.',
                    // @color StudentWorkspaceScreen: UI color styling
                    style: TextStyle(color: VaultColors.mutedText)),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _pendingAdmins.length,
                itemBuilder: (ctx, idx) {
                  final adm = _pendingAdmins[idx] as Map<String, dynamic>;
                  final name =
                      '${adm['first_name'] ?? ''} ${adm['last_name'] ?? ''}'
                          .trim();
                  final email = adm['email']?.toString() ?? '';
                  final username = adm['username']?.toString() ?? '';
                  final int admId = (adm['id'] as num).toInt();

                  return Card(
                    color:
                        // @color StudentWorkspaceScreen: UI color styling
                        isDark ? VaultColors.darkCard : VaultColors.creamCard,
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const CircleAvatar(
                        // @color StudentWorkspaceScreen: UI color styling
                        backgroundColor: VaultColors.terracotta,
                        // @color StudentWorkspaceScreen: UI color styling
                        foregroundColor: Colors.white,
                        child: Icon(Icons.person_add, size: 20),
                      ),
                      title: Text(name.isNotEmpty ? name : username,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Email: $email\nUsername: $username',
                          style: const TextStyle(fontSize: 12)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                // @color StudentWorkspaceScreen: UI color styling
                                backgroundColor: VaultColors.forestGreen,
                                // @color StudentWorkspaceScreen: UI color styling
                                foregroundColor: Colors.white),
                            // @button StudentWorkspaceScreen: user tap action
                            onPressed: () =>
                                _handleApproveAdmin(admId, 'approve'),
                            child: const Text('Approve'),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                                // @color StudentWorkspaceScreen: UI color styling
                                foregroundColor: Colors.red),
                            // @button StudentWorkspaceScreen: user tap action
                            onPressed: () =>
                                _handleApproveAdmin(admId, 'reject'),
                            child: const Text('Reject'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 20),

            // Reported Documents Moderation
            const Row(
              children: [
                Icon(Icons.flag_rounded,
                    // @color StudentWorkspaceScreen: UI color styling
                    color: VaultColors.terracotta, size: 20),
                SizedBox(width: 8),
                Text(
                  'Resource Reports Moderation',
                  style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 18,
                      fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loadingReports)
              const Center(
                  child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator()))
            else if (_reports.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  // @color StudentWorkspaceScreen: UI color styling
                  color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text('No active resource flags or reports.',
                    // @color StudentWorkspaceScreen: UI color styling
                    style: TextStyle(color: VaultColors.mutedText)),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _reports.length,
                itemBuilder: (ctx, idx) {
                  final rep = _reports[idx] as Map<String, dynamic>;
                  final reportId = (rep['id'] as num?)?.toInt() ?? 0;
                  final reason = rep['reason']?.toString() ?? 'Flagged item';
                  final details = rep['details']?.toString() ?? '';
                  final isResolved = rep['is_resolved'] == true;

                  return Card(
                    color:
                        // @color StudentWorkspaceScreen: UI color styling
                        isDark ? VaultColors.darkCard : VaultColors.creamCard,
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: Icon(
                        isResolved
                            ? Icons.check_circle_outline
                            : Icons.report_problem_outlined,
                        color: isResolved
                            // @color StudentWorkspaceScreen: UI color styling
                            ? VaultColors.forestGreen
                            // @color StudentWorkspaceScreen: UI color styling
                            : Colors.orange,
                        size: 24,
                      ),
                      title: Text('Reason: $reason',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        details.isNotEmpty
                            ? details
                            : (isResolved
                                ? 'Status: Resolved'
                                : 'Status: Pending Review'),
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: isResolved
                          ? Chip(
                              label: Text(
                                (rep['status']?.toString() ?? 'resolved') ==
                                        'dismissed'
                                    ? 'Dismissed'
                                    : 'Resolved',
                                style: const TextStyle(
                                    fontSize: 10,
                                    // @color StudentWorkspaceScreen: UI color styling
                                    color: VaultColors.forestGreen),
                              ),
                              // @color StudentWorkspaceScreen: UI color styling
                              backgroundColor: VaultColors.softPeach,
                            )
                          : PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert, size: 20),
                              onSelected: (val) {
                                final resId =
                                    (rep['resource'] as num?)?.toInt();
                                if (val == 'resolve') {
                                  _handleResolveReport(reportId);
                                } else if (val == 'dismiss') {
                                  _handleDismissReport(reportId);
                                } else if (val == 'ask_owner') {
                                  _handleAskOwnerToFix(reportId);
                                } else if (val == 'remove') {
                                  _handleRemoveReportedResource(
                                      reportId, resId);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                    value: 'resolve', child: Text('Resolve')),
                                PopupMenuItem(
                                    value: 'dismiss', child: Text('Dismiss')),
                                PopupMenuItem(
                                    value: 'ask_owner',
                                    child: Text('Ask owner to fix')),
                                PopupMenuItem(
                                    value: 'remove',
                                    child: Text('Remove resource',
                                        // @color StudentWorkspaceScreen: UI color styling
                                        style: TextStyle(color: Colors.red))),
                              ],
                            ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 16),
            AdminAIPanel(onCatalogUpdated: widget.onRefresh),
          ],
        ],
      ),
    );
  }

  Widget _buildDownloadedNoteCard(Map<String, dynamic> note, bool isDark) {
    final title = note['title']?.toString() ?? 'Study Note';
    final courseCode = note['course_code']?.toString() ??
        note['subject_code']?.toString() ??
        'GEN101';
    final type =
        note['resource_type']?.toString().replaceAll('_', ' ').toUpperCase() ??
            'NOTE';
    final fileName = note['file']?.toString().split('/').last ?? 'Document.pdf';
    final ext = (fileName.contains('.') ? fileName.split('.').last : 'pdf')
        .toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        // @color StudentWorkspaceScreen: UI color styling
        color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: isDark
                // @color StudentWorkspaceScreen: UI color styling
                ? VaultColors.darkBorder
                // @color StudentWorkspaceScreen: UI color styling
                : Colors.black.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              // @color StudentWorkspaceScreen: UI color styling
              color: VaultColors.terracotta.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              ext,
              style: const TextStyle(
                  // @color StudentWorkspaceScreen: UI color styling
                  color: VaultColors.terracotta,
                  fontWeight: FontWeight.bold,
                  fontSize: 11),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '$courseCode • $type',
                  style: const TextStyle(
                      // @color StudentWorkspaceScreen: UI color styling
                      color: VaultColors.mutedText,
                      fontSize: 12,
                      fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              // @color StudentWorkspaceScreen: UI color styling
              backgroundColor: VaultColors.forestGreen,
              // @color StudentWorkspaceScreen: UI color styling
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.visibility_outlined, size: 14),
            label: const Text('Open',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            // @button StudentWorkspaceScreen: user tap action
            onPressed: () => widget.onNoteTap(note),
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String val, String label) {
    return Column(
      children: [
        Text(val,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label,
            // @color StudentWorkspaceScreen: UI color styling
            style: const TextStyle(fontSize: 11, color: VaultColors.mutedText)),
      ],
    );
  }

  void _showTaskAIHelpDialog(String title, String code, String noteTitle) {
    final promptCtrl = TextEditingController(
      text:
          'Help me with my study task: "$title"${code.isNotEmpty ? ' for $code' : ''}${noteTitle.isNotEmpty ? ' (Note: $noteTitle)' : ''}. Give me a clear step-by-step plan.',
    );
    String? aiReply;
    bool loading = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              // @color StudentWorkspaceScreen: UI color styling
              Icon(Icons.auto_awesome, color: VaultColors.terracotta),
              SizedBox(width: 8),
              Expanded(child: Text('AI Task Helper')),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: promptCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'What do you need help with?',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (loading)
                    const LinearProgressIndicator(
                        // @color StudentWorkspaceScreen: UI color styling
                        color: VaultColors.terracotta),
                  if (aiReply != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        // @color StudentWorkspaceScreen: UI color styling
                        color: VaultColors.terracotta.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SelectableText(aiReply!,
                          style: const TextStyle(fontSize: 13.5, height: 1.4)),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                // @button StudentWorkspaceScreen: user tap action
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                  // @color StudentWorkspaceScreen: UI color styling
                  backgroundColor: VaultColors.terracotta,
                  // @color StudentWorkspaceScreen: UI color styling
                  foregroundColor: Colors.white),
              // @button StudentWorkspaceScreen: user tap action
              onPressed: loading
                  ? null
                  : () async {
                      final q = promptCtrl.text.trim();
                      if (q.isEmpty) return;
                      setDialogState(() => loading = true);
                      try {
                        final ai = ref.read(vaultAiServiceProvider);
                        final res = await ai.askGroundedTutor(
                          courseCode: code.isNotEmpty ? code : 'General',
                          documentTitle:
                              noteTitle.isNotEmpty ? noteTitle : title,
                          groundedContext: '',
                          history: const <ChatTurn>[],
                          question: q,
                          language: StudyLanguage.english,
                        );
                        setDialogState(() {
                          aiReply = res;
                          loading = false;
                        });
                      } catch (e) {
                        setDialogState(() {
                          aiReply = 'Error: $e';
                          loading = false;
                        });
                      }
                    },
              icon: const Icon(Icons.send_rounded, size: 16),
              label: const Text('Get AI Help'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskCard(Map<String, dynamic> task, bool isDark) {
    final id = task['id']?.toString() ?? '';
    final title = task['title']?.toString() ?? 'Study Task';
    final code = task['course_code']?.toString() ?? '';
    final noteTitle = task['note_title']?.toString() ?? '';
    final isWorking = task['is_working'] == true;
    final isCompleted = task['is_completed'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // @color StudentWorkspaceScreen: UI color styling
        color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCompleted
              // @color StudentWorkspaceScreen: UI color styling
              ? VaultColors.forestGreen.withValues(alpha: 0.35)
              : (isDark
                  // @color StudentWorkspaceScreen: UI color styling
                  ? VaultColors.darkBorder
                  // @color StudentWorkspaceScreen: UI color styling
                  : Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              decoration: isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (isCompleted) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              // @color StudentWorkspaceScreen: UI color styling
                              color: VaultColors.forestGreen
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Done',
                              style: TextStyle(
                                // @color StudentWorkspaceScreen: UI color styling
                                color: VaultColors.forestGreen,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      code.isNotEmpty &&
                              noteTitle.isNotEmpty &&
                              noteTitle != title
                          ? '$code • $noteTitle'
                          : (code.isNotEmpty ? code : noteTitle),
                      style: const TextStyle(
                          // @color StudentWorkspaceScreen: UI color styling
                          color: VaultColors.mutedText, fontSize: 13),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert,
                    // @color StudentWorkspaceScreen: UI color styling
                    size: 20, color: VaultColors.mutedText),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                onSelected: (val) {
                  if (val == 'ai_help') {
                    _showTaskAIHelpDialog(title, code, noteTitle);
                  } else if (val == 'complete') {
                    _completeTask(id);
                  } else if (val == 'delete') {
                    _deleteTask(id);
                  }
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem<String>(
                    value: 'ai_help',
                    child: Row(
                      children: [
                        Icon(Icons.auto_awesome,
                            // @color StudentWorkspaceScreen: UI color styling
                            color: VaultColors.terracotta, size: 18),
                        SizedBox(width: 10),
                        Text('Ask AI for Help',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                // @color StudentWorkspaceScreen: UI color styling
                                color: VaultColors.terracotta)),
                      ],
                    ),
                  ),
                  if (!isCompleted)
                    const PopupMenuItem<String>(
                      value: 'complete',
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_outline,
                              // @color StudentWorkspaceScreen: UI color styling
                              color: VaultColors.forestGreen, size: 18),
                          SizedBox(width: 10),
                          Text('Task Completed',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  const PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        // @color StudentWorkspaceScreen: UI color styling
                        Icon(Icons.delete_outline, color: Colors.red, size: 18),
                        SizedBox(width: 10),
                        Text('Delete Task',
                            // @color StudentWorkspaceScreen: UI color styling
                            style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Progress line & Working / Completed Checkbox
          Row(
            children: [
              Checkbox(
                value: isCompleted ? true : isWorking,
                activeColor: isCompleted
                    // @color StudentWorkspaceScreen: UI color styling
                    ? VaultColors.forestGreen
                    // @color StudentWorkspaceScreen: UI color styling
                    : VaultColors.terracotta,
                onChanged:
                    isCompleted ? null : (val) => _toggleTaskWorking(id, val),
              ),
              Text(
                isCompleted ? 'Completed' : 'Working',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isCompleted
                      // @color StudentWorkspaceScreen: UI color styling
                      ? VaultColors.forestGreen
                      // @color StudentWorkspaceScreen: UI color styling
                      : (isWorking ? VaultColors.terracotta : null),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: isCompleted ? 1.0 : (isWorking ? 1.0 : 0.0),
                    color: isCompleted
                        // @color StudentWorkspaceScreen: UI color styling
                        ? VaultColors.forestGreen
                        : (isWorking
                            // @color StudentWorkspaceScreen: UI color styling
                            ? VaultColors.terracotta
                            // @color StudentWorkspaceScreen: UI color styling
                            : Colors.transparent),
                    backgroundColor: isDark
                        // @color StudentWorkspaceScreen: UI color styling
                        ? Colors.white12
                        // @color StudentWorkspaceScreen: UI color styling
                        : Colors.black.withValues(alpha: 0.08),
                    minHeight: 7,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  // @color StudentWorkspaceScreen: UI color styling
                  backgroundColor: VaultColors.forestGreen,
                  // @color StudentWorkspaceScreen: UI color styling
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                // @button StudentWorkspaceScreen: user tap action
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(
                            'Starting study review for $title ($code)...')),
                  );
                  final noteId = (task['note_id'] as num?)?.toInt();
                  if (noteId != null) {
                    Map<String, dynamic>? found;
                    for (final r in widget.resources) {
                      if (r is Map && (r['id'] as num?)?.toInt() == noteId) {
                        found = Map<String, dynamic>.from(r);
                        break;
                      }
                    }
                    if (found != null) {
                      widget.onNoteTap(found);
                      return;
                    }
                  }
                  if (code.isNotEmpty) {
                    widget.onFilterByCourse?.call(code);
                  }
                },
                child: const Text('Review',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Donut Chart Painter
class DonutProgressPainter extends CustomPainter {
  final double terracottaProgress;
  final double greenProgress;

  DonutProgressPainter(
      {required this.terracottaProgress, required this.greenProgress});

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 8.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final bgPaint = Paint()
      // @color StudentWorkspaceScreen: UI color styling
      ..color = Colors.grey.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, bgPaint);

    final terraPaint = Paint()
      // @color StudentWorkspaceScreen: UI color styling
      ..color = VaultColors.terracotta
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    final greenPaint = Paint()
      // @color StudentWorkspaceScreen: UI color styling
      ..color = VaultColors.forestGreen
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.57,
      6.28 * terracottaProgress,
      false,
      terraPaint,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.57 + (6.28 * terracottaProgress),
      6.28 * greenProgress,
      false,
      greenPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ============================================================================
// 05 / MY SETTINGS & CUSTOMIZATION SCREEN
// ============================================================================
// @screen Settings: User profile, department/semester, dark mode, My Points & Leaderboard, and Sign Out.
// @api Settings: GET /api/points/me/, GET /api/points/leaderboard/?department=
/// [SETTINGS PAGE] User profile, department/semester, dark mode, My Points & Leaderboard, and Sign Out.
// @screen Settings: MySettingsScreen widget
class MySettingsScreen extends ConsumerStatefulWidget {
  final VoidCallback onProfileUpdated;

  const MySettingsScreen({super.key, required this.onProfileUpdated});

  @override
  ConsumerState<MySettingsScreen> createState() => _MySettingsScreenState();
}

class _MySettingsScreenState extends ConsumerState<MySettingsScreen> {
  bool _notifications = true;
  bool _accountSecurity = false;
  bool _academicAffiliation = true;

  final _firstCtrl = TextEditingController();
  final _lastCtrl = TextEditingController();
  String _selectedDepartment = 'Computer Science';
  String _selectedSemester = 'Semester 1';
  final _studentIdCtrl = TextEditingController();
  bool _saving = false;
  bool _profileDirty = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(userProvider);
    _firstCtrl.text = user.firstName;
    _lastCtrl.text = user.lastName;
    _selectedDepartment = normalizeDepartment(user.department);
    _selectedSemester = normalizeSemester(user.semester);
    _studentIdCtrl.text = user.studentId;
    _loadCustomizationSettings();
  }

  Future<void> _loadCustomizationSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _notifications = prefs.getBool('setting_notifications') ?? true;
        _accountSecurity = prefs.getBool('setting_account_security') ?? false;
        _academicAffiliation =
            prefs.getBool('setting_academic_affiliation') ?? true;
      });
    }
  }

  Future<void> _saveSetting(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _studentIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSaveProfile() async {
    setState(() => _saving = true);
    try {
      await ref.read(userProvider.notifier).updateProfile(
            firstName: _firstCtrl.text.trim(),
            lastName: _lastCtrl.text.trim(),
            department: _selectedDepartment,
            semester: _selectedSemester,
            studentId: _studentIdCtrl.text.trim(),
          );
      _profileDirty = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully!')),
        );
      }
      widget.onProfileUpdated();
    } on DioException catch (e) {
      if (mounted) {
        final msg = extractApiErrorMessage(e.response?.data,
            fallback: 'Failed to update profile.');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update profile: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(userProvider);
    ref.listen<AuthUser>(userProvider, (prev, next) {
      if (!_profileDirty && next.isAuthenticated && mounted) {
        setState(() {
          _firstCtrl.text = next.firstName;
          _lastCtrl.text = next.lastName;
          _selectedDepartment = normalizeDepartment(next.department);
          _selectedSemester = normalizeSemester(next.semester);
          _studentIdCtrl.text = next.studentId;
        });
      }
    });

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header with gear icon
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                icon: const Icon(Icons.settings_outlined, size: 24),
                tooltip: 'System Info & Diagnostics',
                // @button Settings: user tap action
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Student Vault v1.0.0'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                              'Centralized Academic Resource & Notes Platform',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 10),
                          Text('Base API: ${getApiBaseUrl()}',
                              style: const TextStyle(
                                  // @color Settings: UI color styling
                                  fontSize: 12, color: VaultColors.mutedText)),
                          const SizedBox(height: 6),
                          Text('Account: ${user.email}',
                              style: const TextStyle(
                                  // @color Settings: UI color styling
                                  fontSize: 12, color: VaultColors.mutedText)),
                          const SizedBox(height: 6),
                          Text(
                            'Role: ${user.role.toUpperCase()} (${user.isApproved ? 'Approved' : 'Pending Approval'})',
                            style: TextStyle(
                              fontSize: 12,
                              color: user.isApproved
                                  // @color Settings: UI color styling
                                  ? VaultColors.forestGreen
                                  // @color Settings: UI color styling
                                  : VaultColors.terracotta,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          // @button Settings: user tap action
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),

          // Profile Avatar & Role Tag
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 38,
                  backgroundColor:
                      // @color Settings: UI color styling
                      VaultColors.terracotta.withValues(alpha: 0.15),
                  child: Text(
                    user.firstName.isNotEmpty
                        ? user.firstName[0].toUpperCase()
                        : 'U',
                    style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        // @color Settings: UI color styling
                        color: VaultColors.terracotta),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  user.displayName,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: user.isAdmin
                        // @color Settings: UI color styling
                        ? VaultColors.forestGreen.withValues(alpha: 0.15)
                        // @color Settings: UI color styling
                        : VaultColors.terracotta.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    user.role.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: user.isAdmin
                          // @color Settings: UI color styling
                          ? VaultColors.forestGreen
                          // @color Settings: UI color styling
                          : VaultColors.terracotta,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Settings & Customization Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              // @color Settings: UI color styling
              color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                  color: isDark
                      // @color Settings: UI color styling
                      ? VaultColors.darkBorder
                      // @color Settings: UI color styling
                      : Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Settings & Customization',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),

                // Notifications Toggle
                _buildToggleRow(
                  icon: Icons.notifications_none_outlined,
                  title: 'Notifications',
                  value: _notifications,
                  onChanged: (v) {
                    setState(() => _notifications = v);
                    _saveSetting('setting_notifications', v);
                  },
                ),
                const Divider(height: 18),

                // Dark Mode Toggle
                _buildToggleRow(
                  icon: Icons.dark_mode_outlined,
                  title: 'Dark Mode',
                  value: isDark,
                  onChanged: (v) =>
                      ref.read(themeModeProvider.notifier).toggleTheme(v),
                ),
                const Divider(height: 18),

                // Account Security Toggle
                _buildToggleRow(
                  icon: Icons.lock_outline_rounded,
                  title: 'Account Security',
                  value: _accountSecurity,
                  onChanged: (v) {
                    setState(() => _accountSecurity = v);
                    _saveSetting('setting_account_security', v);
                  },
                ),
                const Divider(height: 18),

                // Academic Affiliation
                _buildToggleRow(
                  icon: Icons.school_outlined,
                  title: 'Academic Affiliation',
                  value: _academicAffiliation,
                  onChanged: (v) {
                    setState(() => _academicAffiliation = v);
                    _saveSetting('setting_academic_affiliation', v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Editable Profile Fields
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              // @color Settings: UI color styling
              color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                  color: isDark
                      // @color Settings: UI color styling
                      ? VaultColors.darkBorder
                      // @color Settings: UI color styling
                      : Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Edit Profile Details',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _firstCtrl,
                        onChanged: (_) => _profileDirty = true,
                        decoration: InputDecoration(
                          labelText: 'First Name',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _lastCtrl,
                        onChanged: (_) => _profileDirty = true,
                        decoration: InputDecoration(
                          labelText: 'Last Name',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('settings_department_dropdown'),
                  isExpanded: true,
                  initialValue: _selectedDepartment,
                  decoration: InputDecoration(
                    labelText: 'Department',
                    prefixIcon: const Icon(Icons.school_outlined),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: kAvailableDepartments.map((dept) {
                    return DropdownMenuItem<String>(
                      value: dept,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.asset(
                              getDepartmentLogo(dept),
                              width: 18,
                              height: 18,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.school, size: 16),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                                dept == 'IT'
                                    ? 'IT (Information Technology)'
                                    : dept,
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedDepartment = val;
                        _profileDirty = true;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('settings_semester_dropdown'),
                  isExpanded: true,
                  initialValue: _selectedSemester,
                  decoration: InputDecoration(
                    labelText: 'Semester',
                    prefixIcon: const Icon(Icons.calendar_today_outlined),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: kAvailableSemesters.map((sem) {
                    return DropdownMenuItem<String>(
                      value: sem,
                      child: Text(sem),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedSemester = val;
                        _profileDirty = true;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _studentIdCtrl,
                  onChanged: (_) => _profileDirty = true,
                  decoration: InputDecoration(
                    labelText: 'Student ID',
                    prefixIcon: const Icon(Icons.badge_outlined),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Full-width Deep Forest Green "Save Changes" Button
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              // @color Settings: UI color styling
              backgroundColor: VaultColors.forestGreen,
              // @color Settings: UI color styling
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            // @button Settings: user tap action
            onPressed: _saving ? null : _handleSaveProfile,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        // @color Settings: UI color styling
                        color: Colors.white, strokeWidth: 2))
                : const Text('Save Changes',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 12),

          _PointsAndLeaderboardCard(
            dio: ref.read(dioProvider),
            department: _selectedDepartment,
          ),
          const SizedBox(height: 16),

          // Logout Button
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              // @color Settings: UI color styling
              foregroundColor: Colors.red,
              // @color Settings: UI color styling
              side: const BorderSide(color: Colors.red),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sign Out from Vault',
                style: TextStyle(fontWeight: FontWeight.bold)),
            // @button Settings: user tap action
            onPressed: () => ref.read(userProvider.notifier).logout(),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleRow({
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        // @color Settings: UI color styling
        Icon(icon, size: 20, color: VaultColors.mutedText),
        const SizedBox(width: 12),
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w500))),
        Switch(
          value: value,
          // @color Settings: UI color styling
          activeTrackColor: VaultColors.forestGreen.withValues(alpha: 0.5),
          // @color Settings: UI color styling
          activeThumbColor: VaultColors.forestGreen,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

// ============================================================================
// 02 / DOC INSPECTOR (Detail View Modal)
// ============================================================================
// @screen DocInspectorModal: DocInspectorModal widget
class DocInspectorModal extends ConsumerStatefulWidget {
  final Map<String, dynamic> resource;
  final bool isBookmarked;
  final VoidCallback onBookmarkToggle;
  final VoidCallback onUpdated;
  final VoidCallback onDownloaded;
  final void Function(Map<String, dynamic> resource)? onOpenTutor;

  const DocInspectorModal({
    super.key,
    required this.resource,
    required this.isBookmarked,
    required this.onBookmarkToggle,
    required this.onUpdated,
    required this.onDownloaded,
    this.onOpenTutor,
  });

  @override
  ConsumerState<DocInspectorModal> createState() => _DocInspectorModalState();
}

Widget _buildTrustBadgeChip(String? badge) {
  final b = (badge ?? 'unverified').toLowerCase();
  final Color color;
  final IconData icon;
  final String label;
  switch (b) {
    case 'verified':
      // @color DocInspectorModal: UI color styling
      color = VaultColors.forestGreen;
      icon = Icons.verified_rounded;
      label = 'Verified by Admin';
      break;
    case 'trusted':
      // @color DocInspectorModal: UI color styling
      color = Colors.blue;
      icon = Icons.thumb_up_alt_rounded;
      label = 'Trusted';
      break;
    case 'disputed':
      // @color DocInspectorModal: UI color styling
      color = Colors.deepOrange;
      icon = Icons.warning_amber_rounded;
      label = 'Disputed';
      break;
    default:
      // @color DocInspectorModal: UI color styling
      color = VaultColors.mutedText;
      icon = Icons.help_outline_rounded;
      label = 'Unverified';
  }
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: color.withValues(alpha: 0.4)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      ],
    ),
  );
}

class _DocInspectorModalState extends ConsumerState<DocInspectorModal> {
  Future<void> _showVersionHistoryDialog(BuildContext context) async {
    final resId = (widget.resource['id'] as num).toInt();
    final dio = ref.read(dioProvider);
    List<Map<String, dynamic>> versions = [];
    bool loading = true;
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          if (loading && error == null && versions.isEmpty) {
            // @api DocInspectorModal: backend API request
            dio.get<dynamic>('resources/$resId/versions/').then((res) {
              final list =
                  res.data is List ? res.data as List : const <dynamic>[];
              setDialogState(() {
                versions = list
                    .whereType<Map<dynamic, dynamic>>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList();
                loading = false;
              });
            }).catchError((Object e) {
              setDialogState(() {
                error = '$e';
                loading = false;
              });
            });
          }

          return AlertDialog(
            title: const Row(
              children: [
                // @color DocInspectorModal: UI color styling
                Icon(Icons.history_rounded, color: VaultColors.terracotta),
                SizedBox(width: 8),
                Expanded(child: Text('Version History')),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: loading
                  ? const SizedBox(
                      height: 120,
                      child: Center(child: CircularProgressIndicator()))
                  : error != null
                      ? Text('Error loading versions: $error')
                      : versions.isEmpty
                          ? const Text('No versions found.')
                          : SizedBox(
                              height: 260,
                              child: ListView.separated(
                                itemCount: versions.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, i) {
                                  final v = versions[i];
                                  return ListTile(
                                    dense: true,
                                    leading: CircleAvatar(
                                      radius: 14,
                                      // @color DocInspectorModal: UI color styling
                                      backgroundColor: VaultColors.terracotta
                                          .withValues(alpha: 0.15),
                                      child: Text(
                                          'v${v['version_number'] ?? i + 1}',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              // @color DocInspectorModal: UI color styling
                                              color: VaultColors.terracotta)),
                                    ),
                                    title: Text(
                                        v['changelog']?.toString() ??
                                            'Version update',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                    subtitle: Text(
                                        '${v['file_type']?.toString().toUpperCase() ?? ''} • ${v['created_at']?.toString().split('T').first ?? ''}',
                                        style: const TextStyle(fontSize: 12)),
                                  );
                                },
                              ),
                            ),
            ),
            actions: [
              TextButton(
                  // @button DocInspectorModal: user tap action
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close')),
              if (ref.read(userProvider).role == 'admin' ||
                  ref.read(userProvider).id == widget.resource['uploader'])
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      // @color DocInspectorModal: UI color styling
                      backgroundColor: VaultColors.terracotta,
                      // @color DocInspectorModal: UI color styling
                      foregroundColor: Colors.white),
                  icon: const Icon(Icons.upload_file_rounded, size: 16),
                  label: const Text('Upload New Version'),
                  // @button DocInspectorModal: user tap action
                  onPressed: () async {
                    final picked =
                        await FilePicker.pickFiles(type: FileType.any);
                    if (picked.isEmpty) return;
                    final file = picked.first;
                    final bytes = await file.readAsBytes();
                    if (!ctx.mounted) return;
                    final changelogCtrl =
                        TextEditingController(text: 'Updated via app');
                    final confirmed = await showDialog<bool>(
                      context: ctx,
                      builder: (c) => AlertDialog(
                        title: const Text('Version Change Log'),
                        content: TextField(
                          controller: changelogCtrl,
                          decoration: const InputDecoration(
                            labelText: 'What changed in this version?',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        actions: [
                          TextButton(
                              // @button DocInspectorModal: user tap action
                              onPressed: () => Navigator.pop(c, false),
                              child: const Text('Cancel')),
                          ElevatedButton(
                              // @button DocInspectorModal: user tap action
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Upload')),
                        ],
                      ),
                    );
                    if (confirmed != true) return;
                    setDialogState(() {
                      loading = true;
                      error = null;
                    });
                    try {
                      final formData = FormData.fromMap({
                        'file':
                            MultipartFile.fromBytes(bytes, filename: file.name),
                        'changelog': changelogCtrl.text.trim().isEmpty
                            ? 'Version update'
                            : changelogCtrl.text.trim(),
                      });
                      // @api DocInspectorModal: backend API request
                      await dio.post<dynamic>('resources/$resId/versions/',
                          data: formData);
                      final refreshed =
                          // @api DocInspectorModal: backend API request
                          await dio.get<dynamic>('resources/$resId/versions/');
                      final list = refreshed.data is List
                          ? refreshed.data as List
                          : const <dynamic>[];
                      setDialogState(() {
                        versions = list
                            .whereType<Map<dynamic, dynamic>>()
                            .map((e) => Map<String, dynamic>.from(e))
                            .toList();
                        loading = false;
                      });
                    } on DioException catch (e) {
                      final code = e.response?.statusCode;
                      final msg = code == 403
                          ? 'You do not have permission to upload a new version for this resource.'
                          : code == 409
                              ? 'This exact file has already been uploaded.'
                              : 'Upload failed: ${e.message ?? e}';
                      setDialogState(() {
                        error = msg;
                        loading = false;
                      });
                    } catch (e) {
                      setDialogState(() {
                        error = 'Upload failed: $e';
                        loading = false;
                      });
                    }
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  int _userRating = 0;

  @override
  void initState() {
    super.initState();
    final avg = widget.resource['average_rating'];
    if (avg is num && avg > 0) {
      _userRating = avg.round().clamp(1, 5);
    }
  }

  Future<void> _submitRating(int stars) async {
    final prevRating = _userRating;
    setState(() {
      _userRating = stars;
    });

    try {
      final dio = ref.read(dioProvider);
      final resId = widget.resource['id'];
      await dio
          // @api DocInspectorModal: backend API request
          .post<dynamic>('resources/$resId/ratings/', data: {'score': stars});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Rated $stars stars! Thank you for reviewing.')),
        );
      }
      widget.onUpdated();
    } catch (_) {
      try {
        final dio = ref.read(dioProvider);
        final resId = widget.resource['id'];
        await dio
            // @api DocInspectorModal: backend API request
            .post<dynamic>('resources/$resId/rate/', data: {'score': stars});
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Rated $stars stars!')),
          );
        }
        widget.onUpdated();
      } catch (e) {
        if (mounted) {
          setState(() => _userRating = prevRating);
          final msg = e is DioException
              ? extractApiErrorMessage(e.response?.data,
                  fallback: 'Could not submit rating.')
              : 'Could not submit rating.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg)),
          );
        }
      }
    }
  }

  Future<void> _handleDownload() async {
    final resId = widget.resource['id'];
    final fallbackUrl = widget.resource['file_url']?.toString() ??
        widget.resource['file']?.toString() ??
        widget.resource['latest_version']?['file_url']?.toString() ??
        widget.resource['latest_version']?['file']?.toString();
    final hasKnownFile = fallbackUrl != null && fallbackUrl.trim().isNotEmpty;

    if (hasKnownFile) {
      widget.onDownloaded();
    }

    String? dlUrl;
    try {
      final dio = ref.read(dioProvider);
      // @api DocInspectorModal: backend API request
      final res = await dio.get<dynamic>('resources/$resId/download/');
      if (res.statusCode == 200 && res.data != null) {
        if (res.data is Map) {
          dlUrl = res.data['data']?['download_url']?.toString() ??
              res.data['download_url']?.toString();
        }
      }
    } catch (_) {}

    dlUrl ??= fallbackUrl;

    if (!hasKnownFile && dlUrl != null && dlUrl.trim().isNotEmpty) {
      widget.onDownloaded();
    }

    if (mounted && dlUrl != null && dlUrl.trim().isNotEmpty) {
      await launchDownloadUrl(context, dlUrl.trim());
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No downloadable document file found.')),
        );
      }
    }
  }

  void _openInternalViewer() {
    final rawFileUrl = widget.resource['file_url']?.toString() ??
        widget.resource['file']?.toString() ??
        widget.resource['latest_version']?['file_url']?.toString() ??
        widget.resource['latest_version']?['file']?.toString();

    if (rawFileUrl == null || rawFileUrl.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('No document or image file attached to view.')),
        );
      }
      return;
    }

    final resolved = resolveMediaUrl(rawFileUrl.trim());
    final title = widget.resource['title']?.toString() ?? 'Document Viewer';
    final course = widget.resource['course_code']?.toString() ??
        widget.resource['subject_code']?.toString();
    final resId = (widget.resource['id'] as num?)?.toInt();

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (ctx) => ViewerScreen(
          fileUrl: resolved,
          title: title,
          courseCode: course,
          resourceType: widget.resource['resource_type']?.toString(),
          resourceId: resId,
        ),
      ),
    );
  }

  void _showReportDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => _ReportDocumentDialog(
        resourceId: widget.resource['id'],
        dio: ref.read(dioProvider),
        parentMessenger: ScaffoldMessenger.of(context),
      ),
    );
  }

  void _showEditDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => _EditDocumentDialog(
        resource: widget.resource,
        dio: ref.read(dioProvider),
        parentMessenger: ScaffoldMessenger.of(context),
        onSaved: () {
          widget.onUpdated();
          if (mounted) Navigator.pop(context);
        },
      ),
    );
  }

  void _showDeleteConfirm() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Document'),
        content: const Text(
            'Are you sure you want to permanently delete this resource?'),
        actions: [
          TextButton(
              // @button DocInspectorModal: user tap action
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                // @color DocInspectorModal: UI color styling
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            // @button DocInspectorModal: user tap action
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                final dio = ref.read(dioProvider);
                await dio
                    // @api DocInspectorModal: backend API request
                    .delete<dynamic>('resources/${widget.resource['id']}/');
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onUpdated();
                if (mounted) Navigator.pop(context);
                messenger.showSnackBar(
                  const SnackBar(content: Text('Document deleted.')),
                );
              } on DioException catch (e) {
                final msg = extractApiErrorMessage(e.response?.data,
                    fallback: 'Delete failed.');
                messenger.showSnackBar(SnackBar(content: Text(msg)));
              } catch (e) {
                messenger
                    .showSnackBar(SnackBar(content: Text('Delete failed: $e')));
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = ref.watch(userProvider);
    final title =
        widget.resource['title']?.toString() ?? 'Database Systems (CS302)';
    final courseCode = widget.resource['course_code']?.toString() ?? 'CS302';
    final desc = widget.resource['description']?.toString() ??
        '$title Course Information and lecture summary.';
    final uploaderId = (widget.resource['uploader'] as num?)?.toInt();
    final uploaderName = widget.resource['uploader_username']?.toString() ??
        widget.resource['uploader_name']?.toString() ??
        'Vault User';
    final isOwnerOrAdmin =
        (uploaderId == currentUser.id) || currentUser.isAdmin;

    final rawFileUrl = widget.resource['file_url']?.toString() ??
        widget.resource['file']?.toString() ??
        widget.resource['latest_version']?['file_url']?.toString() ??
        widget.resource['latest_version']?['file']?.toString();
    final bool hasAttachedFile =
        rawFileUrl != null && rawFileUrl.trim().isNotEmpty;

    final fileName = hasAttachedFile
        ? rawFileUrl.trim().split('/').last
        : 'No file attached';

    final ext = (hasAttachedFile && fileName.contains('.')
            ? fileName.split('.').last
            : '')
        .toLowerCase();
    final isImage =
        ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'svg'].contains(ext);
    final isWord = ['doc', 'docx'].contains(ext);
    final isPpt = ['ppt', 'pptx'].contains(ext);
    final isExcel = ['xls', 'xlsx', 'csv'].contains(ext);
    final isPdf = ext == 'pdf';

    IconData fileIcon = Icons.insert_drive_file_rounded;
    String fileTypeLabel = hasAttachedFile
        ? (ext.isNotEmpty ? '${ext.toUpperCase()} File' : 'Document File')
        : 'Metadata only';
    if (isImage) {
      fileIcon = Icons.image_rounded;
      fileTypeLabel = '${ext.toUpperCase()} Image';
    } else if (isPdf) {
      fileIcon = Icons.picture_as_pdf_rounded;
      fileTypeLabel = 'PDF Document';
    } else if (isWord) {
      fileIcon = Icons.description_rounded;
      fileTypeLabel = 'Word Document (.${ext.toUpperCase()})';
    } else if (isPpt) {
      fileIcon = Icons.slideshow_rounded;
      fileTypeLabel = 'PowerPoint (.${ext.toUpperCase()})';
    } else if (isExcel) {
      fileIcon = Icons.table_chart_rounded;
      fileTypeLabel = 'Spreadsheet (.${ext.toUpperCase()})';
    } else if (ext == 'txt' || ext == 'rtf' || ext == 'odt') {
      fileIcon = Icons.article_rounded;
      fileTypeLabel = 'Text Notes (.${ext.toUpperCase()})';
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        // @color DocInspectorModal: UI color styling
        color: isDark ? VaultColors.darkBackground : VaultColors.cream,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              // @color DocInspectorModal: UI color styling
              color: Colors.grey.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(10),
            ),
          ),

          // Top Bar (Close X, "Detail View", Report button, Admin badge, Menu ...)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  // @button DocInspectorModal: user tap action
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 4),
                const Text('Detail View',
                    style:
                        // @color DocInspectorModal: UI color styling
                        TextStyle(color: VaultColors.mutedText, fontSize: 13)),
                const SizedBox(width: 8),
                InkWell(
                  // @button DocInspectorModal: user tap action
                  onTap: _openInternalViewer,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      // @color DocInspectorModal: UI color styling
                      color: VaultColors.terracotta.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          // @color DocInspectorModal: UI color styling
                          color: VaultColors.terracotta.withValues(alpha: 0.4)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.visibility_rounded,
                            // @color DocInspectorModal: UI color styling
                            size: 14, color: VaultColors.terracotta),
                        SizedBox(width: 4),
                        Text(
                          'View',
                          style: TextStyle(
                            // @color DocInspectorModal: UI color styling
                            color: VaultColors.terracotta,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.flag_outlined,
                      // @color DocInspectorModal: UI color styling
                      size: 20, color: VaultColors.mutedText),
                  tooltip: 'Report Document',
                  // @button DocInspectorModal: user tap action
                  onPressed: _showReportDialog,
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    // @color DocInspectorModal: UI color styling
                    color: VaultColors.softPeach,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isOwnerOrAdmin ? 'Owner' : 'Verified',
                    style: const TextStyle(
                        // @color DocInspectorModal: UI color styling
                        color: VaultColors.terracotta,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                if (isOwnerOrAdmin)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_horiz_rounded),
                    onSelected: (val) {
                      if (val == 'edit') _showEditDialog();
                      if (val == 'delete') _showDeleteConfirm();
                      if (val == 'report') _showReportDialog();
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                          value: 'edit', child: Text('Edit Document')),
                      const PopupMenuItem(
                          value: 'report', child: Text('Report Issue')),
                      const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete Document',
                              // @color DocInspectorModal: UI color styling
                              style: TextStyle(color: Colors.red))),
                    ],
                  ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Title & Subtitle
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'serif',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(desc,
                      style: const TextStyle(
                          // @color DocInspectorModal: UI color styling
                          color: VaultColors.mutedText, fontSize: 13)),
                  const SizedBox(height: 18),

                  // Inline Document Preview Card (Clickable to Open Viewer)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color:
                          // @color DocInspectorModal: UI color styling
                          isDark ? VaultColors.darkCard : VaultColors.creamCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: isDark
                              // @color DocInspectorModal: UI color styling
                              ? VaultColors.darkBorder
                              // @color DocInspectorModal: UI color styling
                              : Colors.black.withValues(alpha: 0.06)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isImage
                                  ? 'Inline Image preview'
                                  : 'Inline Document preview',
                              style: const TextStyle(
                                  // @color DocInspectorModal: UI color styling
                                  color: VaultColors.mutedText,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500),
                            ),
                            InkWell(
                              // @button DocInspectorModal: user tap action
                              onTap: _openInternalViewer,
                              child: const Row(
                                children: [
                                  Icon(Icons.open_in_full_rounded,
                                      // @color DocInspectorModal: UI color styling
                                      size: 12, color: VaultColors.terracotta),
                                  SizedBox(width: 4),
                                  Text(
                                    'Click to view',
                                    style: TextStyle(
                                        // @color DocInspectorModal: UI color styling
                                        color: VaultColors.terracotta,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (isImage && hasAttachedFile) ...[
                          InkWell(
                            // @button DocInspectorModal: user tap action
                            onTap: _openInternalViewer,
                            borderRadius: BorderRadius.circular(14),
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.network(
                                    resolveMediaUrl(rawFileUrl.trim()),
                                    height: 180,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder: (ctx, err, stack) =>
                                        Container(
                                      height: 100,
                                      // @color DocInspectorModal: UI color styling
                                      color: VaultColors.terracottaSoft,
                                      alignment: Alignment.center,
                                      child: const Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.image_outlined,
                                              size: 36,
                                              // @color DocInspectorModal: UI color styling
                                              color: VaultColors.terracotta),
                                          SizedBox(height: 4),
                                          Text('Image preview unavailable',
                                              style: TextStyle(
                                                  // @color DocInspectorModal: UI color styling
                                                  color: VaultColors.terracotta,
                                                  fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                    loadingBuilder: (ctx, child, progress) {
                                      if (progress == null) return child;
                                      return Container(
                                        height: 140,
                                        // @color DocInspectorModal: UI color styling
                                        color: VaultColors.terracottaSoft,
                                        alignment: Alignment.center,
                                        child: const CircularProgressIndicator(
                                            // @color DocInspectorModal: UI color styling
                                            color: VaultColors.terracotta,
                                            strokeWidth: 2),
                                      );
                                    },
                                  ),
                                ),
                                Positioned(
                                  bottom: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color:
                                          // @color DocInspectorModal: UI color styling
                                          Colors.black.withValues(alpha: 0.7),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.zoom_in,
                                            // @color DocInspectorModal: UI color styling
                                            color: Colors.white, size: 14),
                                        SizedBox(width: 4),
                                        Text('Open full image',
                                            style: TextStyle(
                                                // @color DocInspectorModal: UI color styling
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        // Clickable file preview container
                        InkWell(
                          // @button DocInspectorModal: user tap action
                          onTap: _openInternalViewer,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark
                                  // @color DocInspectorModal: UI color styling
                                  ? VaultColors.darkCardElevated
                                  // @color DocInspectorModal: UI color styling
                                  : VaultColors.terracottaSoft
                                      .withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  // @color DocInspectorModal: UI color styling
                                  color: VaultColors.terracotta
                                      .withValues(alpha: 0.2)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    // @color DocInspectorModal: UI color styling
                                    color: VaultColors.terracottaSoft,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(fileIcon,
                                      // @color DocInspectorModal: UI color styling
                                      color: VaultColors.terracotta, size: 28),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        fileName,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text('$courseCode • $fileTypeLabel',
                                          style: const TextStyle(
                                              // @color DocInspectorModal: UI color styling
                                              color: VaultColors.mutedText,
                                              fontSize: 12)),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    // @color DocInspectorModal: UI color styling
                                    color: VaultColors.terracotta,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.visibility_rounded,
                                          // @color DocInspectorModal: UI color styling
                                          color: Colors.white, size: 14),
                                      SizedBox(width: 4),
                                      Text('View',
                                          style: TextStyle(
                                              // @color DocInspectorModal: UI color styling
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            // @color DocInspectorModal: UI color styling
                            backgroundColor: VaultColors.terracotta,
                            // @color DocInspectorModal: UI color styling
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          icon: const Icon(Icons.visibility_rounded, size: 18),
                          label: const Text('View File',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          // @button DocInspectorModal: user tap action
                          onPressed: _openInternalViewer,
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            // @color DocInspectorModal: UI color styling
                            foregroundColor: VaultColors.terracotta,
                            side: BorderSide(
                                // @color DocInspectorModal: UI color styling
                                color: VaultColors.terracotta
                                    .withValues(alpha: 0.5)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon: const Icon(Icons.history_rounded, size: 18),
                          label: const Text(
                              'Version History & Upload New Version',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          // @button DocInspectorModal: user tap action
                          onPressed: () => _showVersionHistoryDialog(context),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            // @color DocInspectorModal: UI color styling
                            foregroundColor: VaultColors.terracotta,
                            side:
                                // @color DocInspectorModal: UI color styling
                                const BorderSide(color: VaultColors.terracotta),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon:
                              const Icon(Icons.auto_awesome_rounded, size: 18),
                          label: const Text(
                            'AI Study Studio (Summary, Quiz, Urdu)',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          // @button DocInspectorModal: user tap action
                          onPressed: () {
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              // @color DocInspectorModal: UI color styling
                              backgroundColor: Colors.transparent,
                              builder: (studioCtx) => AIStudyStudioSheet(
                                resource: widget.resource,
                                onOpenTutor: widget.onOpenTutor == null
                                    ? null
                                    : (res) {
                                        Navigator.of(studioCtx).pop();
                                        widget.onOpenTutor!(res);
                                      },
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            // @color DocInspectorModal: UI color styling
                            foregroundColor: VaultColors.terracotta,
                            side: BorderSide(
                                // @color DocInspectorModal: UI color styling
                                color: VaultColors.terracotta
                                    .withValues(alpha: 0.5)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon: const Icon(Icons.history_rounded, size: 18),
                          label: const Text(
                              'Version History & Upload New Version',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          // @button DocInspectorModal: user tap action
                          onPressed: () => _showVersionHistoryDialog(context),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isDark
                                      // @color DocInspectorModal: UI color styling
                                      ? Colors.white
                                      // @color DocInspectorModal: UI color styling
                                      : VaultColors.charcoal,
                                  // @color DocInspectorModal: UI color styling
                                  side: BorderSide(color: Colors.grey.shade400),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14)),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: const Icon(Icons.download_rounded,
                                    size: 18),
                                label: const Text('Download'),
                                // @button DocInspectorModal: user tap action
                                onPressed: _handleDownload,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: widget.isBookmarked
                                      // @color DocInspectorModal: UI color styling
                                      ? VaultColors.terracotta
                                      : (isDark
                                          // @color DocInspectorModal: UI color styling
                                          ? Colors.white
                                          // @color DocInspectorModal: UI color styling
                                          : VaultColors.charcoal),
                                  side: BorderSide(
                                      color: widget.isBookmarked
                                          // @color DocInspectorModal: UI color styling
                                          ? VaultColors.terracotta
                                          // @color DocInspectorModal: UI color styling
                                          : Colors.grey.shade400),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14)),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: Icon(
                                    widget.isBookmarked
                                        ? Icons.bookmark
                                        : Icons.bookmark_border_rounded,
                                    size: 18),
                                label: Text(
                                    widget.isBookmarked ? 'Saved' : 'Bookmark'),
                                // @button DocInspectorModal: user tap action
                                onPressed: widget.onBookmarkToggle,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Uploader & Rating Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            // @color DocInspectorModal: UI color styling
                            backgroundColor: VaultColors.terracotta,
                            child: Text(
                              uploaderName.isNotEmpty
                                  ? uploaderName[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                  fontSize: 11,
                                  // @color DocInspectorModal: UI color styling
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$uploaderName / Student',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      // 5 Stars interactive (hidden for resource owner)
                      if (ref.watch(userProvider).id !=
                          ((widget.resource['uploader_id'] as num?)?.toInt() ??
                              (widget.resource['uploader'] as num?)?.toInt()))
                        Row(
                          children: List.generate(5, (starIdx) {
                            return GestureDetector(
                              // @button DocInspectorModal: user tap action
                              onTap: () => _submitRating(starIdx + 1),
                              child: Icon(
                                starIdx < _userRating
                                    ? Icons.star
                                    : Icons.star_border,
                                // @color DocInspectorModal: UI color styling
                                color: VaultColors.amberOrange,
                                size: 18,
                              ),
                            );
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildTrustBadgeChip(
                          widget.resource['trust_badge']?.toString()),
                      if (ref.watch(userProvider).isAdmin)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                (widget.resource['is_verified'] == true)
                                    // @color DocInspectorModal: UI color styling
                                    ? Colors.grey
                                    // @color DocInspectorModal: UI color styling
                                    : VaultColors.forestGreen,
                            side: BorderSide(
                                color: (widget.resource['is_verified'] == true)
                                    // @color DocInspectorModal: UI color styling
                                    ? Colors.grey
                                    // @color DocInspectorModal: UI color styling
                                    : VaultColors.forestGreen),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                          ),
                          icon: Icon(
                            (widget.resource['is_verified'] == true)
                                ? Icons.verified_outlined
                                : Icons.verified_user_rounded,
                            size: 16,
                          ),
                          label: Text(
                            (widget.resource['is_verified'] == true)
                                ? 'Remove Verification'
                                : 'Verify Resource',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          // @button DocInspectorModal: user tap action
                          onPressed: () async {
                            try {
                              final dio = ref.read(dioProvider);
                              // @api DocInspectorModal: backend API request
                              final r = await dio.post<dynamic>(
                                  'resources/${widget.resource['id']}/verify/');
                              if (r.data is Map && mounted) {
                                setState(() {
                                  widget.resource['is_verified'] =
                                      r.data['is_verified'];
                                  widget.resource['verified_by_name'] =
                                      r.data['verified_by_name'];
                                  widget.resource['verified_at'] =
                                      r.data['verified_at'];
                                  widget.resource['trust_badge'] =
                                      r.data['trust_badge'];
                                });
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text('Verification failed: $e'),
                                      // @color DocInspectorModal: UI color styling
                                      backgroundColor: Colors.red),
                                );
                              }
                            }
                          },
                        ),
                    ],
                  ),
                  if (widget.resource['is_verified'] == true &&
                      (widget.resource['verified_by_name']
                              ?.toString()
                              .isNotEmpty ??
                          false)) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Verified by ${widget.resource['verified_by_name']} on ${(widget.resource['verified_at']?.toString().split('T').first ?? '')}',
                      style: const TextStyle(
                          fontSize: 11.5,
                          // @color DocInspectorModal: UI color styling
                          color: VaultColors.forestGreen,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Course Topics Expandable Section
                  const Row(
                    children: [
                      Text(
                        'Course Topics',
                        style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 18,
                            fontWeight: FontWeight.bold),
                      ),
                      Spacer(),
                      Icon(Icons.keyboard_arrow_down,
                          // @color DocInspectorModal: UI color styling
                          color: VaultColors.mutedText),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildTopicAccordionTile(
                      'Note Topics',
                      Icons.format_list_bulleted_rounded,
                      'Key lecture concepts, schema diagrams & data normalization.'),
                  _buildTopicAccordionTile(
                      'Papers Topics',
                      Icons.menu_book_rounded,
                      'Midterm exams, sample quizzes & past solution keys.'),
                  _buildTopicAccordionTile('Quizzes', Icons.quiz_outlined,
                      'Multiple choice tests, database queries & mock practice.'),
                  _buildTopicAccordionTile(
                      'Study Topics',
                      Icons.lightbulb_outline_rounded,
                      'Peer annotations, review threads & course recommendations.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopicAccordionTile(
      String title, IconData icon, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        // @color DocInspectorModal: UI color styling
        color: VaultColors.softPeach.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          // @color DocInspectorModal: UI color styling
          leading: Icon(icon, size: 20, color: VaultColors.terracotta),
          title: Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(subtitle,
                  style: const TextStyle(
                      // @color DocInspectorModal: UI color styling
                      color: VaultColors.mutedText, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// UPLOAD NOTE MODAL
// ============================================================================
// @screen Upload: Upload PDF/DOCX/image, Lecture Audio to Notes, Lecture Video to Transcript, and similarity check.
// @api Upload: POST /api/resources/, POST /api/ai/extract-upload/, POST /api/ai/video-to-audio/
/// [UPLOAD NOTE MODAL] Upload PDF/DOCX/image, Lecture Audio to Notes, Lecture Video to Transcript, and similarity check.
// @screen Upload: UploadNoteModal widget
class UploadNoteModal extends ConsumerStatefulWidget {
  final VoidCallback onUploaded;

  const UploadNoteModal({super.key, required this.onUploaded});

  @override
  ConsumerState<UploadNoteModal> createState() => _UploadNoteModalState();
}

class _UploadNoteModalState extends ConsumerState<UploadNoteModal> {
  final _titleCtrl = TextEditingController();
  final _courseCtrl = TextEditingController(text: 'CS101');
  TextEditingController? _courseAutocompleteCtrl;
  String? _selectedCourseCode;
  bool _aiSuggesting = false;
  bool _isDuplicateFile = false;
  List<String> _piiWarnings = [];
  String? _lastTranscribedImageText;

  String _imageMimeType(String filename) {
    final ext = filename.split('.').last.toLowerCase();
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'bmp':
        return 'image/bmp';
      default:
        return 'image/jpeg';
    }
  }

  String _selectedDepartment = kAvailableDepartments.first;
  String _selectedSemester = kAvailableSemesters.first;
  final _descCtrl = TextEditingController();
  String _resourceType = 'lecture_note';

  String? _pickedFileName;
  Uint8List? _pickedFileBytes;
  bool _recordingPermissionConfirmed = false;
  String? _audioNotesText;
  String? _extractionMethod;
  Map<String, dynamic>? _similarityResult;
  bool _uploading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _courseCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  IconData _getPickedFileIcon(String? name) {
    if (name == null) return Icons.cloud_upload_outlined;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    if (['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'svg'].contains(ext)) {
      return Icons.image_rounded;
    }
    if (['doc', 'docx'].contains(ext)) {
      return Icons.description_rounded;
    }
    if (['ppt', 'pptx'].contains(ext)) {
      return Icons.slideshow_rounded;
    }
    if (['xls', 'xlsx', 'csv'].contains(ext)) {
      return Icons.table_chart_rounded;
    }
    if (ext == 'pdf') {
      return Icons.picture_as_pdf_rounded;
    }
    return Icons.insert_drive_file_rounded;
  }

  String _getPickedFileTypeBadge(String name) {
    final ext =
        name.contains('.') ? name.split('.').last.toUpperCase() : 'DOCUMENT';
    return '$ext File';
  }

  Future<void> _pickFile() async {
    try {
      final List<PlatformFile> result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'pdf',
          'doc',
          'docx',
          'ppt',
          'pptx',
          'xls',
          'xlsx',
          'txt',
          'rtf',
          'odt',
          'csv',
          'jpg',
          'jpeg',
          'png',
          'webp',
          'gif',
          'bmp',
          'svg'
        ],
      );

      if (result.isNotEmpty) {
        final PlatformFile file = result.first;
        final Uint8List bytes = await file.readAsBytes();
        final String fileName = file.name;
        setState(() {
          _pickedFileName = fileName;
          _pickedFileBytes = bytes;
          _lastTranscribedImageText = null;
          _isDuplicateFile = false;
          _piiWarnings = [];
          _errorMessage = null;
        });
      }
    } catch (e) {
      setState(() => _errorMessage = 'File picking failed: $e');
    }
  }

  Future<void> _runAiUploadAssistant() async {
    if (_pickedFileBytes == null || _pickedFileName == null) return;
    setState(() {
      _aiSuggesting = true;
      _isDuplicateFile = false;
      _piiWarnings = [];
    });
    try {
      final repo = ref.read(aiRepositoryProvider);
      final isImage =
          RegExp(r'\.(jpg|jpeg|png|webp|gif|bmp)$', caseSensitive: false)
              .hasMatch(_pickedFileName!);
      String text = '';
      Map<String, dynamic> extracted = const {};
      if (isImage) {
        text = await ref.read(vaultAiServiceProvider).transcribeImage(
              bytes: _pickedFileBytes!,
              mimeType: _imageMimeType(_pickedFileName!),
            );
        _lastTranscribedImageText = text;
      } else {
        extracted = await repo.extractUploadedFile(
          bytes: _pickedFileBytes!,
          filename: _pickedFileName!,
        );
        if (extracted['similarity'] is Map) {
          _similarityResult = Map<String, dynamic>.from(
              extracted['similarity'] as Map<dynamic, dynamic>);
        }
        text = (extracted['full_text']?.toString() ?? '').trim();
      }

      final dio = ref.read(dioProvider);
      final allCourses = <Map<String, dynamic>>[];
      String? nextUrl = 'courses/';
      while (nextUrl != null) {
        // @api Upload: backend API request
        final coursesRes = await dio.get<dynamic>(nextUrl);
        if (coursesRes.data is Map) {
          final list = coursesRes.data['results'] as List? ?? const <dynamic>[];
          allCourses.addAll(list
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e)));
          final rawNext = coursesRes.data['next']?.toString();
          if (rawNext != null && rawNext.isNotEmpty) {
            final uri = Uri.parse(rawNext);
            nextUrl = 'courses/?${uri.query}';
          } else {
            nextUrl = null;
          }
        } else if (coursesRes.data is List) {
          allCourses.addAll((coursesRes.data as List)
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e)));
          nextUrl = null;
        } else {
          nextUrl = null;
        }
      }
      final courseNames = allCourses
          .map((c) => '${c['name'] ?? ''} (${c['code'] ?? ''})')
          .toList();

      final ai = ref.read(vaultAiServiceProvider);
      final suggestion = await ai.suggestUploadMetadata(
        filename: _pickedFileName!,
        extractedText: text,
        existingCourses: courseNames,
      );

      if (!mounted) return;
      setState(() {
        final suggestedTitle = suggestion['title']?.toString().trim() ?? '';
        if (suggestedTitle.isNotEmpty) _titleCtrl.text = suggestedTitle;

        final rawSuggestedCourse =
            (suggestion['course_name']?.toString() ?? '').trim();
        final cleanedCourse = rawSuggestedCourse
            .replaceAll(RegExp(r'\s*\([^)]+\)\s*$'), '')
            .trim();
        if (cleanedCourse.isNotEmpty) {
          final matched = allCourses
              .where((c) =>
                  (c['name']?.toString().toLowerCase() ?? '') ==
                      cleanedCourse.toLowerCase() ||
                  (c['code']?.toString().toLowerCase() ?? '') ==
                      cleanedCourse.toLowerCase())
              .firstOrNull;
          if (matched != null) {
            _selectedCourseCode = matched['code']?.toString();
            final display =
                '${matched['name'] ?? ''} (${matched['code'] ?? ''})';
            _courseCtrl.text = display;
            _courseAutocompleteCtrl?.text = display;
          } else {
            _selectedCourseCode = null;
            _courseCtrl.text = cleanedCourse;
            _courseAutocompleteCtrl?.text = cleanedCourse;
          }
        }

        final dept = suggestion['department']?.toString() ?? '';
        if (kAvailableDepartments.contains(dept)) _selectedDepartment = dept;

        final sem = suggestion['semester']?.toString() ?? '';
        if (kAvailableSemesters.contains(sem)) _selectedSemester = sem;

        final rtype = suggestion['resource_type']?.toString() ?? '';
        if (const ['lecture_note', 'past_paper', 'assignment', 'syllabus']
            .contains(rtype)) {
          _resourceType = rtype;
        }

        _isDuplicateFile = extracted['is_duplicate'] == true;
        final mergedWarnings = <String>[];
        final regexFindings = extracted['pii_findings'];
        if (regexFindings is List) {
          for (final f in regexFindings) {
            if (f is Map) {
              mergedWarnings.add('${f['type']} on page ${f['page']}');
            }
          }
        }
        if (isImage && text.isNotEmpty) {
          if (RegExp(r'(?<!\d)(?:\d{5}-\d{7}-\d|\d{13})(?!\d)')
              .hasMatch(text)) {
            mergedWarnings.add('CNIC detected in image');
          }
          if (RegExp(r'(?<!\d)(?:\+92[\s-]?|0)3\d{2}[\s-]?\d{7}(?!\d)')
              .hasMatch(text)) {
            mergedWarnings.add('Phone Number detected in image');
          }
          if (RegExp(r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b')
              .hasMatch(text)) {
            mergedWarnings.add('Email Address detected in image');
          }
        }
        final warnings = suggestion['pii_warnings'];
        if (warnings is List) {
          for (final w in warnings) {
            final s = w.toString().trim();
            if (s.isNotEmpty && !mergedWarnings.contains(s)) {
              mergedWarnings.add(s);
            }
          }
        }
        _piiWarnings = mergedWarnings;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('AI Auto-Fill failed: $e'),
              // @color Upload: UI color styling
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _aiSuggesting = false);
    }
  }

  Future<void> _handleUpload() async {
    if (_titleCtrl.text.trim().isEmpty || _courseCtrl.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Please provide title and course code.');
      return;
    }

    if (_pickedFileBytes == null) {
      setState(
          () => _errorMessage = 'Please choose a document file to upload.');
      return;
    }

    setState(() {
      _uploading = true;
      _errorMessage = null;
    });

    try {
      final dio = ref.read(dioProvider);
      final rawCourse = _courseCtrl.text.trim();
      final isCode =
          RegExp(r'^[A-Za-z]{2,6}[\s\-]?\d{2,4}[A-Za-z]?$').hasMatch(rawCourse);
      final formData = FormData.fromMap({
        'title': _titleCtrl.text.trim(),
        if (_selectedCourseCode != null)
          'course_code': _selectedCourseCode!
        else if (isCode)
          'course_code':
              rawCourse.replaceAll(RegExp(r'[\s\-]+'), '').toUpperCase()
        else
          'course_name': rawCourse,
        'department': _selectedDepartment,
        'semester': _selectedSemester,
        'resource_type': _resourceType,
        if (_recordingPermissionConfirmed)
          'recording_permission_confirmed': 'true',
        if (_audioNotesText != null && _audioNotesText!.isNotEmpty)
          'notes_text': _audioNotesText!,
        if (_extractionMethod != null) 'extraction_method': _extractionMethod!,
        'description': _descCtrl.text.trim(),
        'file': MultipartFile.fromBytes(_pickedFileBytes!,
            filename: _pickedFileName ?? 'notes.pdf'),
      });

      // @api Upload: backend API request
      final res = await dio.post<dynamic>('resources/', data: formData);
      if (res.statusCode == 201 || res.statusCode == 200) {
        final uploadedId =
            res.data is Map ? (res.data['id'] as num?)?.toInt() : null;
        final fileName = _pickedFileName ?? '';
        final fileBytes = _pickedFileBytes;
        final cachedOcr = _lastTranscribedImageText;
        final isImage =
            RegExp(r'\.(jpg|jpeg|png|webp|gif|bmp)$', caseSensitive: false)
                .hasMatch(fileName);
        if (isImage && uploadedId != null && fileBytes != null) {
          final ai = ref.read(vaultAiServiceProvider);
          final repo = ref.read(aiRepositoryProvider);
          final mime = _imageMimeType(fileName);
          Future<void>(() async {
            try {
              final ocrText = (cachedOcr != null && cachedOcr.trim().isNotEmpty)
                  ? cachedOcr
                  : await ai.transcribeImage(bytes: fileBytes, mimeType: mime);
              if (ocrText.trim().isNotEmpty) {
                await repo.saveResourceOcrText(
                    resourceId: uploadedId, text: ocrText);
              }
            } catch (e) {
              debugPrint('Background OCR save failed: $e');
            }
          });
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Note uploaded successfully to vault!')),
          );
          Navigator.pop(context);
        }
        widget.onUploaded();
      }
    } on DioException catch (e) {
      final msg =
          extractApiErrorMessage(e.response?.data, fallback: 'Upload failed.');
      setState(() => _errorMessage = msg);
    } catch (e) {
      setState(() => _errorMessage = 'Error: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        top: 20,
        left: 20,
        right: 20,
      ),
      decoration: BoxDecoration(
        // @color Upload: UI color styling
        color: isDark ? VaultColors.darkBackground : VaultColors.cream,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Upload Note',
                    style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 22,
                        fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    OutlinedButton.icon(
                      // @button Upload: user tap action
                      onPressed: () async {
                        final res =
                            await showModalBottomSheet<Map<String, dynamic>>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => _LectureAudioToNotesSheet(
                            aiService: ref.read(vaultAiServiceProvider),
                            dio: ref.read(dioProvider),
                          ),
                        );
                        if (res != null && mounted) {
                          setState(() {
                            final notes = res['notes']?.toString() ?? '';
                            _descCtrl.text = notes;
                            _resourceType = 'lecture_note';
                            _pickedFileName = 'lecture_notes.txt';
                            _pickedFileBytes =
                                Uint8List.fromList(utf8.encode(notes));
                            _recordingPermissionConfirmed =
                                res['recording_permission_confirmed'] == true;
                            _audioNotesText = notes;
                            _extractionMethod = 'audio_notes';
                          });
                        }
                      },
                      icon: const Icon(Icons.mic_none_rounded, size: 16),
                      label: const Text('Lecture audio',
                          style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton.icon(
                      // @button Upload: user tap action
                      onPressed: () async {
                        final res =
                            await showModalBottomSheet<Map<String, dynamic>>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => _LectureVideoToTranscriptSheet(
                            aiService: ref.read(vaultAiServiceProvider),
                            dio: ref.read(dioProvider),
                          ),
                        );
                        if (res != null && mounted) {
                          setState(() {
                            final transcript =
                                res['transcript']?.toString() ?? '';
                            _descCtrl.text = transcript;
                            _resourceType = 'lecture_note';
                            _pickedFileName = 'lecture_transcript.txt';
                            _pickedFileBytes =
                                Uint8List.fromList(utf8.encode(transcript));
                            _recordingPermissionConfirmed =
                                res['recording_permission_confirmed'] == true;
                            _audioNotesText = transcript;
                            _extractionMethod = 'video_transcript';
                          });
                        }
                      },
                      icon: const Icon(Icons.videocam_outlined, size: 16),
                      label: const Text('Lecture video',
                          style: TextStyle(fontSize: 12)),
                    ),
                    IconButton(
                        icon: const Icon(Icons.close),
                        // @button Upload: user tap action
                        onPressed: () => Navigator.pop(context)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_similarityResult != null &&
                ((_similarityResult!['similarity_percent'] as num?)
                            ?.toDouble() ??
                        0) >
                    0) ...[
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  // @color Upload: UI color styling
                  color: Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  // @color Upload: UI color styling
                  border: Border.all(color: Colors.orange),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final m in (_similarityResult!['matches'] as List? ??
                            const <dynamic>[])
                        .take(2))
                      if (m is Map) ...[
                        Text(
                          '${m['similarity_percent']}% similar to ${m['resource_title'] ?? 'existing resource'}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              // @color Upload: UI color styling
                              color: Colors.deepOrange),
                        ),
                        for (final s
                            in (m['sections'] as List? ?? const <dynamic>[])
                                .take(2))
                          if (s is Map)
                            Text(
                              'Page ${s['source_page']}: "${s['snippet'] ?? ''}"',
                              style: const TextStyle(fontSize: 11),
                            ),
                      ],
                  ],
                ),
              ),
            ],
            if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  // @color Upload: UI color styling
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(_errorMessage!,
                    // @color Upload: UI color styling
                    style: const TextStyle(color: Colors.red, fontSize: 13)),
              ),

            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: 'Note Title *',
                hintText: 'e.g. Data Structures Midterm Guide',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 12),
            Autocomplete<Map<String, dynamic>>(
              initialValue: TextEditingValue(text: _courseCtrl.text),
              displayStringForOption: (opt) =>
                  '${opt['name'] ?? ''} (${opt['code'] ?? ''})',
              optionsBuilder: (TextEditingValue textEditingValue) async {
                final q = textEditingValue.text.trim();
                await Future<void>.delayed(const Duration(milliseconds: 300));
                if (q != _courseCtrl.text.trim() &&
                    _courseAutocompleteCtrl != null &&
                    q != _courseAutocompleteCtrl!.text.trim()) {
                  return const Iterable<Map<String, dynamic>>.empty();
                }
                try {
                  final dio = ref.read(dioProvider);
                  // @api Upload: backend API request
                  final res = await dio.get<dynamic>('courses/',
                      queryParameters: q.isNotEmpty ? {'search': q} : null);
                  final list = res.data is Map && res.data['results'] is List
                      ? res.data['results'] as List
                      : (res.data is List
                          ? res.data as List
                          : const <dynamic>[]);
                  return list
                      .whereType<Map<dynamic, dynamic>>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .toList();
                } catch (_) {
                  return const Iterable<Map<String, dynamic>>.empty();
                }
              },
              onSelected: (opt) {
                _selectedCourseCode = opt['code']?.toString();
                _courseCtrl.text =
                    '${opt['name'] ?? ''} (${opt['code'] ?? ''})';
              },
              fieldViewBuilder: (ctx, controller, focusNode, onFieldSubmitted) {
                _courseAutocompleteCtrl = controller;
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  onChanged: (val) {
                    _courseCtrl.text = val;
                    _selectedCourseCode = null;
                  },
                  decoration: InputDecoration(
                    labelText: 'Course *',
                    hintText:
                        'Search by course name or code (e.g. CS101 or Deep Learning)',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 450;
                final deptDropdown = DropdownButtonFormField<String>(
                  key: const Key('upload_department_dropdown'),
                  isExpanded: true,
                  initialValue: _selectedDepartment,
                  decoration: InputDecoration(
                    labelText: 'Department *',
                    prefixIcon: const Icon(Icons.school_outlined),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  items: kAvailableDepartments.map((dept) {
                    return DropdownMenuItem<String>(
                      value: dept,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.asset(
                              getDepartmentLogo(dept),
                              width: 18,
                              height: 18,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.school, size: 16),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                                dept == 'IT'
                                    ? 'IT (Information Technology)'
                                    : dept,
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() =>
                      _selectedDepartment = v ?? kAvailableDepartments.first),
                );

                final semDropdown = DropdownButtonFormField<String>(
                  key: const Key('upload_semester_dropdown'),
                  isExpanded: true,
                  initialValue: _selectedSemester,
                  decoration: InputDecoration(
                    labelText: 'Semester *',
                    prefixIcon: const Icon(Icons.calendar_today_outlined),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  items: kAvailableSemesters.map((sem) {
                    return DropdownMenuItem<String>(
                      value: sem,
                      child: Text(sem),
                    );
                  }).toList(),
                  onChanged: (v) => setState(
                      () => _selectedSemester = v ?? kAvailableSemesters.first),
                );

                if (isNarrow) {
                  return Column(
                    children: [
                      deptDropdown,
                      const SizedBox(height: 12),
                      semDropdown,
                    ],
                  );
                } else {
                  return Row(
                    children: [
                      Expanded(child: deptDropdown),
                      const SizedBox(width: 10),
                      Expanded(child: semDropdown),
                    ],
                  );
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _resourceType,
              decoration: InputDecoration(
                labelText: 'Category',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              items: const [
                DropdownMenuItem(
                    value: 'lecture_note', child: Text('Lecture Note')),
                DropdownMenuItem(
                    value: 'past_paper', child: Text('Past Paper')),
                DropdownMenuItem(
                    value: 'assignment', child: Text('Assignment / Quiz')),
                DropdownMenuItem(value: 'syllabus', child: Text('Syllabus')),
              ],
              onChanged: (v) =>
                  setState(() => _resourceType = v ?? 'lecture_note'),
            ),
            const SizedBox(height: 12),
            if (_pickedFileBytes != null) ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  // @color Upload: UI color styling
                  foregroundColor: VaultColors.terracotta,
                  // @color Upload: UI color styling
                  side: const BorderSide(color: VaultColors.terracotta),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                // @button Upload: user tap action
                onPressed: _aiSuggesting ? null : _runAiUploadAssistant,
                icon: _aiSuggesting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.auto_awesome, size: 18),
                label: Text(_aiSuggesting
                    ? 'Analyzing document...'
                    : 'AI Auto-Fill & Privacy Check'),
              ),
              if (_isDuplicateFile) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    // @color Upload: UI color styling
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    // @color Upload: UI color styling
                    border: Border.all(color: Colors.redAccent),
                  ),
                  child: const Text(
                    'This file is already in the vault.',
                    style: TextStyle(
                        fontSize: 12,
                        // @color Upload: UI color styling
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
              if (_piiWarnings.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    // @color Upload: UI color styling
                    color: Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    // @color Upload: UI color styling
                    border: Border.all(color: Colors.orange),
                  ),
                  child: Text(
                    'Privacy Warning: Possible personal info detected (${_piiWarnings.join(', ')}). Please review before uploading.',
                    style:
                        // @color Upload: UI color styling
                        const TextStyle(fontSize: 12, color: Colors.deepOrange),
                  ),
                ),
              ],
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _descCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Description (Optional)',
                hintText: 'Topics covered, professor, or exam details...',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 14),

            // File Picker Box
            GestureDetector(
              // @button Upload: user tap action
              onTap: _pickFile,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark
                      // @color Upload: UI color styling
                      ? VaultColors.darkCard
                      // @color Upload: UI color styling
                      : VaultColors.terracottaSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    // @color Upload: UI color styling
                    color: VaultColors.terracotta.withValues(alpha: 0.4),
                    style: BorderStyle.solid,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      _getPickedFileIcon(_pickedFileName),
                      size: 38,
                      // @color Upload: UI color styling
                      color: VaultColors.terracotta,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _pickedFileName ??
                          'Tap to pick Document / Image (PDF, DOC, PPT, PNG, JPG, etc.)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: _pickedFileName != null
                            // @color Upload: UI color styling
                            ? VaultColors.forestGreen
                            // @color Upload: UI color styling
                            : VaultColors.terracotta,
                      ),
                    ),
                    if (_pickedFileName != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Format: ${_getPickedFileTypeBadge(_pickedFileName!)}',
                        style: const TextStyle(
                            fontSize: 12,
                            // @color Upload: UI color styling
                            color: VaultColors.mutedText,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            ElevatedButton(
              style: ElevatedButton.styleFrom(
                // @color Upload: UI color styling
                backgroundColor: VaultColors.terracotta,
                // @color Upload: UI color styling
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              // @button Upload: user tap action
              onPressed: _uploading ? null : _handleUpload,
              child: _uploading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          // @color Upload: UI color styling
                          color: Colors.white, strokeWidth: 2))
                  : const Text('Publish Note to Vault',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}

// @screen CreateStudyTaskDialog: CreateStudyTaskDialog widget
class _CreateStudyTaskDialog extends StatefulWidget {
  final bool isDark;
  final List<Map<String, dynamic>> allNotes;
  final void Function(String title, Map<String, dynamic> note) onCreateTask;

  const _CreateStudyTaskDialog({
    required this.isDark,
    required this.allNotes,
    required this.onCreateTask,
  });

  @override
  State<_CreateStudyTaskDialog> createState() => _CreateStudyTaskDialogState();
}

class _CreateStudyTaskDialogState extends State<_CreateStudyTaskDialog> {
  final _nameController = TextEditingController();
  final _searchController = TextEditingController();
  Map<String, dynamic>? _selectedNote;

  @override
  void initState() {
    super.initState();
    if (widget.allNotes.isNotEmpty) {
      _selectedNote = widget.allNotes.first;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchQuery = _searchController.text.trim().toLowerCase();
    final filteredNotes = widget.allNotes.where((note) {
      if (searchQuery.isEmpty) return true;
      final t = (note['title']?.toString() ?? '').toLowerCase();
      final c = (note['course_code']?.toString() ??
              note['subject_code']?.toString() ??
              '')
          .toLowerCase();
      final u = (note['uploader_name']?.toString() ?? '').toLowerCase();
      return t.contains(searchQuery) ||
          c.contains(searchQuery) ||
          u.contains(searchQuery);
    }).toList();

    final currentNote =
        (_selectedNote != null && filteredNotes.contains(_selectedNote))
            ? _selectedNote
            : (filteredNotes.isNotEmpty ? filteredNotes.first : null);

    return AlertDialog(
      backgroundColor:
          // @color CreateStudyTaskDialog: UI color styling
          widget.isDark ? VaultColors.darkCard : VaultColors.creamCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          // @color CreateStudyTaskDialog: UI color styling
          Icon(Icons.add_task_rounded, color: VaultColors.terracotta, size: 24),
          SizedBox(width: 8),
          Text('Create Study Task',
              style:
                  TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Task Name',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'e.g. Chapter 4 Practice Problems',
                  filled: true,
                  fillColor:
                      // @color CreateStudyTaskDialog: UI color styling
                      widget.isDark ? VaultColors.darkBackground : Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                        color: widget.isDark
                            // @color CreateStudyTaskDialog: UI color styling
                            ? VaultColors.darkBorder
                            // @color CreateStudyTaskDialog: UI color styling
                            : Colors.black12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Search Note by Name',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText:
                      'Type to filter notes in real-time (e.g. A, Math)...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          // @button CreateStudyTaskDialog: user tap action
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor:
                      // @color CreateStudyTaskDialog: UI color styling
                      widget.isDark ? VaultColors.darkBackground : Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                        color: widget.isDark
                            // @color CreateStudyTaskDialog: UI color styling
                            ? VaultColors.darkBorder
                            // @color CreateStudyTaskDialog: UI color styling
                            : Colors.black12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Select Associated Note',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color:
                      // @color CreateStudyTaskDialog: UI color styling
                      widget.isDark ? VaultColors.darkBackground : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: widget.isDark
                          // @color CreateStudyTaskDialog: UI color styling
                          ? VaultColors.darkBorder
                          // @color CreateStudyTaskDialog: UI color styling
                          : Colors.black26),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<Map<String, dynamic>>(
                    isExpanded: true,
                    value: currentNote,
                    hint: Text(
                      widget.allNotes.isEmpty
                          ? 'No notes available in feed yet'
                          : 'No notes match "${_searchController.text}"',
                      style: const TextStyle(
                          // @color CreateStudyTaskDialog: UI color styling
                          fontSize: 13, color: VaultColors.mutedText),
                    ),
                    icon: const Icon(Icons.keyboard_arrow_down_rounded,
                        // @color CreateStudyTaskDialog: UI color styling
                        color: VaultColors.terracotta),
                    dropdownColor:
                        // @color CreateStudyTaskDialog: UI color styling
                        widget.isDark ? VaultColors.darkCard : Colors.white,
                    items: filteredNotes.map((note) {
                      final title =
                          note['title']?.toString() ?? 'Untitled Note';
                      final code = note['course_code']?.toString() ??
                          note['subject_code']?.toString() ??
                          'GEN101';
                      final uploader = note['uploader_name']?.toString();
                      return DropdownMenuItem<Map<String, dynamic>>(
                        value: note,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                // @color CreateStudyTaskDialog: UI color styling
                                color: VaultColors.terracotta
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                code,
                                style: const TextStyle(
                                  // @color CreateStudyTaskDialog: UI color styling
                                  color: VaultColors.terracotta,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w500),
                              ),
                            ),
                            if (uploader != null && uploader.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Text(
                                'by @$uploader',
                                style: const TextStyle(
                                    // @color CreateStudyTaskDialog: UI color styling
                                    fontSize: 11, color: VaultColors.mutedText),
                              ),
                            ],
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedNote = val);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          // @button CreateStudyTaskDialog: user tap action
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            // @color CreateStudyTaskDialog: UI color styling
            backgroundColor: VaultColors.forestGreen,
            // @color CreateStudyTaskDialog: UI color styling
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          // @button CreateStudyTaskDialog: user tap action
          onPressed: () {
            final taskTitle = _nameController.text.trim();
            if (taskTitle.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please enter a task name.')),
              );
              return;
            }
            if (currentNote == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content:
                        Text('Please select an uploaded note from the feed.')),
              );
              return;
            }
            widget.onCreateTask(taskTitle, currentNote);
            Navigator.of(context).pop();
          },
          child: const Text('Create Task'),
        ),
      ],
    );
  }
}

// @screen ReportDocumentDialog: ReportDocumentDialog widget
class _ReportDocumentDialog extends StatefulWidget {
  final dynamic resourceId;
  final Dio dio;
  final ScaffoldMessengerState parentMessenger;

  const _ReportDocumentDialog({
    required this.resourceId,
    required this.dio,
    required this.parentMessenger,
  });

  @override
  State<_ReportDocumentDialog> createState() => _ReportDocumentDialogState();
}

class _ReportDocumentDialogState extends State<_ReportDocumentDialog> {
  String _selectedReason = 'inaccurate';
  final _detailsCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _detailsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Report Document'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Help maintain academic quality by reporting issues:',
              // @color ReportDocumentDialog: UI color styling
              style: TextStyle(fontSize: 13, color: VaultColors.mutedText),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedReason,
              decoration: InputDecoration(
                labelText: 'Reason for report',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: const [
                DropdownMenuItem(
                    value: 'inaccurate',
                    child: Text('Inaccurate or Wrong Content')),
                DropdownMenuItem(
                    value: 'inappropriate',
                    child: Text('Inappropriate / Offensive')),
                DropdownMenuItem(
                    value: 'copyright', child: Text('Copyright Infringement')),
                DropdownMenuItem(
                    value: 'broken_file',
                    child: Text('Corrupt or Unreadable File')),
                DropdownMenuItem(value: 'other', child: Text('Other Issue')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _selectedReason = val);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _detailsCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Details / Description',
                hintText: 'Describe the issue...',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          // @button ReportDocumentDialog: user tap action
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            // @color ReportDocumentDialog: UI color styling
            backgroundColor: VaultColors.terracotta,
            // @color ReportDocumentDialog: UI color styling
            foregroundColor: Colors.white,
          ),
          // @button ReportDocumentDialog: user tap action
          onPressed: _submitting
              ? null
              : () async {
                  setState(() => _submitting = true);
                  try {
                    // @api ReportDocumentDialog: backend API request
                    await widget.dio.post<dynamic>('reports/', data: {
                      'resource': widget.resourceId,
                      'reason': _selectedReason,
                      'description': _detailsCtrl.text.trim(),
                    });
                    if (context.mounted) Navigator.of(context).pop();
                    widget.parentMessenger.showSnackBar(
                      const SnackBar(
                          content: Text(
                              'Report submitted. Administrators will review it.')),
                    );
                  } on DioException catch (e) {
                    final msg = extractApiErrorMessage(e.response?.data,
                        fallback: 'Report submission failed.');
                    widget.parentMessenger
                        .showSnackBar(SnackBar(content: Text(msg)));
                  } catch (e) {
                    widget.parentMessenger.showSnackBar(
                        SnackBar(content: Text('Report error: $e')));
                  } finally {
                    if (mounted) setState(() => _submitting = false);
                  }
                },
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      // @color ReportDocumentDialog: UI color styling
                      color: Colors.white, strokeWidth: 2))
              : const Text('Submit Report'),
        ),
      ],
    );
  }
}

// @screen EditDocumentDialog: EditDocumentDialog widget
class _EditDocumentDialog extends StatefulWidget {
  final Map<String, dynamic> resource;
  final Dio dio;
  final ScaffoldMessengerState parentMessenger;
  final VoidCallback onSaved;

  const _EditDocumentDialog({
    required this.resource,
    required this.dio,
    required this.parentMessenger,
    required this.onSaved,
  });

  @override
  State<_EditDocumentDialog> createState() => _EditDocumentDialogState();
}

class _EditDocumentDialogState extends State<_EditDocumentDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _descCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl =
        TextEditingController(text: widget.resource['title']?.toString() ?? '');
    _codeCtrl = TextEditingController(
        text: widget.resource['course_code']?.toString() ?? '');
    _descCtrl = TextEditingController(
        text: widget.resource['description']?.toString() ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _codeCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Document'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Title')),
          TextField(
              controller: _codeCtrl,
              decoration: const InputDecoration(labelText: 'Course Code')),
          TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(labelText: 'Description')),
        ],
      ),
      actions: [
        TextButton(
          // @button EditDocumentDialog: user tap action
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          // @button EditDocumentDialog: user tap action
          onPressed: _saving
              ? null
              : () async {
                  final title = _titleCtrl.text.trim();
                  final code = _codeCtrl.text.trim().toUpperCase();
                  if (title.isEmpty || code.isEmpty) {
                    widget.parentMessenger.showSnackBar(
                      const SnackBar(
                          content:
                              Text('Title and course code cannot be empty.')),
                    );
                    return;
                  }
                  setState(() => _saving = true);
                  try {
                    // @api EditDocumentDialog: backend API request
                    await widget.dio.patch<dynamic>(
                        'resources/${widget.resource['id']}/',
                        data: {
                          'title': title,
                          'course_code': code,
                          'description': _descCtrl.text.trim(),
                        });
                    if (context.mounted) Navigator.pop(context);
                    widget.onSaved();
                    widget.parentMessenger.showSnackBar(
                      const SnackBar(
                          content: Text('Document updated successfully.')),
                    );
                  } on DioException catch (e) {
                    final msg = extractApiErrorMessage(e.response?.data,
                        fallback: 'Update failed.');
                    widget.parentMessenger
                        .showSnackBar(SnackBar(content: Text(msg)));
                  } catch (e) {
                    widget.parentMessenger.showSnackBar(
                        SnackBar(content: Text('Update failed: $e')));
                  } finally {
                    if (mounted) setState(() => _saving = false);
                  }
                },
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Save'),
        ),
      ],
    );
  }
}

// @screen Notifications: NotificationsBellButton widget
class NotificationsBellButton extends ConsumerStatefulWidget {
  const NotificationsBellButton({super.key});

  @override
  ConsumerState<NotificationsBellButton> createState() =>
      _NotificationsBellButtonState();
}

class _NotificationsBellButtonState
    extends ConsumerState<NotificationsBellButton> {
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchUnreadCount();
  }

  Future<void> _fetchUnreadCount() async {
    try {
      final resp = await ref
          .read(dioProvider)
          // @api Notifications: backend API request
          .get<dynamic>('/notifications/unread-count/');
      if (resp.data is Map && mounted) {
        setState(() {
          _unreadCount = (resp.data['unread_count'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (_) {}
  }

  void _openSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _NotificationsSheet(
        dio: ref.read(dioProvider),
        onChanged: _fetchUnreadCount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: 'Notifications',
      child: InkWell(
        // @button Notifications: user tap action
        onTap: _openSheet,
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                // @color Notifications: UI color styling
                color: isDark ? VaultColors.darkCard : VaultColors.softPeach,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    // @color Notifications: UI color styling
                    color: VaultColors.terracotta.withValues(alpha: 0.25)),
              ),
              child: const Icon(Icons.notifications_none_rounded,
                  // @color Notifications: UI color styling
                  size: 18, color: VaultColors.terracotta),
            ),
            if (_unreadCount > 0)
              Positioned(
                right: -3,
                top: -3,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    // @color Notifications: UI color styling
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _unreadCount > 99 ? '99+' : '$_unreadCount',
                    style: const TextStyle(
                        // @color Notifications: UI color styling
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// @screen Notifications: NotificationsSheet widget
class _NotificationsSheet extends StatefulWidget {
  final Dio dio;
  final VoidCallback onChanged;

  const _NotificationsSheet({required this.dio, required this.onChanged});

  @override
  State<_NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<_NotificationsSheet> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // @api Notifications: backend API request
      final resp = await widget.dio.get<dynamic>('/notifications/');
      final list = (resp.data is Map && resp.data['results'] is List)
          ? resp.data['results'] as List<dynamic>
          : (resp.data is List
              ? resp.data as List<dynamic>
              : const <dynamic>[]);
      if (mounted) {
        setState(() {
          _items = list
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAllRead() async {
    try {
      // @api Notifications: backend API request
      await widget.dio.post<dynamic>('/notifications/read-all/');
      widget.onChanged();
      await _load();
    } catch (_) {}
  }

  Future<void> _onTapItem(Map<String, dynamic> item) async {
    final id = (item['id'] as num?)?.toInt();
    if (id != null && item['is_read'] != true) {
      try {
        // @api Notifications: backend API request
        await widget.dio.post<dynamic>('/notifications/$id/read/');
        widget.onChanged();
      } catch (_) {}
    }
    if (item['link_type'] == 'resource' && item['link_id'] != null) {
      try {
        final resId = (item['link_id'] as num).toInt();
        // @api Notifications: backend API request
        final resp = await widget.dio.get<dynamic>('/resources/$resId/');
        if (resp.data is Map && mounted) {
          final res = Map<String, dynamic>.from(resp.data as Map);
          final rawUrl = (res['file_url'] ?? res['file'])?.toString() ?? '';
          if (rawUrl.isNotEmpty) {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ViewerScreen(
                  fileUrl: resolveMediaUrl(rawUrl.trim()),
                  title: res['title']?.toString() ?? 'Document',
                  resourceId: resId,
                  dio: widget.dio,
                ),
              ),
            );
            return;
          }
        }
      } catch (_) {}
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Notifications',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  TextButton(
                    // @button Notifications: user tap action
                    onPressed: _markAllRead,
                    child: const Text('Mark all as read'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _items.isEmpty
                      ? const Center(child: Text('No notifications yet.'))
                      : ListView.builder(
                          itemCount: _items.length,
                          itemBuilder: (ctx, i) {
                            final item = _items[i];
                            final isRead = item['is_read'] == true;
                            final typeLabel =
                                (item['type']?.toString() ?? 'notification')
                                    .replaceAll('_', ' ');
                            final createdAt =
                                (item['created_at']?.toString() ?? '')
                                    .split('T')
                                    .first;
                            return ListTile(
                              tileColor: isRead
                                  ? null
                                  // @color Notifications: UI color styling
                                  : VaultColors.terracotta
                                      .withValues(alpha: 0.08),
                              leading: Icon(
                                isRead
                                    ? Icons.notifications_none
                                    : Icons.notifications_active,
                                color: isRead
                                    // @color Notifications: UI color styling
                                    ? Colors.grey
                                    // @color Notifications: UI color styling
                                    : VaultColors.terracotta,
                              ),
                              title: Text(
                                item['message']?.toString() ?? '',
                                style: TextStyle(
                                    fontWeight: isRead
                                        ? FontWeight.normal
                                        : FontWeight.bold),
                              ),
                              subtitle: Text(createdAt.isNotEmpty
                                  ? '$typeLabel • $createdAt'
                                  : typeLabel),
                              // @button Notifications: user tap action
                              onTap: () => _onTapItem(item),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

// @screen Note Requests: NoteRequestsSheet widget
class _NoteRequestsSheet extends StatefulWidget {
  final Dio dio;
  final String? currentUsername;
  final int? currentUserId;

  const _NoteRequestsSheet(
      {required this.dio, this.currentUsername, this.currentUserId});

  @override
  State<_NoteRequestsSheet> createState() => _NoteRequestsSheetState();
}

class _NoteRequestsSheetState extends State<_NoteRequestsSheet> {
  List<Map<String, dynamic>> _requests = [];
  bool _loading = true;
  final _courseFilterCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _courseFilterCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final params = <String, dynamic>{};
      final c = _courseFilterCtrl.text.trim();
      if (c.isNotEmpty) params['course_code'] = c;
      final resp = await widget.dio
          // @api Note Requests: backend API request
          .get<dynamic>('/note-requests/', queryParameters: params);
      final list = (resp.data is Map && resp.data['results'] is List)
          ? resp.data['results'] as List<dynamic>
          : (resp.data is List
              ? resp.data as List<dynamic>
              : const <dynamic>[]);
      if (mounted) {
        setState(() {
          _requests = list
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _vote(int id) async {
    try {
      // @api Note Requests: backend API request
      await widget.dio.post<dynamic>('/note-requests/$id/vote/');
      await _load();
    } catch (_) {}
  }

  Future<void> _toggleClose(int id, String status) async {
    try {
      final action = status == 'open' ? 'close' : 'reopen';
      // @api Note Requests: backend API request
      await widget.dio.post<dynamic>('/note-requests/$id/$action/');
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Note Requests',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  FilledButton.icon(
                    // @button Note Requests: user tap action
                    onPressed: () async {
                      final created = await showDialog<bool>(
                        context: context,
                        builder: (_) => _RequestNotesDialog(
                          dio: widget.dio,
                          currentUserId: widget.currentUserId,
                        ),
                      );
                      if (created == true) _load();
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Request notes'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: TextField(
                controller: _courseFilterCtrl,
                decoration: InputDecoration(
                  isDense: true,
                  labelText: 'Filter by course code (e.g. CS101)',
                  suffixIcon: IconButton(
                      // @button Note Requests: user tap action
                      icon: const Icon(Icons.search), onPressed: _load),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onSubmitted: (_) => _load(),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _requests.isEmpty
                      ? const Center(child: Text('No note requests yet.'))
                      : ListView.builder(
                          itemCount: _requests.length,
                          itemBuilder: (ctx, i) {
                            final req = _requests[i];
                            final id = (req['id'] as num?)?.toInt() ?? 0;
                            final status = req['status']?.toString() ?? 'open';
                            final votes =
                                (req['vote_count'] as num?)?.toInt() ?? 0;
                            final hasVoted = req['has_voted'] == true;
                            final fulfilledId =
                                (req['fulfilled_resource_id'] as num?)?.toInt();
                            final isOwner = widget.currentUserId != null &&
                                (req['requester_id'] as num?)?.toInt() ==
                                    widget.currentUserId;
                            return Card(
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 6),
                              child: ListTile(
                                title: Text(
                                    '${req['course_code'] ?? ''} • ${req['resource_type'] ?? 'lecture_note'}'),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(req['description']?.toString() ?? ''),
                                    const SizedBox(height: 4),
                                    Text('Status: $status • $votes votes',
                                        style: const TextStyle(fontSize: 11)),
                                    if (fulfilledId != null)
                                      TextButton(
                                        style: TextButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            minimumSize: const Size(0, 28)),
                                        // @button Note Requests: user tap action
                                        onPressed: () async {
                                          try {
                                            final resp = await widget.dio
                                                // @api Note Requests: backend API request
                                                .get<dynamic>(
                                                    '/resources/$fulfilledId/');
                                            if (resp.data is Map &&
                                                context.mounted) {
                                              final res =
                                                  Map<String, dynamic>.from(resp
                                                          .data
                                                      as Map<dynamic, dynamic>);
                                              final rawUrl = (res['file_url'] ??
                                                          res['file'])
                                                      ?.toString() ??
                                                  '';
                                              if (rawUrl.isNotEmpty) {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute<void>(
                                                    builder: (_) =>
                                                        ViewerScreen(
                                                      fileUrl: resolveMediaUrl(
                                                          rawUrl.trim()),
                                                      title: res['title']
                                                              ?.toString() ??
                                                          'Document',
                                                      resourceId: fulfilledId,
                                                      dio: widget.dio,
                                                    ),
                                                  ),
                                                );
                                              }
                                            }
                                          } catch (_) {}
                                        },
                                        child: const Text('View uploaded file',
                                            style: TextStyle(fontSize: 12)),
                                      ),
                                  ],
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!isOwner)
                                      TextButton(
                                        // @button Note Requests: user tap action
                                        onPressed:
                                            hasVoted ? null : () => _vote(id),
                                        child: Text('+1 ($votes)'),
                                      ),
                                    if (isOwner)
                                      TextButton(
                                        // @button Note Requests: user tap action
                                        onPressed: () =>
                                            _toggleClose(id, status),
                                        child: Text(status == 'open'
                                            ? 'Close'
                                            : 'Reopen'),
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
      ),
    );
  }
}

// @screen Note Requests: RequestNotesDialog widget
class _RequestNotesDialog extends StatefulWidget {
  final Dio dio;
  final int? currentUserId;

  const _RequestNotesDialog({required this.dio, this.currentUserId});

  @override
  State<_RequestNotesDialog> createState() => _RequestNotesDialogState();
}

class _RequestNotesDialogState extends State<_RequestNotesDialog> {
  final _courseCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _type = 'lecture_note';
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _courseCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _courseCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    if (code.isEmpty || desc.isEmpty) {
      setState(() => _error = 'Course and description are required.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      // @api Note Requests: backend API request
      final resp = await widget.dio.post<dynamic>('/note-requests/', data: {
        'course_code': code,
        'resource_type': _type,
        'description': desc,
      });
      if (resp.data is Map && resp.data['already_exists'] == true) {
        final existing = resp.data['request'];
        final existingId =
            existing is Map ? (existing['id'] as num?)?.toInt() : null;
        final isOwn = existing is Map &&
            widget.currentUserId != null &&
            (existing['requester_id'] as num?)?.toInt() == widget.currentUserId;
        if (existingId != null && !isOwn) {
          try {
            // @api Note Requests: backend API request
            await widget.dio.post<dynamic>('/note-requests/$existingId/vote/');
          } catch (_) {}
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isOwn
                    ? 'You already have an open request for this.'
                    : 'A request already exists — we added your +1',
              ),
            ),
          );
          Navigator.pop(context, true);
        }
        return;
      }
      if (mounted) Navigator.pop(context, true);
    } on DioException catch (e) {
      final data = e.response?.data;
      setState(() {
        _error = (data is Map && data['detail'] != null)
            ? data['detail'].toString()
            : 'Could not submit request.';
        _submitting = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Request notes'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Autocomplete<Map<String, dynamic>>(
            displayStringForOption: (opt) => '${opt['name']} (${opt['code']})',
            optionsBuilder: (val) async {
              final q = val.text.trim();
              _courseCtrl.text = q;
              if (q.isEmpty) {
                return const Iterable<Map<String, dynamic>>.empty();
              }
              try {
                final resp = await widget.dio
                    // @api Note Requests: backend API request
                    .get<dynamic>('/courses/', queryParameters: {'search': q});
                final list = (resp.data is Map && resp.data['results'] is List)
                    ? resp.data['results'] as List<dynamic>
                    : (resp.data is List
                        ? resp.data as List<dynamic>
                        : const <dynamic>[]);
                return list
                    .whereType<Map<dynamic, dynamic>>()
                    .map((e) => Map<String, dynamic>.from(e));
              } catch (_) {
                return const Iterable<Map<String, dynamic>>.empty();
              }
            },
            onSelected: (opt) =>
                _courseCtrl.text = opt['code']?.toString() ?? '',
            fieldViewBuilder: (ctx, ctrl, focus, onSub) => TextField(
              controller: ctrl,
              focusNode: focus,
              decoration:
                  const InputDecoration(labelText: 'Course (e.g. CS101)'),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Resource Type'),
            items: const [
              DropdownMenuItem(
                  value: 'lecture_note', child: Text('Lecture Notes')),
              DropdownMenuItem(value: 'past_paper', child: Text('Past Paper')),
              DropdownMenuItem(value: 'assignment', child: Text('Assignment')),
              DropdownMenuItem(value: 'syllabus', child: Text('Syllabus')),
            ],
            onChanged: (v) => setState(() => _type = v ?? 'lecture_note'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!,
                // @color Note Requests: UI color styling
                style: const TextStyle(color: Colors.red, fontSize: 12)),
          ],
        ],
      ),
      actions: [
        TextButton(
            // @button Note Requests: user tap action
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel')),
        FilledButton(
          // @button Note Requests: user tap action
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Submit'),
        ),
      ],
    );
  }
}

// @screen Points & Leaderboard: PointsAndLeaderboardCard widget
class _PointsAndLeaderboardCard extends StatefulWidget {
  final Dio dio;
  final String department;

  const _PointsAndLeaderboardCard(
      {required this.dio, required this.department});

  @override
  State<_PointsAndLeaderboardCard> createState() =>
      _PointsAndLeaderboardCardState();
}

class _PointsAndLeaderboardCardState extends State<_PointsAndLeaderboardCard> {
  int _totalPoints = 0;
  List<Map<String, dynamic>> _events = [];
  List<Map<String, dynamic>> _leaders = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // @api Points & Leaderboard: backend API request
      final meResp = await widget.dio.get<dynamic>('/points/me/');
      // @api Points & Leaderboard: backend API request
      final lbResp = await widget.dio.get<dynamic>('/points/leaderboard/',
          queryParameters: {'department': widget.department});
      if (mounted) {
        setState(() {
          if (meResp.data is Map) {
            _totalPoints = (meResp.data['total_points'] as num?)?.toInt() ?? 0;
            final ev = meResp.data['events'];
            if (ev is List) {
              _events = ev
                  .whereType<Map<dynamic, dynamic>>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList();
            }
          }
          final lbList = (lbResp.data is Map && lbResp.data['leaders'] is List)
              ? lbResp.data['leaders'] as List<dynamic>
              : (lbResp.data is List
                  ? lbResp.data as List<dynamic>
                  : const <dynamic>[]);
          _leaders = lbList
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // @color Points & Leaderboard: UI color styling
        color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: isDark
                // @color Points & Leaderboard: UI color styling
                ? VaultColors.darkBorder
                // @color Points & Leaderboard: UI color styling
                : Colors.black.withValues(alpha: 0.06)),
      ),
      child: _loading
          ? const Center(
              child: Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator()))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.emoji_events_outlined,
                        // @color Points & Leaderboard: UI color styling
                        color: VaultColors.terracotta, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('My Points: $_totalPoints',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                        icon: const Icon(Icons.refresh, size: 18),
                        // @button Points & Leaderboard: user tap action
                        onPressed: _load),
                  ],
                ),
                if (_events.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  const Text('Recent Activity',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ..._events.take(5).map((e) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('+${e['points']} • ${e['reason'] ?? ''}',
                            style: const TextStyle(fontSize: 12)),
                      )),
                ],
                const SizedBox(height: 12),
                Text('Top contributors (${widget.department})',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                if (_leaders.isEmpty)
                  const Text('No contributors yet.',
                      style: TextStyle(fontSize: 12))
                else
                  ..._leaders.take(5).toList().asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final u = entry.value;
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Text('#$idx ',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                          Expanded(
                              child: Text('${u['name'] ?? ''}',
                                  style: const TextStyle(fontSize: 12))),
                          Text('${u['points'] ?? 0} pts',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}

// @screen Lecture Audio: LectureAudioToNotesSheet widget
class _LectureAudioToNotesSheet extends StatefulWidget {
  final dynamic aiService;
  final Dio? dio;

  const _LectureAudioToNotesSheet({required this.aiService, this.dio});

  @override
  State<_LectureAudioToNotesSheet> createState() =>
      _LectureAudioToNotesSheetState();
}

class _LectureAudioToNotesSheetState extends State<_LectureAudioToNotesSheet> {
  bool _permissionConfirmed = false;
  bool _processing = false;
  String? _fileName;
  Uint8List? _audioBytes;
  String _mimeType = 'audio/mp4';
  String? _error;
  bool _reviewReady = false;
  final _transcriptCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _transcriptCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAudio() async {
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['m4a', 'mp3', 'wav', 'aac', 'ogg'],
      );
      if (res.isEmpty) return;
      final file = res.first;
      final bytes = await file.readAsBytes();
      final ext = (file.extension ?? 'm4a').toLowerCase();
      final mime = switch (ext) {
        'mp3' => 'audio/mpeg',
        'wav' => 'audio/wav',
        'aac' => 'audio/aac',
        'ogg' => 'audio/ogg',
        _ => 'audio/mp4',
      };
      if (mounted) {
        setState(() {
          _fileName = file.name;
          _audioBytes = bytes;
          _mimeType = mime;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not pick audio: $e');
    }
  }

  Future<void> _processAudio() async {
    if (!_permissionConfirmed) {
      setState(() => _error = 'Please confirm teacher permission first.');
      return;
    }
    if (_audioBytes == null || _audioBytes!.isEmpty) {
      setState(() => _error = 'Please select an audio file first.');
      return;
    }
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      const maxDirectBytes = 5 * 1024 * 1024;
      final bytes = _audioBytes!;
      final List<Uint8List> segments = [];
      if (bytes.length > maxDirectBytes && widget.dio != null) {
        final form = FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes,
              filename: _fileName ?? 'lecture.m4a'),
        });
        final splitResp =
            // @api Lecture Audio: backend API request
            await widget.dio!.post<dynamic>('ai/split-audio/', data: form);
        final rawSegs = splitResp.data is Map
            ? (splitResp.data['segments'] as List? ?? const <dynamic>[])
            : const <dynamic>[];
        for (final s in rawSegs) {
          if (s is String && s.isNotEmpty) {
            segments.add(base64Decode(s));
          }
        }
      }
      if (segments.isEmpty) {
        segments.add(bytes);
      }
      final transcripts = <String>[];
      final notesList = <String>[];
      for (final part in segments) {
        final out = (await widget.aiService.transcribeAndStructureLectureAudio(
          bytes: part,
          mimeType: _mimeType,
        )) as Map<String, String>;
        if ((out['transcript'] ?? '').isNotEmpty) {
          transcripts.add(out['transcript']!);
        }
        if ((out['notes'] ?? '').isNotEmpty) notesList.add(out['notes']!);
      }
      if (mounted) {
        setState(() {
          _transcriptCtrl.text = transcripts.join('\n\n');
          _notesCtrl.text = notesList.join('\n\n');
          _reviewReady = true;
          _processing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _processing = false;
          _error = 'Audio processing failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Lecture Audio to Notes',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              if (!_reviewReady) ...[
                CheckboxListTile(
                  value: _permissionConfirmed,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    "I have the teacher's permission to record this lecture.",
                    style: TextStyle(fontSize: 13),
                  ),
                  onChanged: (v) =>
                      setState(() => _permissionConfirmed = v ?? false),
                ),
                OutlinedButton.icon(
                  // @button Lecture Audio: user tap action
                  onPressed: _processing ? null : _pickAudio,
                  icon: const Icon(Icons.audiotrack_outlined),
                  label:
                      Text(_fileName ?? 'Pick Audio (m4a, mp3, wav, aac, ogg)'),
                ),
                const SizedBox(height: 10),
                if (_error != null)
                  Text(_error!,
                      // @color Lecture Audio: UI color styling
                      style: const TextStyle(color: Colors.red, fontSize: 12)),
                const SizedBox(height: 8),
                FilledButton(
                  // @button Lecture Audio: user tap action
                  onPressed: (_processing ||
                          !_permissionConfirmed ||
                          _audioBytes == null)
                      ? null
                      : _processAudio,
                  child: _processing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Transcribe & Generate Notes'),
                ),
              ] else ...[
                const Text('Review & Edit before Publishing',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextField(
                  controller: _transcriptCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      labelText: 'Transcript', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 6,
                  decoration: const InputDecoration(
                      labelText: 'Structured Notes',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  // @button Lecture Audio: user tap action
                  onPressed: () {
                    Navigator.pop(context, {
                      'transcript': _transcriptCtrl.text.trim(),
                      'notes': _notesCtrl.text.trim(),
                      'recording_permission_confirmed': true,
                    });
                  },
                  child: const Text('Publish as Lecture Note'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// @screen Lecture Video: LectureVideoToTranscriptSheet widget
class _LectureVideoToTranscriptSheet extends StatefulWidget {
  final dynamic aiService;
  final Dio dio;

  const _LectureVideoToTranscriptSheet(
      {required this.aiService, required this.dio});

  @override
  State<_LectureVideoToTranscriptSheet> createState() =>
      _LectureVideoToTranscriptSheetState();
}

class _LectureVideoToTranscriptSheetState
    extends State<_LectureVideoToTranscriptSheet> {
  bool _permissionConfirmed = false;
  bool _processing = false;
  bool _reviewReady = false;
  bool _cachedHit = false;
  String _style = 'roman_urdu';
  String _stepLabel = '';
  double _uploadProgress = 0.0;
  String? _fileName;
  String? _videoPath;
  Uint8List? _videoBytes;
  String? _error;

  int _remaining = 3;
  int _limit = 3;
  bool _isExempt = false;
  String? _nextAvailableAt;
  bool _globalAvailable = true;

  CancelToken? _cancelToken;
  final _transcriptCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadQuota();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _transcriptCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadQuota() async {
    try {
      // @api Lecture Video: backend API request
      final resp = await widget.dio.get<dynamic>('ai/video-quota/');
      if (resp.data is Map && mounted) {
        final d = resp.data as Map<dynamic, dynamic>;
        setState(() {
          _remaining = (d['remaining'] as num?)?.toInt() ?? 3;
          _limit = (d['limit'] as num?)?.toInt() ?? 3;
          _isExempt = d['is_exempt'] == true;
          _nextAvailableAt = d['next_available_at']?.toString();
          _globalAvailable = d['global_available'] != false;
        });
      }
    } catch (_) {}
  }

  Future<void> _pickVideo() async {
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp4', 'mov', 'mkv', 'webm', '3gp'],
      );
      if (res.isEmpty) return;
      final file = res.first;
      final fileSize = await file.length();
      if (fileSize != null && fileSize > 500 * 1024 * 1024) {
        if (mounted) setState(() => _error = 'Video exceeds 500 MB limit.');
        return;
      }
      final String? path = !kIsWeb ? file.path : null;
      final Uint8List? bytes = path == null ? await file.readAsBytes() : null;
      if (mounted) {
        setState(() {
          _fileName = file.name;
          _videoPath = path;
          _videoBytes = bytes;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not pick video: $e');
    }
  }

  Future<void> _processVideo() async {
    if (!_permissionConfirmed || (_videoBytes == null && _videoPath == null)) return;
    _cancelToken = CancelToken();
    setState(() {
      _processing = true;
      _error = null;
      _stepLabel = 'Uploading video';
      _uploadProgress = 0.0;
    });
    int? vtId;
    try {
      final form = FormData.fromMap({
        'file': _videoPath != null
            ? await MultipartFile.fromFile(_videoPath!, filename: _fileName ?? 'lecture.mp4')
            : MultipartFile.fromBytes(_videoBytes!, filename: _fileName ?? 'lecture.mp4'),
        'transcript_style': _style,
      });
      // @api Lecture Video: backend API request
      final resp = await widget.dio.post<dynamic>(
        'ai/video-to-audio/',
        data: form,
        options: Options(
          sendTimeout: const Duration(minutes: 5),
          receiveTimeout: const Duration(minutes: 5),
        ),
        cancelToken: _cancelToken,
        onSendProgress: (sent, total) {
          if (mounted && total > 0) {
            setState(() {
              _uploadProgress = sent / total;
              _stepLabel = sent >= total
                  ? 'Extracting audio'
                  : 'Uploading video (${(sent * 100 / total).round()}%)';
            });
          }
        },
      );
      final data = resp.data is Map
          ? resp.data as Map<dynamic, dynamic>
          : const <dynamic, dynamic>{};
      vtId = (data['video_transcript_id'] as num?)?.toInt();

      if (data['cached'] == true) {
        if (mounted) {
          setState(() {
            _transcriptCtrl.text = data['transcript']?.toString() ?? '';
            _cachedHit = true;
            _reviewReady = true;
            _processing = false;
            _stepLabel = 'Done';
          });
        }
        return;
      }

      if (mounted) setState(() => _stepLabel = 'Transcribing');
      final audioB64 = data['audio_base64']?.toString() ?? '';
      final mime = data['mime_type']?.toString() ?? 'audio/mp4';
      final audioBytes = base64Decode(audioB64);
      debugPrint('[LectureVideo] Extracted audio: ${audioBytes.length} bytes ($mime), style=$_style, vtId=$vtId');

      final transcript = (await widget.aiService.transcribeLectureAudio(
        audioBytes: audioBytes,
        mimeType: mime,
        style: _style,
      )) as String;
      debugPrint('[LectureVideo] Transcription succeeded: ${transcript.length} chars');

      if (vtId != null) {
        await widget.dio
            // @api Lecture Video: backend API request
            .post<dynamic>('ai/video-transcripts/$vtId/complete/', data: {
          'transcript': transcript,
          'engine': 'gemini',
        });
      }
      if (mounted) {
        setState(() {
          _transcriptCtrl.text = transcript;
          _cachedHit = false;
          _reviewReady = true;
          _processing = false;
          _stepLabel = 'Done';
        });
      }
    } catch (e, st) {
      debugPrint('[LectureVideo] Error: $e\n$st');
      if (vtId != null) {
        try {
          // @api Lecture Video: backend API request
          await widget.dio.post<dynamic>('ai/video-transcripts/$vtId/fail/');
        } catch (_) {}
      }
      if (mounted) {
        String msg = 'Transcription failed: $e';
        if (e is DioException) {
          final d = e.response?.data;
          if (d is Map && d['detail'] != null) {
            msg = d['detail'].toString();
          }
        }
        setState(() {
          _processing = false;
          _error = msg;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final quotaBlocked = (!_isExempt && _remaining <= 0) || !_globalAvailable;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Lecture Video to Transcript',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(
                _isExempt
                    ? 'Admin: exempt from per-student quota'
                    : '$_remaining of $_limit video transcripts left${_nextAvailableAt != null ? ' · next at $_nextAvailableAt' : ''}',
                style:
                    // @color Lecture Video: UI color styling
                    const TextStyle(fontSize: 12, color: VaultColors.mutedText),
              ),
              const SizedBox(height: 10),
              if (!_reviewReady) ...[
                Wrap(
                  spacing: 6,
                  children: [
                    for (final entry in const [
                      ('roman_urdu', 'Roman Urdu'),
                      ('urdu_script', 'Urdu script'),
                      ('english', 'English'),
                    ])
                      ChoiceChip(
                        label: Text(entry.$2,
                            style: const TextStyle(fontSize: 12)),
                        selected: _style == entry.$1,
                        onSelected: _processing
                            ? null
                            : (_) => setState(() => _style = entry.$1),
                      ),
                  ],
                ),
                CheckboxListTile(
                  value: _permissionConfirmed,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'I have permission to share this lecture video.',
                    style: TextStyle(fontSize: 13),
                  ),
                  onChanged: _processing
                      ? null
                      : (v) =>
                          setState(() => _permissionConfirmed = v ?? false),
                ),
                OutlinedButton.icon(
                  // @button Lecture Video: user tap action
                  onPressed: (_processing || quotaBlocked) ? null : _pickVideo,
                  icon: const Icon(Icons.videocam_outlined),
                  label: Text(_fileName ??
                      'Pick Video (.mp4, .mov, .mkv, .webm, .3gp)'),
                ),
                if (_processing) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                      value: _stepLabel.startsWith('Uploading')
                          ? _uploadProgress
                          : null),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_stepLabel, style: const TextStyle(fontSize: 12)),
                      TextButton(
                        // @button Lecture Video: user tap action
                        onPressed: () {
                          _cancelToken?.cancel('Cancelled by user');
                          setState(() => _processing = false);
                        },
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!,
                      // @color Lecture Video: UI color styling
                      style: const TextStyle(color: Colors.red, fontSize: 12)),
                ],
                const SizedBox(height: 10),
                FilledButton(
                  // @button Lecture Video: user tap action
                  onPressed: (_processing || !_permissionConfirmed || (_videoBytes == null && _videoPath == null) || quotaBlocked)
                      ? null
                      : _processVideo,
                  child: const Text('Extract & Transcribe'),
                ),
              ] else ...[
                if (_cachedHit)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Text('Already transcribed earlier — no AI used',
                        // @color Lecture Video: UI color styling
                        style: TextStyle(fontSize: 12, color: Colors.green)),
                  ),
                Directionality(
                  textDirection: _style == 'urdu_script'
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: TextField(
                    controller: _transcriptCtrl,
                    maxLines: 8,
                    decoration: const InputDecoration(
                        labelText: 'Transcript (Editable)',
                        border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton.icon(
                      // @button Lecture Video: user tap action
                      onPressed: () {
                        Clipboard.setData(
                            ClipboardData(text: _transcriptCtrl.text));
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied')));
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        // @button Lecture Video: user tap action
                        onPressed: () {
                          Navigator.pop(context, {
                            'transcript': _transcriptCtrl.text.trim(),
                            'recording_permission_confirmed': true,
                          });
                        },
                        child: const Text('Publish as Lecture Note'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
