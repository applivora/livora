import 'package:cloud_firestore/cloud_firestore.dart';
import 'filter_criteria.dart';

class SavedSearch {
  final String id;
  final String userId;
  final String title;
  final String category; // 'room', 'flatmate', 'hostel', 'service'
  final FilterCriteria criteria;
  final bool enableAlerts;
  final DateTime createdAt;

  const SavedSearch({
    required this.id,
    required this.userId,
    required this.title,
    required this.category,
    required this.criteria,
    this.enableAlerts = true,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'category': category,
      'criteria': criteria.toMap(),
      'enableAlerts': enableAlerts,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory SavedSearch.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return SavedSearch(
      id: doc.id,
      userId: data['userId'] ?? '',
      title: data['title'] ?? 'My Search',
      category: data['category'] ?? 'room',
      criteria:
          data['criteria'] != null
              ? FilterCriteria.fromMap(
                Map<String, dynamic>.from(data['criteria']),
              )
              : const FilterCriteria(),
      enableAlerts: data['enableAlerts'] ?? true,
      createdAt:
          data['createdAt'] is Timestamp
              ? (data['createdAt'] as Timestamp).toDate()
              : DateTime.now(),
    );
  }
}
