import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/storage/token_storage.dart';
import 'package:biletflow/features/auth/domain/auth_state.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';

import '../../test_env.dart';

void main() {
  setUp(loadTestEnv);

  ProviderContainer makeContainer(TokenStorage storage) {
    final container = ProviderContainer(
      overrides: [tokenStorageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'starts unknown and settles to unauthenticated with no stored token',
    () async {
      final container = makeContainer(InMemoryTokenStorage());

      expect(container.read(authControllerProvider).status, AuthStatus.unknown);

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(
        container.read(authControllerProvider).status,
        AuthStatus.unauthenticated,
      );
    },
  );

  test('restores an existing session from stored token', () async {
    final storage = InMemoryTokenStorage();
    await storage.writeAccessToken('persisted-token');
    final container = makeContainer(storage);

    container.read(authControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 400));

    expect(container.read(authControllerProvider).isAuthenticated, isTrue);
  });

  test('signIn persists the token and flips status to authenticated', () async {
    final storage = InMemoryTokenStorage();
    final container = makeContainer(storage);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'staff@biletflow.test', password: 'secret');

    final state = container.read(authControllerProvider);
    expect(state.isAuthenticated, isTrue);
    expect(state.user?.email, 'staff@biletflow.test');
    expect(await storage.readAccessToken(), isNotNull);
  });

  test('signIn surfaces a validation error and stays signed out', () async {
    final container = makeContainer(InMemoryTokenStorage());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'not-an-email', password: 'secret');

    final state = container.read(authControllerProvider);
    expect(state.status, AuthStatus.unauthenticated);
    expect(state.errorMessage, isNotNull);
  });

  test('restored demo session retains the signed-in identity', () async {
    final storage = InMemoryTokenStorage();
    final first = makeContainer(storage);
    first.read(authControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await first
        .read(authControllerProvider.notifier)
        .signIn(email: 'aigerim@biletflow.test', password: 'secret');
    final second = makeContainer(storage);
    second.read(authControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(
      second.read(authControllerProvider).user?.email,
      'aigerim@biletflow.test',
    );
  });

  test('signOut clears the stored token', () async {
    final storage = InMemoryTokenStorage();
    final container = makeContainer(storage);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'staff@biletflow.test', password: 'secret');
    await container.read(authControllerProvider.notifier).signOut();

    expect(container.read(authControllerProvider).isAuthenticated, isFalse);
    expect(await storage.readAccessToken(), isNull);
  });
}
