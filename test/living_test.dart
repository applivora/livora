import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/models/living.dart';

void main() {
  test('equal shares always add up', () {
    expect(splitEqually(100, 3), [34, 33, 33]);
    expect(splitEqually(0, 2), [0, 0]);
    expect(splitEqually(10, 0), isEmpty);
  });

  test('checklist follows the persona and ends when done or hidden', () {
    final student = checklistFor('student');
    expect(student.any((i) => i.leadsTo == 'Mess'), isTrue);
    expect(checklistFor('working').any((i) => i.id == 'police'), isTrue);
    expect(const ChecklistState().finished(student), isFalse);
    expect(const ChecklistState(dismissed: true).finished(student), isTrue);
    expect(
      ChecklistState(done: {for (final i in student) i.id}).finished(student),
      isTrue,
    );
  });

  group('partners', () {
    final good = {
      'name': 'Test Co',
      'category': 'help',
      'cityIds': ['pune'],
      'personas': ['working'],
      'webUrl': 'https://example.com/a?x=1',
      'referralParam': 'ref=livora',
      'isActive': true,
    };

    test('inactive or insecure ones are dropped', () {
      expect(LivingPartner.fromMap('a', {...good, 'isActive': false}), isNull);
      expect(
        LivingPartner.fromMap('a', {...good, 'webUrl': 'http://example.com'}),
        isNull,
      );
    });

    test('shown only in their cities and to their audience', () {
      final p = LivingPartner.fromMap('a', good)!;
      expect(p.visibleTo(cityId: 'pune', persona: 'working'), isTrue);
      expect(p.visibleTo(cityId: 'mumbai', persona: 'working'), isFalse);
      expect(p.visibleTo(cityId: 'pune', persona: 'student'), isFalse);
      expect(p.visibleTo(cityId: null), isFalse);
    });

    test('referral is added to the link', () {
      expect(
        LivingPartner.fromMap('a', good)!.link().toString(),
        'https://example.com/a?x=1&ref=livora',
      );
    });
  });
}
