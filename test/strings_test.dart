import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/l10n/app_strings.dart';

import 'support/fake_backend.dart';

void main() {
  test('every UI string has a non-empty Arabic and English text', () {
    final bad = <String>[
      for (final e in allStringsForTest.entries)
        if (e.value.length != 2 || e.value.any((t) => t.trim().isEmpty)) e.key,
    ];
    expect(bad, isEmpty, reason: 'keys with a missing or empty translation');
  });

  test('Arabic texts contain Arabic letters (not a copied English text)', () {
    // Allowed: brand names (YEMAI, Google) and the language toggle, which shows the other language.
    const latinOk = {'yemai', 'lang_toggle', 'chat_thinking', 'open_maps'};
    final notArabic = <String>[
      for (final e in allStringsForTest.entries)
        if (!latinOk.contains(e.key) && textDirectionFor(e.value[0]) != TextDirection.rtl && e.value[0].length > 6) e.key,
    ];
    expect(notArabic, isEmpty);
  });

  group('textDirectionFor', () {
    test('mostly Arabic → RTL, mostly Latin → LTR', () {
      expect(textDirectionFor('مرحبا بك في اليمن'), TextDirection.rtl);
      expect(textDirectionFor('Welcome to Yemen'), TextDirection.ltr);
      expect(textDirectionFor('زيارة Shibam القديمة'), TextDirection.rtl);
      expect(textDirectionFor('Visit شبام today please'), TextDirection.ltr);
    });

    test('no letters → LTR', () {
      expect(textDirectionFor(''), TextDirection.ltr);
      expect(textDirectionFor('123 - 456'), TextDirection.ltr);
    });
  });

  group('AppState.placesNamedIn', () {
    final state = testState();

    test('finds catalog places by Arabic or English name', () {
      final ids = state.placesNamedIn('ابدأ بـ حصن الغويزي ثم Detwah Lagoon مساءً').map((p) => p.id).toSet();
      expect(ids, {'ghuwaizi', 'detwah'});
    });

    test('longest names first, nothing for unrelated text', () {
      final found = state.placesNamedIn('جزيرة سقطرى وخور المكلا');
      expect(found.map((p) => p.id), containsAll(['socotra', 'khor_mukalla']));
      for (var i = 1; i < found.length; i++) {
        expect(found[i - 1].name.ar.length >= found[i].name.ar.length, isTrue);
      }
      expect(state.placesNamedIn('سؤال عام عن الطقس'), isEmpty);
    });
  });
}
