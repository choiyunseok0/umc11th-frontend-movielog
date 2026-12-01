import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/core/session/auth_session_bridge.dart';
import 'package:movielog/core/utils/safe_notify.dart';

class _Notifier extends ChangeNotifier with SafeNotify {}

void main() {
  test('내 정보 확인 후 세션을 시작하고 같은 계정 재로그인도 이전 응답을 무효화한다', () {
    final signals = ValueNotifier(0);
    var version = 1;
    String? email;
    final bridge = AuthSessionBridge(
      authSignals: signals,
      sessionVersion: () => version,
      verifiedEmail: () => email,
    );
    final guard = bridge.guard;
    expect(guard.accountId, isNull);
    email = 'test@example.com';
    signals.value++;
    final generation = guard.generation;
    expect(guard.isCurrent(generation, email), isTrue);
    signals.value++;
    expect(guard.generation, generation);
    version++;
    signals.value++;
    expect(guard.isCurrent(generation, email), isFalse);
    final reloginGeneration = guard.generation;
    email = null;
    signals.value++;
    expect(guard.accountId, isNull);
    expect(guard.isCurrent(reloginGeneration, 'test@example.com'), isFalse);
    bridge.dispose();
    final disposedGeneration = guard.generation;
    signals.value++;
    expect(guard.generation, disposedGeneration);
    signals.dispose();
  });

  test('계정 변경 시 이전 계정 응답을 무효화한다', () {
    final signals = ValueNotifier(0);
    var email = 'first@example.com';
    final bridge = AuthSessionBridge(
      authSignals: signals,
      sessionVersion: () => 1,
      verifiedEmail: () => email,
    );
    final generation = bridge.guard.generation;
    email = 'second@example.com';
    signals.value++;
    expect(bridge.guard.isCurrent(generation, 'first@example.com'), isFalse);
    expect(bridge.guard.accountId, 'second@example.com');
    bridge.dispose();
    signals.dispose();
  });

  test('dispose 뒤에는 SafeNotify가 알림을 보내지 않는다', () {
    final notifier = _Notifier();
    var count = 0;
    notifier.addListener(() => count++);
    notifier.notifyIfAlive();
    expect(count, 1);
    notifier.dispose();
    expect(notifier.isDisposed, isTrue);
    notifier.notifyIfAlive();
    expect(count, 1);
  });
}
