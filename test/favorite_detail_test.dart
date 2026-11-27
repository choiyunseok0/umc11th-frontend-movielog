import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:movielog/core/network/token_storage.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/data/models/favorite_check_dto.dart';
import 'package:movielog/data/models/favorite_response_dto.dart';
import 'package:movielog/data/models/member_info.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/services/auth_api_service.dart';
import 'package:movielog/data/services/favorite_api_service.dart';
import 'package:movielog/data/services/member_api_service.dart';
import 'package:movielog/router/app_router.dart';
import 'package:movielog/view_models/auth_view_model.dart';
import 'package:movielog/view_models/favorite_detail_view_model.dart';

class _Api extends FavoriteApiService {
  _Api() : super(Dio());
  bool favorite = false;
  int checks = 0;
  int adds = 0;
  int deletes = 0;
  Completer<void>? addGate;
  DioException? addError;
  bool failCheck = false;

  @override
  Future<FavoriteCheckDto> checkFavorite({required int movieId}) async {
    checks++;
    if (failCheck) throw StateError('조회 실패');
    return FavoriteCheckDto(movieId: movieId, isFavorite: favorite);
  }

  @override
  Future<FavoriteResponseDto> addFavorite({required int movieId}) async {
    adds++;
    await addGate?.future;
    if (addError != null) throw addError!;
    favorite = true;
    return FavoriteResponseDto(
      favoriteId: 73,
      movieId: movieId,
      createdAt: DateTime(2026),
    );
  }

  @override
  Future<void> deleteFavorite({required int movieId}) async {
    deletes++;
    favorite = false;
  }
}

FavoriteDetailViewModel _vm(_Api api, SessionGuard guard) =>
    FavoriteDetailViewModel(
      movieId: 550,
      favoriteApi: api,
      sessionGuard: guard,
      accountId: 'test@example.com',
    );

DioException _error(String code, int status) {
  final options = RequestOptions(path: '/v8/favorites');
  return DioException(
    requestOptions: options,
    response: Response(
      requestOptions: options,
      statusCode: status,
      data: {'code': code},
    ),
  );
}

class _Storage implements TokenStorage {
  @override
  Future<String?> readAccessToken() async => null;
  @override
  Future<void> saveAccessToken(String token) async {}
  @override
  Future<void> deleteAccessToken() async {}
}

void main() {
  test('서버 성공 후 아이콘을 바꾸고 저장 중 중복 요청을 막는다', () async {
    final api = _Api()..addGate = Completer<void>();
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, guard);
    await vm.load();
    final saving = vm.toggle();
    expect(vm.isSaving, isTrue);
    expect(vm.isFavorite, isFalse);
    await vm.toggle();
    expect(api.adds, 1);
    api.addGate!.complete();
    await saving;
    expect(vm.isFavorite, isTrue);
    await vm.toggle();
    expect(vm.isFavorite, isFalse);
    expect(api.deletes, 1);
    vm.dispose();
  });

  test('timeout 뒤 자동 POST 재요청 없이 이전 상태를 유지한다', () async {
    final api = _Api()
      ..addError = DioException(
        requestOptions: RequestOptions(path: '/v8/favorites'),
        type: DioExceptionType.receiveTimeout,
      );
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, guard);
    await vm.load();
    await vm.toggle();
    expect(vm.isFavorite, isFalse);
    expect(vm.errorMessage, isNotNull);
    expect(api.adds, 1);
    vm.dispose();
  });

  test('등록 충돌은 POST를 반복하지 않고 GET으로 맞춘다', () async {
    final api = _Api()..addError = _error('FAVORITE409_1', 409);
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, guard);
    await vm.load();
    api.favorite = true;
    await vm.toggle();
    expect(api.adds, 1);
    expect(api.checks, 2);
    expect(vm.isFavorite, isTrue);
    expect(vm.errorMessage, isNull);
    vm.dispose();
  });

  test('회원 없음 오류는 즐겨찾기 충돌과 구분한다', () async {
    final api = _Api()..addError = _error('MEMBER404_1', 404);
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, guard);
    await vm.load();
    await vm.toggle();
    expect(api.checks, 1);
    expect(vm.errorMessage, '회원 정보를 찾을 수 없습니다.');
    vm.dispose();
  });

  test('첫 조회 실패 후 재시도할 수 있고 확인 전에는 등록하지 않는다', () async {
    final api = _Api()..failCheck = true;
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, guard);
    await vm.load();
    await vm.toggle();
    expect(api.adds, 0);
    expect(vm.hasLoadedStatus, isFalse);
    api.failCheck = false;
    await vm.load();
    expect(vm.hasLoadedStatus, isTrue);
    vm.dispose();
  });

  test('같은 계정이라도 새 세션이면 이전 저장 응답을 무시한다', () async {
    final api = _Api()..addGate = Completer<void>();
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, guard);
    await vm.load();
    final saving = vm.toggle();
    guard.startSession('test@example.com');
    api.addGate!.complete();
    await saving;
    expect(vm.isCurrent, isFalse);
    expect(vm.isFavorite, isFalse);
    vm.dispose();
  });

  test('dispose 뒤 도착한 응답은 상태를 변경하거나 알리지 않는다', () async {
    final api = _Api()..addGate = Completer<void>();
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, guard);
    await vm.load();
    final saving = vm.toggle();
    vm.dispose();
    api.addGate!.complete();
    await saving;
    expect(vm.isFavorite, isFalse);
  });

  test('서비스는 movieId 경로와 wrapper, 해제 200을 처리한다', () async {
    final dio = Dio();
    final requests = <String>[];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add('${options.method} ${options.path}');
          Object? result;
          if (options.method == 'POST') {
            expect(options.data, {'movieId': 550});
            result = {
              'favoriteId': 73,
              'movieId': 550,
              'createdAt': '2026-11-27T00:00:00Z',
            };
          } else if (options.method == 'GET') {
            result = options.path.endsWith('/550') ? {'isFavorite': true} : [];
          }
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: options.method == 'POST' ? 201 : 200,
              data: {
                'isSuccess': true,
                'code': 'COMMON200',
                'message': '성공',
                'result': result,
              },
            ),
          );
        },
      ),
    );
    final service = FavoriteApiService(dio);
    expect((await service.addFavorite(movieId: 550)).favoriteId, 73);
    expect((await service.checkFavorite(movieId: 550)).isFavorite, isTrue);
    expect(await service.fetchMyFavorites(), isEmpty);
    await service.deleteFavorite(movieId: 550);
    expect(requests, [
      'POST /v8/favorites',
      'GET /v8/favorites/550',
      'GET /v8/favorites',
      'DELETE /v8/favorites/550',
    ]);
    dio.close();
  });

  testWidgets('상세 진입 조회와 등록·해제 결과가 북마크에 반영된다', (tester) async {
    final api = _Api();
    final guard = SessionGuard()..startSession('test@example.com');
    final auth =
        AuthViewModel(
            AuthApiService(Dio()),
            MemberApiService(Dio()),
            _Storage(),
          )
          ..status = AuthStatus.signedIn
          ..member = MemberInfo(
            email: 'test@example.com',
            nickname: '테스트',
            createdAt: DateTime(2026),
          );
    const movie = TmdbMovieDto(
      id: 550,
      title: '테스트 영화',
      overview: '',
      posterPath: null,
      backdropPath: null,
      releaseDate: '',
      genreIds: [],
      voteAverage: 8,
      popularity: 1,
    );
    final router = AppRouter.createRouter(auth: auth)
      ..go('/movies/550', extra: movie);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          Provider<SessionGuard>.value(value: guard),
          Provider<FavoriteApiService>.value(value: api),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(api.checks, 1);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('즐겨찾기 등록'));
    await tester.tap(find.byTooltip('즐겨찾기 등록'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('즐겨찾기 해제'), findsOneWidget);
    expect(find.text('즐겨찾기에 추가했습니다.'), findsOneWidget);
    await tester.tap(find.byTooltip('즐겨찾기 해제'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('즐겨찾기 등록'), findsOneWidget);
    expect(api.deletes, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
    auth.dispose();
  });
}
