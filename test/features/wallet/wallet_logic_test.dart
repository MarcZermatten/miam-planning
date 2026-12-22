import 'package:flutter_test/flutter_test.dart';
import 'package:popote/features/family/domain/family_member.dart';
import 'package:popote/features/family/domain/member_colors.dart';
import 'package:popote/features/wallet/data/wallet_reminder_service.dart';
import 'package:popote/features/wallet/domain/health_entry.dart';
import 'package:popote/features/wallet/domain/household_document.dart';
import 'package:popote/features/wallet/domain/loyalty_card.dart';
import 'package:popote/features/wallet/presentation/screens/health_entry_form_screen.dart';
import 'package:popote/features/wallet/presentation/screens/health_tab.dart';
import 'package:popote/features/wallet/presentation/widgets/deadlines_card.dart';

HouseholdDocument doc(
  String title, {
  DateTime? expiry,
  int reminderDays = 30,
  String? memberId,
}) {
  return HouseholdDocument(
    id: title,
    title: title,
    category: DocumentCategory.identity,
    expiryDate: expiry,
    reminderDays: reminderDays,
    memberId: memberId,
    createdAt: DateTime(2026, 1, 1),
  );
}

FamilyMember member(String id, String name, {bool isKid = false, int day = 1, int? color}) {
  return FamilyMember(
    id: id,
    odauyX6H2Z: isKid ? '' : 'uid-$id',
    name: name,
    role: isKid ? FamilyRole.child : FamilyRole.parent,
    isKid: isKid,
    joinedAt: DateTime(2026, 1, day),
    colorValue: color,
  );
}

HealthEntry health(String title, {DateTime? next, String memberId = 'k1'}) {
  return HealthEntry(
    id: title,
    memberId: memberId,
    type: HealthEntryType.vaccine,
    title: title,
    date: DateTime(2026, 1, 10),
    nextDate: next,
    createdAt: DateTime(2026, 1, 10),
  );
}

void main() {
  group('codes de carte', () {
    test('cle de controle EAN', () {
      expect(hasValidEanChecksum('4006381333932'), isFalse);
      expect(hasValidEanChecksum('4006381333931'), isTrue);
      expect(hasValidEanChecksum('96385074'), isTrue);
      expect(hasValidEanChecksum('96385075'), isFalse);
      expect(hasValidEanChecksum('12345'), isFalse);
      expect(hasValidEanChecksum('40063813339AB'), isFalse);
    });

    test('devine le format saisi a la main', () {
      expect(CardCodeFormat.guess('4006381333931'), CardCodeFormat.ean13);
      expect(CardCodeFormat.guess('96385074'), CardCodeFormat.ean8);
      // 13 chiffres sans cle valide : Code 128, qui accepte tout
      expect(CardCodeFormat.guess('2099123456789'), isNot(CardCodeFormat.ean8));
      expect(CardCodeFormat.guess('ABC-123'), CardCodeFormat.code128);
    });

    test('format renvoye par le scanner', () {
      expect(CardCodeFormat.fromScanner('qrCode'), CardCodeFormat.qrCode);
      expect(CardCodeFormat.fromScanner('itf14'), CardCodeFormat.itf);
      expect(CardCodeFormat.fromScanner('codabar'), isNull);
      expect(CardCodeFormat.fromName('inconnu'), CardCodeFormat.code128);
    });
  });

  group('echeance des documents', () {
    final now = DateTime(2026, 11, 21, 15, 30);

    test('jours restants en jours calendaires', () {
      expect(doc('a', expiry: DateTime(2026, 11, 21)).daysLeft(now), 0);
      expect(doc('a', expiry: DateTime(2026, 11, 22)).daysLeft(now), 1);
      expect(doc('a', expiry: DateTime(2026, 11, 20)).daysLeft(now), -1);
      expect(doc('a').daysLeft(now), isNull);
    });

    test('passage a l heure d ete sans decalage', () {
      // 29.03.2026 : changement d'heure en Suisse
      expect(calendarDaysBetween(DateTime(2026, 3, 28, 23), DateTime(2026, 3, 30, 1)), 2);
    });

    test('statut', () {
      expect(doc('a').status(now), ExpiryStatus.none);
      expect(doc('a', expiry: DateTime(2026, 11, 20)).status(now), ExpiryStatus.expired);
      expect(doc('a', expiry: DateTime(2026, 11, 21)).status(now), ExpiryStatus.soon);
      expect(doc('a', expiry: DateTime(2026, 12, 21)).status(now), ExpiryStatus.soon);
      expect(doc('a', expiry: DateTime(2026, 12, 22)).status(now), ExpiryStatus.ok);
      expect(
        doc('a', expiry: DateTime(2026, 12, 22), reminderDays: 60).status(now),
        ExpiryStatus.soon,
      );
    });

    test('tri : la plus proche d abord, sans echeance a la fin', () {
      final sorted = sortDocumentsByExpiry([
        doc('zebre'),
        doc('loin', expiry: DateTime(2030, 1, 1)),
        doc('abri'),
        doc('proche', expiry: DateTime(2026, 12, 1)),
      ]);
      expect(sorted.map((d) => d.title), ['proche', 'loin', 'abri', 'zebre']);
    });

    test('texte des jours restants', () {
      expect(formatDaysLeft(0), "aujourd'hui");
      expect(formatDaysLeft(1), 'demain');
      expect(formatDaysLeft(12), 'dans 12 j');
      expect(formatDaysLeft(90), 'dans 3 mois');
      expect(formatDaysLeft(800), 'dans 2 ans');
      expect(formatDaysLeft(-1), 'expiré hier');
      expect(formatDaysLeft(-5), 'expiré depuis 5 j');
    });
  });

  group('rappels', () {
    final now = DateTime(2026, 11, 21, 15, 30);
    final members = [member('k1', 'Léa', isKid: true)];

    List<PlannedReminder> plan({
      List<HouseholdDocument> documents = const [],
      List<HealthEntry> entries = const [],
    }) {
      return planWalletReminders(
        now: now,
        documents: documents,
        healthEntries: entries,
        members: members,
      );
    }

    test('rappel anticipe et rappel de la veille', () {
      final r = plan(documents: [
        doc("Carte d'identité", expiry: DateTime(2027, 3, 10), memberId: 'k1'),
      ]);
      expect(r.map((x) => x.when), [DateTime(2027, 2, 8, 9), DateTime(2027, 3, 9, 9)]);
      expect(r.first.title, "Échéance : Carte d'identité");
      expect(r.first.body, 'Léa · expire le 10.03.2027');
    });

    test('rappel anticipe deja passe : seule la veille reste', () {
      final r = plan(documents: [doc('Passeport', expiry: DateTime(2026, 12, 1))]);
      expect(r.map((x) => x.when), [DateTime(2026, 11, 30, 9)]);
      expect(r.single.body, 'expire le 01.12.2026');
    });

    test('rien pour un document expire, sans echeance, ou echeant demain apres 9h', () {
      expect(plan(documents: [doc('vieux', expiry: DateTime(2026, 11, 1))]), isEmpty);
      expect(plan(documents: [doc('libre')]), isEmpty);
      expect(plan(documents: [doc('ce soir', expiry: DateTime(2026, 11, 21))]), isEmpty);
    });

    test('rappel de 1 jour : pas de doublon avec la veille', () {
      final r = plan(documents: [
        HouseholdDocument(
          id: 'x',
          title: 'x',
          category: DocumentCategory.other,
          expiryDate: DateTime(2026, 12, 10),
          reminderDays: 1,
          createdAt: now,
        ),
      ]);
      expect(r, hasLength(1));
    });

    test('sante : une semaine avant et la veille, tries par date', () {
      final r = plan(
        documents: [doc('Abo', expiry: DateTime(2027, 1, 20))],
        entries: [health('Rappel DTP', next: DateTime(2026, 12, 15))],
      );
      expect(r.map((x) => x.when), [
        DateTime(2026, 12, 8, 9),
        DateTime(2026, 12, 14, 9),
        DateTime(2026, 12, 21, 9),
        DateTime(2027, 1, 19, 9),
      ]);
      expect(r.first.title, 'Santé : Rappel DTP');
      expect(r.first.body, 'Léa · à prévoir pour le 15.12.2026');
    });

    test('plafond respecte', () {
      final docs = [
        for (var i = 0; i < 50; i++) doc('d$i', expiry: DateTime(2028, 1, 1 + i)),
      ];
      final r = planWalletReminders(
        now: now,
        documents: docs,
        healthEntries: const [],
        members: members,
        max: 10,
      );
      expect(r, hasLength(10));
    });
  });

  group('echeances de l accueil', () {
    final now = DateTime(2026, 11, 21, 8);
    final members = [member('p1', 'Marc'), member('k1', 'Léa', isKid: true, day: 2)];

    test('garde ce qui est expire ou proche, trie par date', () {
      final d = collectDeadlines(
        now: now,
        documents: [
          doc('loin', expiry: DateTime(2027, 6, 1)),
          doc('proche', expiry: DateTime(2026, 12, 5), memberId: 'p1'),
          doc('expire', expiry: DateTime(2026, 11, 1)),
          doc('libre'),
        ],
        healthEntries: [
          health('Pédiatre', next: DateTime(2026, 11, 28)),
          health('Dans 3 mois', next: DateTime(2027, 2, 20)),
          health('Passé', next: DateTime(2026, 10, 1)),
        ],
        members: members,
      );
      expect(d.map((x) => x.title), ['expire', 'Pédiatre', 'proche']);
      expect(d[0].status, ExpiryStatus.expired);
      expect(d[1].isHealth, isTrue);
      expect(d[1].who, 'Léa');
      expect(d[1].days, 7);
      expect(d[2].who, 'Marc');
    });
  });

  group('membres', () {
    test('age', () {
      final now = DateTime(2026, 11, 21);
      expect(formatAge(DateTime(2021, 5, 3), now: now), '5 ans');
      expect(formatAge(DateTime(2024, 11, 22), now: now), '23 mois');
      expect(formatAge(DateTime(2024, 11, 21), now: now), '2 ans');
      expect(formatAge(DateTime(2026, 3, 1), now: now), '8 mois');
      expect(formatAge(DateTime(2026, 11, 10), now: now), 'nouveau-né');
    });

    test('couleur choisie sinon couleur stable par anciennete', () {
      final a = member('a', 'A', day: 1);
      final b = member('b', 'B', day: 2);
      final c = member('c', 'C', day: 3, color: 0xFF123456);
      final all = [c, b, a];
      expect(MemberColors.of(a, all), MemberColors.palette[0]);
      expect(MemberColors.of(b, all), MemberColors.palette[1]);
      expect(MemberColors.of(c, all).toARGB32(), 0xFF123456);
    });

    test('sante : premier enfant par defaut, sinon le choix', () {
      final all = [
        member('p1', 'Marc'),
        member('k2', 'Zoé', isKid: true, day: 4),
        member('k1', 'Léa', isKid: true, day: 3),
      ];
      expect(resolveHealthMember(all, null)!.id, 'k1');
      expect(resolveHealthMember(all, 'p1')!.id, 'p1');
      expect(resolveHealthMember(all, 'disparu')!.id, 'k1');
      expect(resolveHealthMember([all.first], null)!.id, 'p1');
      expect(resolveHealthMember(const [], null), isNull);
    });
  });

  test('nombres saisis avec virgule ou point', () {
    expect(parseDecimal('12,5'), 12.5);
    expect(parseDecimal(' 98.2 '), 98.2);
    expect(parseDecimal(''), isNull);
    expect(parseDecimal('abc'), isNull);
  });
}
