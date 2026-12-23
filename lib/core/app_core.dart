import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:academia_sync/core/app_logger.dart';

export 'package:academia_sync/core/app_logger.dart';

// ============================================================================
// DESIGN SYSTEM & PALETTE (From User UI Spec)
// ============================================================================
/// [THEME & COLORS] Global color palette used across Dashboard, Feed, Settings, and AI Hub.
/// Edit these constants to restyle primary accents, cards, and dark/light backgrounds app-wide.
class VaultColors {
  // Brand Palette
  // @color App: UI color styling
  static const Color charcoal = Color(0xFF232B38);
  // @color App: UI color styling
  static const Color cream = Color(0xFFFBF6EE);
  // @color App: UI color styling
  static const Color creamCard = Color(0xFFFFFFFF);
  // @color App: UI color styling
  static const Color softPeach = Color(0xFFF6ECE3);
  // @color App: UI color styling
  static const Color lightBlue = Color(0xFFDDEBF8);
  // @color App: UI color styling
  static const Color terracotta = Color(0xFFD46849);
  // @color App: UI color styling
  static const Color terracottaSoft = Color(0xFFF7EBE4);
  // @color App: UI color styling
  static const Color forestGreen = Color(0xFF28533F);
  // @color App: UI color styling
  static const Color amberOrange = Color(0xFFE89242);
  // @color App: UI color styling
  static const Color mutedText = Color(0xFF8A94A6);

  // Dark Theme
  // @color App: UI color styling
  static const Color darkBackground = Color(0xFF141922);
  // @color App: UI color styling
  static const Color darkCard = Color(0xFF1E2633);
  // @color App: UI color styling
  static const Color darkCardElevated = Color(0xFF273142);
  // @color App: UI color styling
  static const Color darkBorder = Color(0xFF333E50);
}

// -------------------------------------------------------------
// Academic Departments & Semesters
// -------------------------------------------------------------
const List<String> kAvailableDepartments = [
  'Computer Science',
  'Artificial Intelligence',
  'IT',
  'SE',
  'BBA',
  'IR',
];

const List<String> kAvailableSemesters = [
  'Semester 1',
  'Semester 2',
  'Semester 3',
  'Semester 4',
  'Semester 5',
  'Semester 6',
  'Semester 7',
  'Semester 8',
];

String normalizeDepartment(String? dept) {
  if (dept == null || dept.isEmpty) return 'Computer Science';
  final d = dept.trim();
  if (d.toLowerCase() == 'it' || d.toLowerCase() == 'information technology') {
    return 'IT';
  }
  if (d.toLowerCase() == 'artificial intelligence' || d.toLowerCase() == 'ai') {
    return 'Artificial Intelligence';
  }
  if (d.toLowerCase() == 'computer science' || d.toLowerCase() == 'cs') {
    return 'Computer Science';
  }
  if (d.toLowerCase() == 'se' || d.toLowerCase() == 'software engineering') {
    return 'SE';
  }
  if (d.toLowerCase() == 'bba') {
    return 'BBA';
  }
  if (d.toLowerCase() == 'ir' || d.toLowerCase() == 'international relations') {
    return 'IR';
  }
  return kAvailableDepartments.contains(d) ? d : 'Computer Science';
}

String getDepartmentLogo(String? dept) {
  final d = normalizeDepartment(dept);
  switch (d) {
    case 'Computer Science':
      return 'assets/images/cs_dept_logo.jpg';
    case 'Artificial Intelligence':
      return 'assets/images/ai_dept_logo.jpg';
    case 'IT':
      return 'assets/images/it_dept_logo.jpg';
    default:
      return 'assets/images/cs_dept_logo.jpg';
  }
}

String normalizeSemester(String? sem) {
  if (sem == null || sem.isEmpty) return 'Semester 1';
  final s = sem.trim();
  if (kAvailableSemesters.contains(s)) return s;
  for (int i = 1; i <= 8; i++) {
    if (s == '$i' ||
        s.toLowerCase() == 'semester $i' ||
        s.toLowerCase().contains('sem $i') ||
        s.toLowerCase().contains('semester$i')) {
      return 'Semester $i';
    }
  }
  return 'Semester 1';
}

// -------------------------------------------------------------
// Base URL Detection & Media Helper
// -------------------------------------------------------------
String getApiBaseUrl() {
  final configuredUrl = dotenv.isInitialized ? dotenv.env['API_BASE_URL'] : null;
  if (configuredUrl != null && configuredUrl.trim().isNotEmpty) {
    String normalized = configuredUrl.trim();
    if (!kIsWeb) {
      try {
        if (Platform.isAndroid && (normalized.contains('127.0.0.1') || normalized.contains('localhost'))) {
          normalized = normalized.replaceAll('127.0.0.1', '10.0.2.2').replaceAll('localhost', '10.0.2.2');
        }
      } catch (_) {}
    }
    if (normalized.endsWith('/api/')) return normalized;
    if (normalized.endsWith('/api')) return '$normalized/';
    return '$normalized/api/';
  }

  if (kIsWeb) {
    return 'http://127.0.0.1:8000/api/';
  }

  try {
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:8000/api/';
    }
  } catch (_) {}

  return 'http://127.0.0.1:8000/api/';
}

String resolveMediaUrl(String rawUrl) {
  if (rawUrl.isEmpty) return '';
  final base = getApiBaseUrl().replaceAll('/api/', '');
  if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
    final parsed = Uri.tryParse(rawUrl);
    final baseUri = Uri.tryParse(base);
    if (parsed != null &&
        baseUri != null &&
        (parsed.host == '127.0.0.1' || parsed.host == 'localhost') &&
        baseUri.host.isNotEmpty &&
        baseUri.host != '127.0.0.1' &&
        baseUri.host != 'localhost') {
      return parsed.replace(scheme: baseUri.scheme, host: baseUri.host, port: baseUri.port).toString();
    }
    return rawUrl;
  }
  return '$base${rawUrl.startsWith('/') ? '' : '/'}$rawUrl';
}

Future<void> launchDownloadUrl(BuildContext context, String rawUrl) async {
  try {
    final fullUrl = resolveMediaUrl(rawUrl);
    final uri = Uri.parse(fullUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open file URL: $fullUrl')),
        );
      }
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Download failed: $e')),
      );
    }
  }
}

// -------------------------------------------------------------
// API Error Extraction Helper
// -------------------------------------------------------------
String extractApiErrorMessage(dynamic rawData, {String fallback = 'An error occurred.'}) {
  if (rawData == null) return fallback;

  dynamic data = rawData;
  if (data is String) {
    try {
      final decoded = jsonDecode(data);
      if (decoded != null) {
        data = decoded;
      }
    } catch (_) {}
  }

  if (data is String) {
    final str = data.trim();
    return str.isNotEmpty ? str : fallback;
  }

  const genericMessages = {
    'validation error in registration details.',
    'validation error in admin registration details.',
    'validation failed.',
    'validation error.',
    'bad request',
  };

  if (data is Map) {
    final errors = data['errors'];
    if (errors is Map) {
      for (final entry in errors.entries) {
        final val = entry.value;
        if (val is List && val.isNotEmpty) {
          final text = val.first.toString().trim();
          if (text.isNotEmpty) return text;
        } else if (val is String && val.trim().isNotEmpty) {
          return val.trim();
        }
      }
    } else if (errors is List && errors.isNotEmpty) {
      return errors.first.toString().trim();
    } else if (errors is String && errors.trim().isNotEmpty) {
      return errors.trim();
    }

    for (final key in [
      'email',
      'password',
      'student_id',
      'username',
      'first_name',
      'last_name',
      'department',
      'semester',
      'otp',
      'code',
      'file',
      'title',
      'non_field_errors',
    ]) {
      final val = data[key];
      if (val is List && val.isNotEmpty) {
        final text = val.first.toString().trim();
        if (text.isNotEmpty) return text;
      } else if (val is String && val.trim().isNotEmpty) {
        return val.trim();
      }
    }

    final msg = data['message']?.toString().trim();
    if (msg != null && msg.isNotEmpty && !genericMessages.contains(msg.toLowerCase())) {
      return msg;
    }

    final detail = data['detail']?.toString().trim();
    if (detail != null && detail.isNotEmpty && !genericMessages.contains(detail.toLowerCase())) {
      return detail;
    }

    final error = data['error']?.toString().trim();
    if (error != null && error.isNotEmpty && !genericMessages.contains(error.toLowerCase())) {
      return error;
    }

    if (msg != null && msg.isNotEmpty) return msg;
    if (detail != null && detail.isNotEmpty) return detail;
  } else if (data is List && data.isNotEmpty) {
    return data.first.toString().trim();
  }

  return fallback;
}

// -------------------------------------------------------------
// Theme Provider with Persistence
// -------------------------------------------------------------
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  static const _prefKey = 'app_theme_mode';

  ThemeModeNotifier() : super(ThemeMode.light) {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isDark = prefs.getBool(_prefKey);
      if (isDark != null) {
        state = isDark ? ThemeMode.dark : ThemeMode.light;
      }
    } catch (_) {}
  }

  Future<void> toggleTheme([bool? forceDark]) async {
    final newMode = forceDark != null
        ? (forceDark ? ThemeMode.dark : ThemeMode.light)
        : (state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light);
    state = newMode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, newMode == ThemeMode.dark);
    } catch (_) {}
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

// -------------------------------------------------------------
// Authentication Services & Providers
// -------------------------------------------------------------
class AuthService {
  static const _tokenKey = 'jwt_access_token';
  static const _refreshTokenKey = 'jwt_refresh_token';
  static const _userKey = 'user_data';
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  Future<void> saveTokens({required String access, String? refresh}) async {
    try {
      await _secureStorage.write(key: _tokenKey, value: access);
      if (refresh != null && refresh.isNotEmpty) {
        await _secureStorage.write(key: _refreshTokenKey, value: refresh);
      }
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, access);
      if (refresh != null && refresh.isNotEmpty) {
        await prefs.setString(_refreshTokenKey, refresh);
      }
    }
  }

  Future<void> saveToken(String token) async => saveTokens(access: token);

  Future<String?> getToken() async {
    try {
      final val = await _secureStorage.read(key: _tokenKey);
      if (val != null) return val;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<String?> getRefreshToken() async {
    try {
      final val = await _secureStorage.read(key: _refreshTokenKey);
      if (val != null) return val;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_refreshTokenKey);
  }

  Future<void> saveUser(String userJson) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, userJson);
    } catch (_) {}
  }

  Future<String?> getUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_userKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    try {
      await _secureStorage.delete(key: _tokenKey);
      await _secureStorage.delete(key: _refreshTokenKey);
      await _secureStorage.delete(key: _userKey);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_userKey);
  }
}

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final authExpiredSignalProvider = Provider<StreamController<void>>((ref) {
  final controller = StreamController<void>.broadcast();
  ref.onDispose(controller.close);
  return controller;
});

final dioProvider = Provider<Dio>((ref) {
  final authService = ref.watch(authServiceProvider);
  final authExpiredSignal = ref.watch(authExpiredSignalProvider);
  final baseUrl = getApiBaseUrl();
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      // Disable HTTP keep-alive on non-web platforms to prevent stale socket reuse
      // ("Connection closed before full header was received") with ngrok / Django runserver
      // after long Firebase AI calls.
      persistentConnection: kIsWeb,
      headers: <String, dynamic>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (baseUrl.toLowerCase().contains('ngrok')) 'ngrok-skip-browser-warning': 'true',
      },
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await authService.getToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
      onError: (DioException e, handler) async {
        if (e.response?.statusCode == 401) {
          final path = e.requestOptions.path;
          if (!path.contains('auth/login') &&
              !path.contains('auth/token/refresh') &&
              !path.contains('auth/send-otp') &&
              !path.contains('auth/verify-otp-register') &&
              !path.contains('auth/register-admin')) {
            final refreshToken = await authService.getRefreshToken();
            if (refreshToken != null && refreshToken.isNotEmpty) {
              try {
                final refreshDio = Dio(
                  BaseOptions(
                    baseUrl: getApiBaseUrl(),
                    connectTimeout: const Duration(seconds: 20),
                    receiveTimeout: const Duration(seconds: 20),
                    persistentConnection: kIsWeb,
                    headers: <String, dynamic>{
                      'Content-Type': 'application/json',
                      'Accept': 'application/json',
                      if (baseUrl.toLowerCase().contains('ngrok')) 'ngrok-skip-browser-warning': 'true',
                    },
                  ),
                );
                // @api App: backend API request
                final refreshRes = await refreshDio.post<dynamic>(
                  'auth/token/refresh/',
                  data: {'refresh': refreshToken},
                );

                if (refreshRes.statusCode == 200 && refreshRes.data is Map) {
                  final refreshData = refreshRes.data as Map<String, dynamic>;
                  final nestedData = refreshData['data'] is Map ? refreshData['data'] as Map<String, dynamic> : null;
                  final newAccess = (refreshData['access'] ?? nestedData?['access'])?.toString();
                  final newRefresh = (refreshData['refresh'] ?? nestedData?['refresh'])?.toString();

                  if (newAccess != null && newAccess.isNotEmpty) {
                    await authService.saveTokens(
                      access: newAccess,
                      refresh: newRefresh ?? refreshToken,
                    );

                    final reqOptions = e.requestOptions;
                    reqOptions.headers['Authorization'] = 'Bearer $newAccess';
                    final retryResponse = await dio.fetch<dynamic>(reqOptions);
                    return handler.resolve(retryResponse);
                  }
                }
              } catch (_) {}
            }
            await authService.clear();
            if (!authExpiredSignal.isClosed) {
              authExpiredSignal.add(null);
            }
          }
        } else {
          AppLogger.warning(
            'HTTP',
            '${e.requestOptions.method} ${e.requestOptions.path} failed (${e.response?.statusCode ?? e.type.name})',
          );
        }
        return handler.next(e);
      },
    ),
  );

  return dio;
});

class AuthUser {
  final int id;
  final String email;
  final String username;
  final String firstName;
  final String lastName;
  final String department;
  final String semester;
  final String studentId;
  final String role;
  final bool isApproved;
  final bool isSuperuser;
  final bool isAuthenticated;

  const AuthUser({
    required this.id,
    required this.email,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.department,
    this.semester = 'Semester 1',
    required this.studentId,
    required this.role,
    required this.isApproved,
    this.isSuperuser = false,
    required this.isAuthenticated,
  });

  factory AuthUser.unauthenticated() {
    return const AuthUser(
      id: 0,
      email: '',
      username: '',
      firstName: '',
      lastName: '',
      department: 'Computer Science',
      semester: 'Semester 1',
      studentId: '',
      role: 'guest',
      isApproved: false,
      isAuthenticated: false,
    );
  }

  String get displayName {
    final full = '$firstName $lastName'.trim();
    return full.isNotEmpty ? full : (username.isNotEmpty ? username : email);
  }

  bool get isAdmin => ((role.toLowerCase() == 'admin') && isApproved) || isSuperuser;
}

class UserNotifier extends StateNotifier<AuthUser> {
  final AuthService _authService;
  final Dio _dio;
  StreamSubscription<void>? _authExpiredSub;

  UserNotifier(this._authService, this._dio, [Stream<void>? authExpiredStream]) : super(AuthUser.unauthenticated()) {
    if (authExpiredStream != null) {
      _authExpiredSub = authExpiredStream.listen((_) {
        if (mounted) {
          state = AuthUser.unauthenticated();
        }
      });
    }
    checkAuthStatus();
  }

  @override
  void dispose() {
    _authExpiredSub?.cancel();
    super.dispose();
  }

  Future<void> checkAuthStatus() async {
    final token = await _authService.getToken();
    final cachedUserJson = await _authService.getUser();
    if (cachedUserJson != null && cachedUserJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(cachedUserJson) as Map<String, dynamic>;
        state = _parseUser(decoded);
      } catch (_) {}
    }

    if (token != null && token.isNotEmpty) {
      try {
        // @api App: backend API request
        final res = await _dio.get<dynamic>('auth/profile/');
        if (res.statusCode == 200 && res.data != null) {
          final data = res.data is Map ? res.data as Map<String, dynamic> : <String, dynamic>{};
          final userData = (data['user'] ?? data['data']?['user'] ?? data['data'] ?? data) as Map<String, dynamic>;
          await _authService.saveUser(jsonEncode(userData));
          state = _parseUser(userData);
          return;
        }
      } catch (_) {
        if (cachedUserJson == null) {
          await _authService.clear();
        }
      }
    } else {
      state = AuthUser.unauthenticated();
    }
  }

  AuthUser _parseUser(Map<String, dynamic> data) {
    return AuthUser(
      id: (data['id'] as num?)?.toInt() ?? 1,
      email: data['email']?.toString() ?? '',
      username: data['username']?.toString() ?? '',
      firstName: data['first_name']?.toString() ?? '',
      lastName: data['last_name']?.toString() ?? '',
      department: normalizeDepartment(data['department']?.toString()),
      semester: normalizeSemester(data['semester']?.toString()),
      studentId: data['student_id']?.toString() ?? data['university_id']?.toString() ?? '',
      role: data['role']?.toString() ?? 'student',
      isApproved: data['is_approved'] == true || data['is_approved'] == 1,
      isSuperuser: data['is_superuser'] == true || data['is_superuser'] == 1,
      isAuthenticated: true,
    );
  }

  Future<Map<String, dynamic>> login(String usernameOrEmail, String password) async {
    try {
      // @api App: backend API request
      final res = await _dio.post<dynamic>('auth/login/', data: {
        'username': usernameOrEmail,
        'email': usernameOrEmail,
        'password': password,
      });

      if (res.statusCode == 200 && res.data != null) {
        final data = res.data as Map<String, dynamic>;
        final access = data['access'] ?? data['data']?['access'] ?? data['token'] ?? data['tokens']?['access'];
        final refresh = data['refresh'] ?? data['data']?['refresh'] ?? data['tokens']?['refresh'];
        if (access != null) {
          await _authService.saveTokens(
            access: access.toString(),
            refresh: refresh?.toString(),
          );
        }
        final userData = (data['user'] ?? data['data']?['user']) as Map<String, dynamic>?;
        if (userData != null) {
          await _authService.saveUser(jsonEncode(userData));
          state = _parseUser(userData);
        }
        return {'success': true};
      }
      return {'success': false, 'message': 'Invalid login response.'};
    } on DioException catch (e) {
      final msg = extractApiErrorMessage(e.response?.data, fallback: 'Invalid email or password.');
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  Future<void> updateProfile({
    required String firstName,
    required String lastName,
    required String department,
    required String semester,
    required String studentId,
  }) async {
    // @api App: backend API request
    final res = await _dio.patch<dynamic>('auth/profile/', data: {
      'first_name': firstName,
      'last_name': lastName,
      'department': department,
      'semester': semester,
      'student_id': studentId,
      'university_id': studentId,
    });
    if (res.statusCode == 200 && res.data != null) {
      final data = res.data as Map<String, dynamic>;
      final userData = (data['user'] ?? data['data']?['user'] ?? data['data'] ?? data) as Map<String, dynamic>;
      await _authService.saveUser(jsonEncode(userData));
      state = _parseUser(userData);
    }
  }

  void setLoggedInUser(Map<String, dynamic> userData, String accessToken, [String? refreshToken]) async {
    await _authService.saveTokens(access: accessToken, refresh: refreshToken);
    await _authService.saveUser(jsonEncode(userData));
    state = _parseUser(userData);
  }

  Future<void> logout() async {
    try {
      final refreshToken = await _authService.getRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _dio
            // @api App: backend API request
            .post<dynamic>('auth/logout/', data: {'refresh': refreshToken})
            .timeout(const Duration(seconds: 4));
      }
    } catch (_) {}
    await _authService.clear();
    if (mounted) {
      state = AuthUser.unauthenticated();
    }
  }
}

final userProvider = StateNotifierProvider<UserNotifier, AuthUser>((ref) {
  final authService = ref.watch(authServiceProvider);
  final dio = ref.watch(dioProvider);
  final authExpiredSignal = ref.watch(authExpiredSignalProvider);
  return UserNotifier(authService, dio, authExpiredSignal.stream);
});

