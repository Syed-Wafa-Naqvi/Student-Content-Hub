class Validators {
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email address is required';
    }
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters long';
    }
    return null;
  }

  static String? validateRequired(String? value, {String fieldName = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  static String? validateCourseCode(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Course code is required';
    }
    final courseRegex = RegExp(r'^[A-Z]{2,4}\s?\d{3,4}$', caseSensitive: false);
    if (!courseRegex.hasMatch(value.trim())) {
      return 'Please enter a valid course code (e.g., CS101 or MATH 2010)';
    }
    return null;
  }

  static String? validateFileSize(int bytes) {
    const int maxBytes = 20 * 1024 * 1024; // 20 MB
    if (bytes > maxBytes) {
      return 'File size exceeds the 20MB limit';
    }
    return null;
  }

  static String? validateFileExtension(String fileName) {
    final lowerName = fileName.toLowerCase();
    if (!lowerName.endsWith('.pdf') &&
        !lowerName.endsWith('.jpg') &&
        !lowerName.endsWith('.jpeg') &&
        !lowerName.endsWith('.png')) {
      return 'Only PDF, JPG, and PNG files are allowed';
    }
    return null;
  }
}