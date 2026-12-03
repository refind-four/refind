import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:refind/application/services/offer_service.dart';
import 'package:refind/data/refind_repository.dart';
import 'package:refind/data/repository_exception.dart';
import 'package:refind/model/model.dart';

/// Mock des Repositorys mit mocktail (wie Moq in C#).
/// Heisst nicht MockRefindRepository, weil es diese Klasse in lib/data schon gibt.
class RepositoryMock extends Mock implements RefindRepository {}

void main() {
  group('NiltonBarrosoCarvalhoUnitTest2 – OfferService', () {
    late RepositoryMock repo;
    late OfferService service;
    final keineFotos = <File>[];
    final jetzt = DateTime(2026, 12, 3, 9, 0);

    Offer angebot(int rappen, {String id = 'o1', String text = 'Top Zustand'}) =>
        Offer(
          id: id,
          wantId: 'w1',
          sellerId: 's1',
          priceRappen: rappen,
          message: text,
          createdAt: jetzt,
          status: OfferStatus.neu,
        );

    setUp(() {
      repo = RepositoryMock();
      service = OfferService(repo);
    });

    // ---------- createOffer ----------
    test('createOffer: entfernt Leerzeichen und gibt das Angebot zurück', () async {
      // Arrange
      when(() => repo.createOffer('w1', 165000, 'Top Zustand', keineFotos))
          .thenAnswer((_) async => angebot(165000));
      // Act
      final result =
          await service.createOffer('w1', 165000, '  Top Zustand  ', keineFotos);
      // Assert
      expect(result.priceRappen, 165000);
      verify(() => repo.createOffer('w1', 165000, 'Top Zustand', keineFotos))
          .called(1);
    });

    test('createOffer Grenzwerte: 1 Rappen und Höchstpreis bleiben unverändert',
        () async {
      for (final rappen in [1, OfferLimits.maxPriceRappen]) {
        when(() => repo.createOffer('w1', rappen, '', keineFotos))
            .thenAnswer((_) async => angebot(rappen, text: ''));

        final result = await service.createOffer('w1', rappen, '', keineFotos);

        expect(result.priceRappen, rappen);
      }
    });

    test('createOffer Fehlerwert: Preis 0 → Fehler wird weitergegeben', () async {
      when(() => repo.createOffer('w1', 0, '', keineFotos)).thenThrow(
        const RepositoryException(
            RepositoryErrorKind.ungueltigeEingabe, 'Preis muss grösser als 0 sein.'),
      );

      await expectLater(
        () => service.createOffer('w1', 0, '', keineFotos),
        throwsA(isA<RepositoryException>().having(
            (e) => e.kind, 'kind', RepositoryErrorKind.ungueltigeEingabe)),
      );
    });

    // ---------- getOffers ----------
    test('getOffers: gibt die Liste in der Reihenfolge des Repositorys zurück',
        () async {
      when(() => repo.getOffers('w1', OfferSort.guenstigste)).thenAnswer(
          (_) async => [angebot(95000, id: 'a'), angebot(172000, id: 'b')]);

      final result = await service.getOffers('w1', OfferSort.guenstigste);

      expect(result.map((o) => o.id), ['a', 'b']);
      verify(() => repo.getOffers('w1', OfferSort.guenstigste)).called(1);
    });

    test('getOffers Grenzfall: Gesuch ohne Angebote → leere Liste', () async {
      when(() => repo.getOffers('w1', OfferSort.neueste))
          .thenAnswer((_) async => <Offer>[]);

      final result = await service.getOffers('w1', OfferSort.neueste);

      expect(result, isEmpty);
    });

    // ---------- acceptOffer ----------
    test('acceptOffer: gibt den neuen Chat zurück', () async {
      when(() => repo.acceptOffer('o1')).thenAnswer((_) async => ChatThread(
            id: 't1',
            offerId: 'o1',
            wantId: 'w1',
            buyerId: 'b1',
            sellerId: 's1',
            lastActivity: jetzt,
          ));

      final chat = await service.acceptOffer('o1');

      expect(chat.offerId, 'o1');
      expect(chat.isClosed, isFalse);
    });

    test('acceptOffer Fehlerfall: schon angenommen → Konflikt', () async {
      when(() => repo.acceptOffer('o1')).thenThrow(const RepositoryException(
          RepositoryErrorKind.konflikt, acceptConflictMessage));

      await expectLater(
        () => service.acceptOffer('o1'),
        throwsA(isA<RepositoryException>()
            .having((e) => e.kind, 'kind', RepositoryErrorKind.konflikt)),
      );
    });

    // ---------- markOffersSeen ----------
    test('markOffersSeen: kein Netz → Fehler wird bewusst ignoriert', () async {
      when(() => repo.markOffersSeen('w1')).thenThrow(const RepositoryException(
          RepositoryErrorKind.keineVerbindung, 'Keine Verbindung.'));

      await service.markOffersSeen('w1'); // darf nicht abstürzen

      verify(() => repo.markOffersSeen('w1')).called(1);
    });

    test('markOffersSeen: andere Fehler werden nicht verschluckt', () async {
      when(() => repo.markOffersSeen('w1')).thenThrow(StateError('Programmfehler'));

      await expectLater(() => service.markOffersSeen('w1'), throwsStateError);
    });
  });
}