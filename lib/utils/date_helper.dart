import 'package:cloud_firestore/cloud_firestore.dart';

/// Centralized date formatting utility for listing and detail screens.
class DateHelper {
  /// Formats [date] (DateTime, Timestamp, String, or null) to DD-MM-YYYY string.
  /// Returns [fallback] if date is null or invalid.
  static String formatDate(dynamic date, {String fallback = ''}) {
    if (date == null) return fallback;

    try {
      DateTime? dateTime;
      if (date is DateTime) {
        dateTime = date;
      } else if (date is Timestamp) {
        dateTime = date.toDate();
      } else if (date is String) {
        if (date.isEmpty) return fallback;
        dateTime = DateTime.tryParse(date);
        if (dateTime == null) {
          final parts = date.split('T')[0].split('-');
          // Day-first text is already in the right order
          if (parts.length == 3 && parts[0].length == 4) {
            return '${parts[2]}-${parts[1]}-${parts[0]}';
          }
          return date;
        }
      } else {
        return fallback.isEmpty ? date.toString() : fallback;
      }

      return '${dateTime.day.toString().padLeft(2, '0')}-'
          '${dateTime.month.toString().padLeft(2, '0')}-'
          '${dateTime.year}';
    } catch (_) {
      return fallback;
    }
  }
}
