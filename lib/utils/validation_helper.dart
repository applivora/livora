/// Client-side validation helpers
class ValidationHelper {
  /// Validate price
  static String? validatePrice(
    String? value, {
    int min = 100,
    int max = 1000000,
  }) {
    if (value == null || value.isEmpty) {
      return 'Price is required';
    }

    final price = int.tryParse(value.replaceAll(',', ''));
    if (price == null) {
      return 'Please enter a valid number';
    }

    if (price < min) {
      return 'Price must be at least ₹$min';
    }

    if (price > max) {
      return 'Price cannot exceed ₹$max';
    }

    return null;
  }

  /// Validate title
  static String? validateTitle(
    String? value, {
    int minLength = 5,
    int maxLength = 100,
  }) {
    if (value == null || value.trim().isEmpty) {
      return 'Title is required';
    }

    final trimmed = value.trim();
    if (trimmed.length < minLength) {
      return 'Title must be at least $minLength characters';
    }

    if (trimmed.length > maxLength) {
      return 'Title cannot exceed $maxLength characters';
    }

    return null;
  }

  /// Validate description
  static String? validateDescription(
    String? value, {
    int minLength = 20,
    int maxLength = 2000,
  }) {
    if (value == null || value.trim().isEmpty) {
      return 'Description is required';
    }

    final trimmed = value.trim();
    if (trimmed.length < minLength) {
      return 'Description must be at least $minLength characters';
    }

    if (trimmed.length > maxLength) {
      return 'Description cannot exceed $maxLength characters';
    }

    return null;
  }

  /// Validate phone number (Indian mobile)
  static String? validatePhone(String? value) {
    if (value == null || value.isEmpty) {
      return null; // Phone is optional
    }

    final cleaned = value.replaceAll(RegExp(r'[^\d]'), '');
    if (cleaned.length != 10) {
      return 'Phone number must be 10 digits';
    }

    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(cleaned)) {
      return 'Please enter a valid Indian mobile number';
    }

    return null;
  }

  /// Validate email
  static String? validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return null; // Email is optional
    }

    final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    if (!emailRegex.hasMatch(value)) {
      return 'Please enter a valid email address';
    }

    return null;
  }

  /// Validate required field
  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  /// Validate text length
  static String? validateLength(
    String? value,
    String fieldName, {
    int? minLength,
    int? maxLength,
  }) {
    if (value == null || value.isEmpty) {
      return null;
    }

    final trimmed = value.trim();

    if (minLength != null && trimmed.length < minLength) {
      return '$fieldName must be at least $minLength characters';
    }

    if (maxLength != null && trimmed.length > maxLength) {
      return '$fieldName cannot exceed $maxLength characters';
    }

    return null;
  }

  /// Validate number range
  static String? validateNumberRange(
    String? value,
    String fieldName, {
    int? min,
    int? max,
  }) {
    if (value == null || value.isEmpty) {
      return null;
    }

    final number = int.tryParse(value.replaceAll(',', ''));
    if (number == null) {
      return 'Please enter a valid number';
    }

    if (min != null && number < min) {
      return '$fieldName must be at least $min';
    }

    if (max != null && number > max) {
      return '$fieldName cannot exceed $max';
    }

    return null;
  }
}
