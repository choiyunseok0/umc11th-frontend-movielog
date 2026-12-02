import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:movielog/data/services/app_info_service.dart';
import 'package:movielog/router/app_router.dart';
import 'package:movielog/theme/app_theme.dart';
import 'package:movielog/view_models/about_view_model.dart';

class _DelayedInfoService extends AppInfoService {
  final result = Completer<String>();

  @override
  Future<String> getVersionLabel() => result.future;
}

void main() {
  test('버전 조회 실패는 안내 문구로 표시하고 종료 후에는 알리지 않는다', () async {
    final failedService = _DelayedInfoService();
    final failedVm = AboutViewModel(failedService);
    final failedLoad = failedVm.load();
    failedService.result.completeError(StateError('unavailable'));
    await failedLoad;
    expect(failedVm.versionLabel, '확인할 수 없음');
    failedVm.dispose();

    final delayedService = _DelayedInfoService();
    final delayedVm = AboutViewModel(delayedService);
    var notifications = 0;
    delayedVm.addListener(() => notifications++);
    final load = delayedVm.load();
    delayedVm.dispose();
    delayedService.result.complete('1.0.0 (1)');
    await load;
    expect(notifications, 0);
  });

  testWidgets('마이페이지에서 앱 정보로 이동하면 실제 버전·출처가 보이고 뒤로 돌아온다', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'MovieLog',
      packageName: 'test.movielog',
      version: '2.3.4',
      buildNumber: '17',
      buildSignature: '',
    );
    final router = AppRouter.createRouter();
    addTearDown(router.dispose);
    router.go('/my');
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('앱 정보'));
    await tester.pumpAndSettle();
    expect(find.text('버전 2.3.4 (17)'), findsOneWidget);
    expect(
      find.text(
        'This product uses the TMDB API\nbut is not endorsed or certified\nby TMDB.',
      ),
      findsOneWidget,
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('내 프로필'), findsOneWidget);
  });
}
