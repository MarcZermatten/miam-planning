import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popote/core/providers/theme_provider.dart';
import 'package:popote/core/theme/app_theme.dart';
import 'package:popote/features/family/data/family_repository.dart';
import 'package:popote/features/family/domain/family_member.dart';
import 'package:popote/features/wallet/data/wallet_repository.dart';
import 'package:popote/features/wallet/domain/health_entry.dart';
import 'package:popote/features/wallet/domain/household_document.dart';
import 'package:popote/features/wallet/domain/loyalty_card.dart';
import 'package:popote/features/wallet/presentation/screens/card_display_screen.dart';
import 'package:popote/features/wallet/presentation/screens/card_form_screen.dart';
import 'package:popote/features/wallet/presentation/screens/document_form_screen.dart';
import 'package:popote/features/wallet/presentation/screens/documents_tab.dart';
import 'package:popote/features/wallet/presentation/screens/wallet_screen.dart';
import 'package:popote/features/wallet/presentation/widgets/deadlines_card.dart';
import 'package:popote/features/wallet/presentation/widgets/wallet_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tests des ecrans du portefeuille avec des donnees factices.
///
/// Si la variable d'environnement POPOTE_CAPTURES pointe vers un dossier,
/// chaque ecran y est aussi enregistre en PNG pour une relecture visuelle.

final _rootKey = GlobalKey();

class FakeWalletRepository implements WalletRepository {
  final savedCards = <LoyaltyCard>[];
  final savedDocuments = <HouseholdDocument>[];
  final deletedCards = <String>[];

  @override
  Future<void> saveCard(String familyId, LoyaltyCard card) async => savedCards.add(card);

  @override
  Future<void> saveDocument(String familyId, HouseholdDocument document) async =>
      savedDocuments.add(document);

  @override
  Future<void> deleteCard(String familyId, String cardId) async => deletedCards.add(cardId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _today = DateTime.now();
DateTime _inDays(int days) => DateTime(_today.year, _today.month, _today.day + days);

final _members = [
  FamilyMember(
    id: 'p1',
    odauyX6H2Z: 'u1',
    name: 'Marc',
    role: FamilyRole.admin,
    joinedAt: DateTime(2025, 1, 1),
  ),
  FamilyMember(
    id: 'p2',
    odauyX6H2Z: 'u2',
    name: 'Julie',
    role: FamilyRole.parent,
    joinedAt: DateTime(2025, 1, 2),
  ),
  FamilyMember(
    id: 'k1',
    odauyX6H2Z: '',
    name: 'Léa',
    role: FamilyRole.child,
    isKid: true,
    joinedAt: DateTime(2025, 1, 3),
    birthDate: DateTime(_today.year - 5, 5, 3),
    doctor: 'Dr Rochat, 021 555 01 23',
    insuranceNumber: '756.1234.5678.97',
    allergies: const ['arachides'],
  ),
  FamilyMember(
    id: 'k2',
    odauyX6H2Z: '',
    name: 'Zoé',
    role: FamilyRole.child,
    isKid: true,
    joinedAt: DateTime(2025, 1, 4),
  ),
];

final _cards = [
  LoyaltyCard(
    id: 'c1',
    name: 'Coop Supercard',
    code: '2501234567890',
    format: CardCodeFormat.code128,
    colorValue: 0xFFC62828,
    createdAt: DateTime(2026, 1, 1),
  ),
  LoyaltyCard(
    id: 'c2',
    name: 'IKEA Family',
    code: '6275980012345678901',
    format: CardCodeFormat.qrCode,
    colorValue: 0xFF1565C0,
    memberId: 'p2',
    note: 'Carte de Julie',
    createdAt: DateTime(2026, 1, 1),
  ),
  LoyaltyCard(
    id: 'c3',
    name: 'Migros Cumulus',
    code: '4006381333931',
    format: CardCodeFormat.ean13,
    colorValue: 0xFFE65100,
    createdAt: DateTime(2026, 1, 1),
  ),
];

final _documents = sortDocumentsByExpiry([
  HouseholdDocument(
    id: 'd1',
    title: "Carte d'identité",
    category: DocumentCategory.identity,
    memberId: 'k1',
    expiryDate: _inDays(12),
    createdAt: DateTime(2026, 1, 1),
  ),
  HouseholdDocument(
    id: 'd2',
    title: 'Demi-tarif',
    category: DocumentCategory.transport,
    memberId: 'p1',
    expiryDate: _inDays(-5),
    createdAt: DateTime(2026, 1, 1),
  ),
  HouseholdDocument(
    id: 'd3',
    title: 'Assurance ménage',
    category: DocumentCategory.insurance,
    expiryDate: _inDays(400),
    createdAt: DateTime(2026, 1, 1),
  ),
  HouseholdDocument(
    id: 'd4',
    title: 'Garantie lave-vaisselle',
    category: DocumentCategory.warranty,
    createdAt: DateTime(2026, 1, 1),
  ),
]);

final _entries = [
  HealthEntry(
    id: 'h1',
    memberId: 'k1',
    type: HealthEntryType.vaccine,
    title: 'Rappel DTP',
    date: _inDays(-40),
    nextDate: _inDays(20),
    createdAt: DateTime(2026, 1, 1),
  ),
  HealthEntry(
    id: 'h2',
    memberId: 'k1',
    type: HealthEntryType.measure,
    title: 'Taille et poids',
    date: _inDays(-90),
    heightCm: 110.5,
    weightKg: 19,
    createdAt: DateTime(2026, 1, 1),
  ),
  HealthEntry(
    id: 'h3',
    memberId: 'k2',
    type: HealthEntryType.illness,
    title: 'Otite',
    date: _inDays(-10),
    createdAt: DateTime(2026, 1, 1),
  ),
];

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.view(File('$dir/$name').readAsBytesSync().buffer);
  if (!File('$dir/roboto-regular.ttf').existsSync()) return;
  final roboto = FontLoader('Roboto')
    ..addFont(read('roboto-regular.ttf'))
    ..addFont(read('roboto-medium.ttf'))
    ..addFont(read('roboto-bold.ttf'));
  await roboto.load();
  final icons = FontLoader('MaterialIcons')..addFont(read('materialicons-regular.otf'));
  await icons.load();
}

Future<void> _capture(WidgetTester tester, String name) async {
  final dir = Platform.environment['POPOTE_CAPTURES'];
  if (dir == null || dir.isEmpty) return;
  // Ombres reelles le temps de la capture (desactivees par defaut en test)
  debugDisableShadows = false;
  tester.binding.reassembleApplication();
  await tester.pump();
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_rootKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  debugDisableShadows = true;
  tester.binding.reassembleApplication();
  await tester.pump();
}

Future<FakeWalletRepository> _pump(
  WidgetTester tester,
  Widget home, {
  List<LoyaltyCard>? cards,
  List<HouseholdDocument>? documents,
  List<HealthEntry>? entries,
  bool dark = false,
}) async {
  tester.view.physicalSize = const Size(412 * 2, 880 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({'current_family_id': 'f1'});
  final prefs = await SharedPreferences.getInstance();
  final repo = FakeWalletRepository();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        walletRepositoryProvider.overrideWithValue(repo),
        familyMembersProvider.overrideWith((ref) => Stream.value(_members)),
        loyaltyCardsProvider.overrideWith((ref) => Stream.value(cards ?? _cards)),
        householdDocumentsProvider
            .overrideWith((ref) => Stream.value(documents ?? _documents)),
        healthEntriesProvider.overrideWith((ref) => Stream.value(entries ?? _entries)),
      ],
      child: RepaintBoundary(
        key: _rootKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          locale: const Locale('fr', 'CH'),
          supportedLocales: const [Locale('fr', 'CH'), Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<void> _tapChip(WidgetTester tester, String label) async {
  final chip = find.widgetWithText(ChoiceChip, label);
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('cartes : grille, puis affichage du code a la caisse', (tester) async {
    await _pump(tester, const WalletScreen());
    expect(find.text('Coop Supercard'), findsOneWidget);
    expect(find.text('Migros Cumulus'), findsOneWidget);
    expect(find.text('Julie'), findsOneWidget); // proprietaire de la carte IKEA
    expect(find.text('Famille'), findsNWidgets(2));
    await _capture(tester, '01-cartes');

    await tester.tap(find.text('Migros Cumulus'));
    await tester.pumpAndSettle();
    expect(find.byType(CardDisplayScreen), findsOneWidget);
    expect(find.text('4006381333931'), findsOneWidget);
    expect(find.byType(CardCodeView), findsOneWidget);
    await _capture(tester, '02-carte-caisse');
  });

  testWidgets('carte QR avec note', (tester) async {
    await _pump(tester, const CardDisplayScreen(cardId: 'c2'));
    expect(find.text('IKEA Family'), findsOneWidget);
    expect(find.text('Carte de Julie'), findsOneWidget);
    await _capture(tester, '03-carte-qr');
  });

  testWidgets('carte supprimee : confirmation puis suppression', (tester) async {
    final repo = await _pump(tester, const WalletScreen());
    await tester.tap(find.text('Coop Supercard'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer ?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Supprimer'));
    await tester.pumpAndSettle();
    expect(repo.deletedCards, ['c1']);
    expect(find.byType(CardDisplayScreen), findsNothing);
  });

  testWidgets('etat vide des cartes', (tester) async {
    await _pump(tester, const WalletScreen(), cards: []);
    expect(find.text('Aucune carte'), findsOneWidget);
    expect(find.text('Ajouter une carte'), findsOneWidget);
    await _capture(tester, '04-cartes-vide');
  });

  testWidgets('nouvelle carte : validation, enseigne proposee, apercu, enregistrement',
      (tester) async {
    final repo = await _pump(tester, const CardFormScreen());
    await _scrollTo(tester, find.text('Enregistrer'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text("Indiquez le nom de l'enseigne"), findsOneWidget);
    expect(repo.savedCards, isEmpty);

    await tester.tap(find.text('Migros Cumulus'));
    await tester.pumpAndSettle();
    // L'erreur disparait des que l'enseigne est renseignee
    expect(find.text("Indiquez le nom de l'enseigne"), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Numéro de la carte'),
      '4006381333931',
    );
    await tester.pumpAndSettle();
    expect(find.text('Aperçu'), findsOneWidget);
    expect(find.text('EAN-13'), findsOneWidget); // format devine
    await _capture(tester, '05-carte-formulaire');

    await _scrollTo(tester, find.text('Zoé'));
    await tester.tap(find.text('Zoé'));
    await _scrollTo(tester, find.text('Enregistrer'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final saved = repo.savedCards.single;
    expect(saved.name, 'Migros Cumulus');
    expect(saved.code, '4006381333931');
    expect(saved.format, CardCodeFormat.ean13);
    expect(saved.colorValue, 0xFFE65100);
    expect(saved.memberId, 'k2');
    expect(saved.id, isEmpty);
  });

  testWidgets('documents : tri, pastilles et filtre par membre', (tester) async {
    await _pump(tester, const WalletScreen(initialTab: 1));
    expect(find.text('expiré depuis 5 j'), findsOneWidget);
    expect(find.text('dans 12 j'), findsOneWidget);
    expect(find.text('dans 13 mois'), findsOneWidget);
    // Expire en premier, sans echeance en dernier
    final tiles = tester.widgetList<DocumentTile>(find.byType(DocumentTile)).toList();
    expect(tiles.map((t) => t.document.id), ['d2', 'd1', 'd3', 'd4']);
    await _capture(tester, '06-documents');

    await _tapChip(tester, 'Léa');
    await tester.pumpAndSettle();
    expect(find.byType(DocumentTile), findsOneWidget);
    expect(find.text("Carte d'identité"), findsOneWidget);

    await _tapChip(tester, 'Zoé');
    await tester.pumpAndSettle();
    expect(find.text('Aucun document pour ce filtre.'), findsOneWidget);

    await _tapChip(tester, 'Famille');
    await tester.pumpAndSettle();
    expect(find.byType(DocumentTile), findsNWidgets(2));
  });

  testWidgets('documents en mode sombre', (tester) async {
    await _pump(tester, const WalletScreen(initialTab: 1), dark: true);
    expect(find.byType(DocumentTile), findsNWidgets(4));
    await _capture(tester, '07-documents-sombre');
  });

  testWidgets('nouveau document : enregistre avec echeance et rappel', (tester) async {
    final repo = await _pump(tester, const DocumentFormScreen());
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nom du document'),
      'Passeport',
    );
    await tester.tap(find.text('Zoé'));
    await tester.pumpAndSettle();
    // Le rappel n'apparait qu'une fois l'echeance choisie
    expect(find.text('Rappel'), findsNothing);
    await tester.tap(find.byType(DateField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Rappel'), findsOneWidget);
    await _capture(tester, '08-document-formulaire');

    await _scrollTo(tester, find.text('Enregistrer'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final saved = repo.savedDocuments.single;
    expect(saved.title, 'Passeport');
    expect(saved.memberId, 'k2');
    expect(saved.category, DocumentCategory.identity);
    expect(saved.reminderDays, 30);
    expect(saved.expiryDate, DateTime(_today.year, _today.month, _today.day));
    expect(saved.number, isNull);
  });

  testWidgets('modifier un document : champs repris', (tester) async {
    await _pump(tester, DocumentFormScreen(document: _documents.first));
    expect(find.text('Modifier le document'), findsOneWidget);
    expect(find.text('Demi-tarif'), findsOneWidget);
    expect(find.byTooltip('Supprimer'), findsOneWidget);
  });

  testWidgets('sante : premier enfant par defaut, fiche, a prevoir, historique',
      (tester) async {
    await _pump(tester, const WalletScreen(initialTab: 2));
    expect(find.text('Dr Rochat, 021 555 01 23'), findsOneWidget);
    expect(find.text('756.1234.5678.97'), findsOneWidget);
    expect(find.text('arachides'), findsOneWidget);
    expect(find.text('À prévoir'), findsOneWidget);
    expect(find.text('Rappel DTP'), findsNWidgets(2)); // a prevoir + historique
    expect(find.textContaining('110.5 cm · 19 kg'), findsOneWidget);
    expect(find.text('Otite'), findsNothing); // entree de Zoe
    await _capture(tester, '09-sante');

    await _tapChip(tester, 'Zoé');
    await tester.pumpAndSettle();
    expect(find.text('Otite'), findsOneWidget);
    expect(find.text('Rappel DTP'), findsNothing);
    expect(find.text('À prévoir'), findsNothing);
    expect(find.textContaining('Complétez la fiche'), findsOneWidget);

    // Le bouton Ajouter ouvre une entree pour le membre affiche
    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle entrée'), findsOneWidget);
    await _capture(tester, '10-sante-formulaire');
  });

  testWidgets('accueil : carte des echeances', (tester) async {
    await _pump(
      tester,
      const Scaffold(
        body: Padding(padding: EdgeInsets.all(16), child: DeadlinesCard()),
      ),
    );
    expect(find.text('Échéances'), findsOneWidget);
    expect(find.text('Demi-tarif'), findsOneWidget);
    expect(find.text("Carte d'identité"), findsOneWidget);
    expect(find.text('Rappel DTP'), findsOneWidget);
    expect(find.text('Assurance ménage'), findsNothing);
    await _capture(tester, '11-accueil-echeances');
  });

  testWidgets('accueil : rien si aucune echeance proche', (tester) async {
    await _pump(
      tester,
      const Scaffold(body: DeadlinesCard()),
      documents: [_documents.last],
      entries: [],
    );
    expect(find.text('Échéances'), findsNothing);
  });
}
