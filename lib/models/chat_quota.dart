/// New conversations a user without a plan may start per calendar month.
const freeChatsPerMonth = 3;

/// `users/{uid}/private/chat_quota`.
class ChatQuota {
  final String month; // YYYY_MM
  final List<String> startedWith;

  const ChatQuota(this.month, this.startedWith);

  static String monthOf(DateTime now) =>
      '${now.year}_${now.month.toString().padLeft(2, '0')}';

  /// A stored quota from an earlier month counts as empty.
  factory ChatQuota.read(Map<String, dynamic>? data, DateTime now) {
    final month = monthOf(now);
    if (data == null || data['month'] != month) return ChatQuota(month, const []);
    return ChatQuota(month, [
      for (final uid in (data['startedWith'] as List?) ?? const []) '$uid',
    ]);
  }

  int get remaining =>
      (freeChatsPerMonth - startedWith.length).clamp(0, freeChatsPerMonth);

  bool canStart(String uid) => startedWith.contains(uid) || remaining > 0;

  ChatQuota started(String uid) =>
      startedWith.contains(uid) ? this : ChatQuota(month, [...startedWith, uid]);

  Map<String, dynamic> toMap() => {'month': month, 'startedWith': startedWith};
}
