// test/features/auth/http_auth_repository_test.dart
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartlib_frontend/core/api_client.dart';
import 'package:smartlib_frontend/core/api_exception.dart';
import 'package:smartlib_frontend/core/auth/token_store.dart';
import 'package:smartlib_frontend/features/auth/auth_repository.dart';
import 'package:smartlib_frontend/models/app_user.dart';
import '../../support/fake_token_store.dart';
import '../../support/fixtures.dart';
import '../../support/stub_http_adapter.dart';

void main() {
  late TokenStore tokens;
  setUp(() => tokens = TokenStore(InMemoryTokenPersistence()));

  (HttpAuthRepository, StubHttpAdapter) repo(FutureOr<StubResponse> Function(RequestOptions) respond) {
    final dio = buildApiClient(tokens);
    final stub = StubHttpAdapter(respond);
    dio.httpClientAdapter = stub;
    return (HttpAuthRepository(dio, tokens), stub);
  }

  Future<String> authError(Future<Object?> Function() call) async {
    try {
      await call();
    } on AuthException catch (e) {
      return e.message;
    }
    fail('expected an AuthException');
  }

  group('login', () {
    test('posts the credentials, keeps the token, and returns the user', () async {
      final (auth, stub) = repo((_) => StubResponse(200, fixture('auth_login')));
      final user = await auth.login('aditi.sharma@thapar.edu', 'password123');

      expect(stub.requests.single.path, '/auth/login');
      expect(stub.requests.single.data, {'email': 'aditi.sharma@thapar.edu', 'password': 'password123'});
      expect(user.id, 'u1');
      expect(user.role, UserRole.student);
      expect(tokens.token, '<redacted-jwt>');
    });

    test('shows the server\'s mismatch message on a 401', () async {
      final (auth, _) = repo((_) => const StubResponse(401, {'error': "That email and password don't match our records."}));
      expect(await authError(() => auth.login('a@thapar.edu', 'wrong')), "That email and password don't match our records.");
      expect(tokens.token, isNull);
    });

    test('shows the network message when the server is unreachable', () async {
      final (auth, _) = repo((o) => throw DioException.connectionError(requestOptions: o, reason: 'refused'));
      expect(await authError(() => auth.login('a@thapar.edu', 'pw')), ApiException.networkMessage);
    });
  });

  group('register', () {
    test('keeps the token and returns the new user', () async {
      final (auth, stub) = repo((_) => StubResponse(201, fixture('auth_login')));
      final user = await auth.register('Aditi Sharma', 'aditi.sharma@thapar.edu', 'password123');
      expect(stub.requests.single.path, '/auth/register');
      expect(user.name, 'Aditi Sharma');
      expect(tokens.token, '<redacted-jwt>');
    });

    test('says plainly when the email is taken', () async {
      // The only way register can conflict, so the copy doesn't depend on
      // whatever the database error happened to say.
      final (auth, _) = repo((_) => const StubResponse(409, {'error': 'A record with that field already exists.'}));
      expect(await authError(() => auth.register('A', 'taken@thapar.edu', 'password123')),
          'An account with that email already exists.');
    });

    test('shows the backend\'s field message on a 400, not "Invalid request body"', () async {
      final (auth, _) = repo((_) => const StubResponse(400, {
            'error': 'Invalid request body',
            'details': {
              'formErrors': <String>[],
              'fieldErrors': {
                'password': ['Password must be at least 8 characters'],
              },
            },
          }));
      expect(await authError(() => auth.register('A', 'a@thapar.edu', 'short')), 'Password must be at least 8 characters');
    });
  });

  group('me', () {
    test('fetches the current user with the saved token', () async {
      await tokens.save('saved-jwt');
      final (auth, stub) = repo((_) => StubResponse(200, fixture('auth_me')));
      final user = await auth.me();
      expect(stub.requests.single.path, '/auth/me');
      expect(stub.requests.single.headers['Authorization'], 'Bearer saved-jwt');
      expect(user.email, 'aditi.sharma@thapar.edu');
    });

    test('lets a rejected token surface as UnauthorizedException', () async {
      // The controller decides what a 401 here means, so it isn't flattened
      // into an AuthException.
      await tokens.save('expired-jwt');
      final (auth, _) = repo((_) => StubResponse(401, fixture('error_401')));
      await expectLater(auth.me(), throwsA(isA<UnauthorizedException>()));
    });
  });

  group('password reset', () {
    const forgotAnswer =
        "If an account uses that email, we've sent it a link to reset the password. The link works for 30 minutes.";
    const resetAnswer = 'Your password has been changed. Log in with your new password.';
    const refusedAnswer = 'This reset link has expired or was already used. Ask for a new one.';

    Future<Object> thrown(Future<Object?> Function() call) async {
      try {
        await call();
      } catch (e) {
        return e;
      }
      fail('expected a throw');
    }

    test("asks for a link and returns the server's message", () async {
      final (auth, stub) = repo((_) => const StubResponse(200, {'message': forgotAnswer}));
      final message = await auth.requestPasswordReset('a@thapar.edu');

      expect(stub.requests.single.path, '/auth/forgot-password');
      expect(stub.requests.single.data, {'email': 'a@thapar.edu'});
      expect(message, forgotAnswer);
    });

    test('resets with the token and the new password', () async {
      final (auth, stub) = repo((_) => const StubResponse(200, {'message': resetAnswer}));
      final message = await auth.resetPassword('t0k', 'newpass123');

      expect(stub.requests.single.path, '/auth/reset-password');
      expect(stub.requests.single.data, {'token': 't0k', 'password': 'newpass123'});
      expect(message, resetAnswer);
    });

    test('both calls wait 60 seconds for a waking server', () async {
      final (auth, stub) = repo((_) => const StubResponse(200, {'message': 'ok'}));
      await auth.requestPasswordReset('a@thapar.edu');
      await auth.resetPassword('t0k', 'newpass123');

      expect(stub.requests, hasLength(2));
      for (final request in stub.requests) {
        expect(request.connectTimeout, const Duration(seconds: 60));
        expect(request.receiveTimeout, const Duration(seconds: 60));
      }
    });

    test("a refused link is a ResetLinkRefused carrying the server's message", () async {
      final (auth, _) = repo((_) => const StubResponse(400, {'error': refusedAnswer}));
      final error = await thrown(() => auth.resetPassword('stale', 'newpass123'));

      expect(error, isA<ResetLinkRefused>());
      expect((error as ResetLinkRefused).message, refusedAnswer);
    });

    test("a 400 with a field error is an AuthException with that field's message", () async {
      final (auth, _) = repo((_) => const StubResponse(400, {
            'error': 'Invalid request body',
            'details': {
              'formErrors': <String>[],
              'fieldErrors': {
                'password': ['Password must be at least 8 characters'],
              },
            },
          }));
      final error = await thrown(() => auth.resetPassword('t0k', 'short'));

      expect(error, isA<AuthException>());
      expect((error as AuthException).message, 'Password must be at least 8 characters');
    });

    test('a network failure is an AuthException', () async {
      final (auth, _) = repo((o) => throw DioException.connectionError(requestOptions: o, reason: 'refused'));

      expect(await authError(() => auth.requestPasswordReset('a@thapar.edu')), ApiException.networkMessage);
      expect(await authError(() => auth.resetPassword('t0k', 'newpass123')), ApiException.networkMessage);
    });

    test('a failed request for a link is always an AuthException, never ResetLinkRefused', () async {
      final (auth, _) = repo((_) => const StubResponse(400, {'error': 'Invalid request body'}));

      expect(await authError(() => auth.requestPasswordReset('not-an-email')), 'Invalid request body');
    });

    test('neither call saves a session token', () async {
      await tokens.save('old');
      final (auth, _) = repo((_) => const StubResponse(200, {'message': 'ok', 'token': 'new-jwt'}));
      await auth.requestPasswordReset('a@thapar.edu');
      await auth.resetPassword('t0k', 'newpass123');

      expect(tokens.token, 'old');
    });
  });

  group('MockAuthRepository password reset', () {
    test('answers the server copy and records each request in call order', () async {
      final mock = MockAuthRepository();

      expect(await mock.requestPasswordReset('a@thapar.edu'),
          "If an account uses that email, we've sent it a link to reset the password. The link works for 30 minutes.");
      expect(await mock.resetPassword('t1', 'pass-one-1'), 'Your password has been changed. Log in with your new password.');
      await mock.requestPasswordReset('b@thapar.edu');
      await mock.resetPassword('t2', 'pass-two-2');

      expect(mock.forgotRequests, ['a@thapar.edu', 'b@thapar.edu']);
      expect(mock.resetRequests, [('t1', 'pass-one-1'), ('t2', 'pass-two-2')]);
    });

    test('records the request before it awaits the result, so a test can make it throw or hang', () async {
      final hang = Completer<String>();
      final mock = MockAuthRepository()
        ..requestResult = (() => hang.future)
        ..resetResult = (() async => throw ResetLinkRefused('gone'));

      final pending = mock.requestPasswordReset('a@thapar.edu');
      expect(mock.forgotRequests, ['a@thapar.edu']);
      hang.complete('late answer');
      expect(await pending, 'late answer');

      await expectLater(mock.resetPassword('t0k', 'newpass123'), throwsA(isA<ResetLinkRefused>()));
      expect(mock.resetRequests, [('t0k', 'newpass123')]);
    });
  });
}
