import 'package:buddy/models/chat_quota.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 23);

  test('three new chats, then stopped, and known people never count again', () {
    var quota = ChatQuota.read(null, now);
    for (final uid in ['a', 'b', 'c']) {
      expect(quota.canStart(uid), isTrue);
      quota = quota.started(uid);
    }
    expect(quota.remaining, 0);
    expect(quota.canStart('d'), isFalse);
    expect(quota.canStart('a'), isTrue);
    expect(quota.started('a').startedWith.length, 3);
  });

  test('the count resets each month', () {
    final stored = const ChatQuota('2026_12', ['a', 'b', 'c']).toMap();
    expect(ChatQuota.read(stored, now).remaining, 0);
    expect(ChatQuota.read(stored, DateTime(2027, 1, 1)).remaining, 3);
  });
}
