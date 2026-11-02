import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiEndpoints {
  ApiEndpoints._();

  // Base URL loaded dynamically from environment configurations
  static String get baseUrl => 
      dotenv.env['API_BASE_URL'] ?? 'http://10.0.2.2:8000';

  // API Version Prefix
  static const String apiPrefix = '/api/v1';

  // Complete Base API URL
  static String get fullBaseUrl => '$baseUrl$apiPrefix';

  // ================= AUTHENTICATION =================
  static const String login = '/auth/login/';
  static const String register = '/auth/register/';
  static const String logout = '/auth/logout/';
  static const String tokenRefresh = '/auth/token/refresh/';
  static const String userProfile = '/auth/profile/';

  // ================= RESOURCES =================
  static const String resources = '/resources/';
  static String resourceDetail(int id) => '/resources/$id/';
  static String resourceVersions(int id) => '/resources/$id/versions/';
  static const String resourceUpload = '/resources/upload/';
  static String resourceCheckDuplicate = '/resources/check-duplicate/';

  // ================= SEARCH & BROWSE =================
  static const String searchResources = '/resources/search/';
  static const String filterMetadata = '/resources/metadata/';

  // ================= RATINGS & FEEDBACK =================
  static String resourceRatings(int id) => '/resources/$id/ratings/';
  static const String userRatings = '/ratings/user/';
  static String ratingDetail(int id) => '/ratings/$id/';

  // ================= REPORTING =================
  static const String reports = '/reports/';
  static String reportDetail(int id) => '/reports/$id/';

  // ================= ADMIN MANAGEMENT =================
  static const String adminUsers = '/admin/users/';
  static String adminUserDetail(int id) => '/admin/users/$id/';
  static const String adminReports = '/admin/reports/';
  static String adminReportResolve(int id) => '/admin/reports/$id/resolve/';
  static const String adminCourses = '/admin/courses/';
}