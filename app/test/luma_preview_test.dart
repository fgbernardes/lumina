import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/data/repositories/luma_repository.dart';
import 'package:lumina/domain/models/enums.dart';
import 'package:lumina/domain/models/luma.dart';

TaskRule _rule(Recurrence recurrence, {int? weekday}) => TaskRule(
  id: 'r1',
  spaceId: 's1',
  title: 'Regar',
  points: 10,
  recurrence: recurrence,
  weekday: weekday,
  mode: AssignmentMode.fixed,
  fixedUserId: 'u1',
  rotationIndex: 0,
  active: true,
  createdAt: DateTime(2026, 11, 1),
  members: const [],
);

List<DateTime> _days(TaskRule rule, DateTime start, {int days = 7}) => [
  for (final item in previewNextProposal([rule], start: start, days: days))
    item.dueDate,
];

void main() {
  // 24/12/2026 é uma quinta-feira.
  final thursday = DateTime(2026, 12, 24, 13, 30);

  test('regra de domingo aparece ao domingo', () {
    expect(_days(_rule(Recurrence.weekly, weekday: 7), thursday), [
      DateTime(2026, 12, 27),
    ]);
  });

  test('regra semanal sem dia aparece à segunda', () {
    expect(_days(_rule(Recurrence.weekly), thursday), [DateTime(2026, 12, 28)]);
  });

  test('cada dia da semana aparece uma vez, no dia certo', () {
    for (var weekday = 1; weekday <= 7; weekday++) {
      final days = _days(_rule(Recurrence.weekly, weekday: weekday), thursday);
      expect(days.map((d) => d.weekday), [weekday]);
    }
  });

  test('regra mensal aparece no dia 1, mesmo a começar a 31', () {
    expect(_days(_rule(Recurrence.monthly), DateTime(2026, 12, 31)), [
      DateTime(2027, 1, 1),
    ]);
  });

  test('regra mensal não aparece num período sem dia 1', () {
    expect(_days(_rule(Recurrence.monthly), DateTime(2026, 12, 10)), isEmpty);
  });

  test('regra diária atravessa a mudança de mês e da hora sem falhar dias', () {
    expect(_days(_rule(Recurrence.daily), DateTime(2026, 12, 29)), [
      DateTime(2026, 12, 29),
      DateTime(2026, 12, 30),
      DateTime(2026, 12, 31),
      DateTime(2027),
      DateTime(2027, 1, 2),
      DateTime(2027, 1, 3),
      DateTime(2027, 1, 4),
    ]);
    // Em Lisboa a hora muda a 25/10/2026 e a 28/03/2027.
    for (final start in [DateTime(2026, 10, 23), DateTime(2027, 3, 26)]) {
      expect(_days(_rule(Recurrence.daily), start), [
        for (var i = 0; i < 7; i++)
          DateTime(start.year, start.month, start.day + i),
      ]);
    }
  });

  test('rotação sem ninguém não aparece na previsão (GB-04)', () {
    final rule = TaskRule(
      id: 'r2',
      spaceId: 's1',
      title: 'Lixo',
      points: 5,
      recurrence: Recurrence.daily,
      mode: AssignmentMode.rotation,
      rotationIndex: 0,
      active: true,
      createdAt: DateTime(2026, 11, 1),
    );
    expect(previewNextProposal([rule], start: thursday), isEmpty);
  });
}
