import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:refind/application/services/auth_service.dart';
import 'package:refind/data/refind_repository.dart';
import 'package:refind/data/repository_exception.dart';
import 'package:refind/model/model.dart';

/// Mock des Repositorys mit mocktail (wie Moq in C#).
/// Heisst nicht MockRefindRepository, weil es diese Klasse in lib/data schon gibt.
class RepositoryMock extends Mock implements RefindRepository {}

void main() {
  group('MykytaPanteleiUnitTest2 – AuthService', () {
    late RepositoryMock repo;
    late AuthService service;
    final jetzt = DateTime(2026, 12, 10, 8, 30);

    User nutzer() => User(
          id: 'u1',
          displayName: 'Nick',
          cityId: 351,
          radiusKm: 20,
          memberSince: jetzt,
        );

    setUp(() {
      repo = RepositoryMock();
      service = AuthService(repo);
    });

    // ---------- signUp ----------
    test('signUp: Name und Mail werden getrimmt, das Passwort nicht', () async {
      // Arrange
      when(() => repo.signUp('Nick', 'nick@refind.test', ' geheim 123 '))
          .thenAnswer((_) async {});
      // Act
      await service.signUp('  Nick ', ' nick@refind.test  ', ' geheim 123 ');
      // Assert: Leerzeichen im Passwort gehören zum Passwort
      verify(() => repo.signUp('Nick', 'nick@refind.test', ' geheim 123 '))
          .called(1);
    });

    test('signUp Fehlerfall: Mail schon registriert → Fehler wird weitergegeben',
        () async {
      when(() => repo.signUp('Nick', 'ben@refind.test', 'refind123')).thenThrow(
          const RepositoryException(RepositoryErrorKind.ungueltigeEingabe,
              'Die Registrierung ist nicht möglich.'));

      await expectLater(
        () => service.signUp('Nick', 'ben@refind.test', 'refind123'),
        throwsA(isA<RepositoryException>()),
      );
    });

    // ---------- signIn ----------
    test('signIn: gibt das angemeldete Profil zurück', () async {
      when(() => repo.signIn('nick@refind.test', 'refind123'))
          .thenAnswer((_) async => nutzer());

      final user = await service.signIn('  nick@refind.test ', 'refind123');

      expect(user.displayName, 'Nick');
      verify(() => repo.signIn('nick@refind.test', 'refind123')).called(1);
    });

    test('signIn Grenzfall: Mail nur aus Leerzeichen wird zu leerem Text',
        () async {
      when(() => repo.signIn('', 'refind123')).thenThrow(const RepositoryException(
          RepositoryErrorKind.ungueltigeEingabe, 'Bitte gib eine Mailadresse ein.'));

      await expectLater(
        () => service.signIn('    ', 'refind123'),
        throwsA(isA<RepositoryException>()),
      );
      verify(() => repo.signIn('', 'refind123')).called(1);
    });

    test('signIn Fehlerfall: Mail noch nicht bestätigt (UC1)', () async {
      when(() => repo.signIn('neu@refind.test', 'refind123')).thenThrow(
          const RepositoryException(RepositoryErrorKind.mailNichtBestaetigt,
              'Bitte bestätige zuerst deine Mailadresse.'));

      await expectLater(
        () => service.signIn('neu@refind.test', 'refind123'),
        throwsA(isA<RepositoryException>().having(
            (e) => e.kind, 'kind', RepositoryErrorKind.mailNichtBestaetigt)),
      );
    });

    // ---------- resendConfirmation ----------
    test('resendConfirmation: schickt die Mail an die getrimmte Adresse', () async {
      when(() => repo.resendConfirmation('neu@refind.test'))
          .thenAnswer((_) async {});

      await service.resendConfirmation(' neu@refind.test ');

      verify(() => repo.resendConfirmation('neu@refind.test')).called(1);
    });

    // ---------- restoreSession ----------
    test('restoreSession: gültige Sitzung → Profil', () async {
      when(() => repo.getMyProfile()).thenAnswer((_) async => nutzer());

      final user = await service.restoreSession();

      expect(user?.id, 'u1');
    });

    test('restoreSession: Sitzung abgelaufen → null statt Fehler', () async {
      when(() => repo.getMyProfile()).thenThrow(const RepositoryException(
          RepositoryErrorKind.nichtBerechtigt, 'Bitte melde dich an.'));

      final user = await service.restoreSession();

      expect(user, isNull);
    });

    test('restoreSession Fehlerfall: kein Netz → Fehler wird weitergegeben',
        () async {
      when(() => repo.getMyProfile()).thenThrow(const RepositoryException(
          RepositoryErrorKind.keineVerbindung, 'Keine Verbindung.'));

      await expectLater(
        () => service.restoreSession(),
        throwsA(isA<RepositoryException>().having(
            (e) => e.kind, 'kind', RepositoryErrorKind.keineVerbindung)),
      );
    });

    // ---------- getMyEmail ----------
    test('getMyEmail: gibt die Mailadresse des Kontos zurück', () async {
      when(() => repo.getMyEmail()).thenAnswer((_) async => 'nick@refind.test');

      expect(await service.getMyEmail(), 'nick@refind.test');
    });
  });
}
