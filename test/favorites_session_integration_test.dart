import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:movielog/core/network/auth_interceptor.dart';
import 'package:movielog/core/network/movie_log_client.dart';
import 'package:movielog/core/network/token_storage.dart';
import 'package:movielog/core/session/auth_session_bridge.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/data/models/member_info.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/services/auth_api_service.dart';
import 'package:movielog/data/services/favorite_api_service.dart';
import 'package:movielog/data/services/member_api_service.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';
import 'package:movielog/router/app_router.dart';
import 'package:movielog/screens/login_screen.dart';
import 'package:movielog/view_models/auth_view_model.dart';
import 'package:movielog/view_models/favorite_detail_view_model.dart';
import 'package:movielog/view_models/favorites_view_model.dart';
import 'package:movielog/view_models/load_phase.dart';

class _Storage implements TokenStorage {
  String? token = 'test-account-a-token';
  int deletes = 0;

  @override
  Future<String?> readAccessToken() async => token;
  @override
  Future<void> saveAccessToken(String token) async {
    this.token = token;
  }

  @override
  Future<void> deleteAccessToken() async {
    deletes++;
    token = null;
  }
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);
  final Future<ResponseBody> Function(RequestOptions) respond;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) => respond(options);
  @override
  void close({bool force = false}) {}
}

ResponseBody _body(
  Object? result, {
  int status = 200,
  String code = 'COMMON200',
}) => ResponseBody.fromString(
  jsonEncode({
    'isSuccess': status < 400,
    'code': code,
    'message': '테스트 응답',
    'result': result,
  }),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

class _Harness {
  _Harness() {
    storage = _Storage();
    final interceptor = AuthInterceptor(storage);
    clients = MovieLogClients(storage, interceptor);
    auth =
        AuthViewModel(
            AuthApiService(clients.public),
            MemberApiService(clients.authenticated),
            storage,
          )
          ..status = AuthStatus.signedIn
          ..member = MemberInfo(
            email: 'a@example.com',
            nickname: '계정A',
            createdAt: DateTime(2026),
          );
    interceptor.sessionVersion = () => auth.sessionVersion;
    interceptor.onSessionExpired = auth.expireSession;
    bridge = AuthSessionBridge(
      authSignals: auth,
      sessionVersion: () => auth.sessionVersion,
      verifiedEmail: () =>
          auth.status == AuthStatus.signedIn ? auth.member?.email : null,
    );
    favorites = FavoriteApiService(clients.authenticated);
  }

  late final _Storage storage;
  late final MovieLogClients clients;
  late final AuthViewModel auth;
  late final AuthSessionBridge bridge;
  late final FavoriteApiService favorites;

  void dispose() {
    bridge.dispose();
    auth.dispose();
    clients.close();
  }
}

const _movie = TmdbMovieDto(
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

class _Tmdb extends TmdbMovieService {
  _Tmdb() : super(Dio());
  @override
  Future<TmdbMovieDto> fetchMovieDetail(int movieId) async => _movie;
}

void main() {
  for (final failure in ['network', '403']) {
    test('즐겨찾기 $failure 실패는 로그인과 토큰을 유지한다', () async {
      final h = _Harness();
      h.clients.authenticated.httpClientAdapter = _Adapter((options) async {
        if (failure == 'network') {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        return _body(null, status: 403, code: 'FAVORITE403_1');
      });
      final vm = FavoriteDetailViewModel(
        movieId: 550,
        favoriteApi: h.favorites,
        sessionGuard: h.bridge.guard,
        accountId: 'a@example.com',
      );
      await vm.load();
      expect(vm.errorMessage, isNotNull);
      expect(h.auth.status, AuthStatus.signedIn);
      expect(h.storage.deletes, 0);
      expect(h.storage.token, 'test-account-a-token');
      vm.dispose();
      h.dispose();
    });
  }

  test('계정 전환 후 이전 즐겨찾기와 늦은 401을 새 세션에 반영하지 않는다', () async {
    final h = _Harness();
    final requested = Completer<void>();
    final oldResponse = Completer<ResponseBody>();
    h.clients.authenticated.httpClientAdapter = _Adapter((options) async {
      if (options.path == '/v8/favorites') {
        if (options.headers['Authorization'] == 'Bearer test-account-a-token') {
          requested.complete();
          return oldResponse.future;
        }
        return _body([]);
      }
      return _body({
        'email': 'b@example.com',
        'nickname': '계정B',
        'createdAt': '2026-11-27T00:00:00Z',
      });
    });
    h.clients.public.httpClientAdapter = _Adapter((options) async {
      expect(options.path, '/v8/auth/login');
      expect(options.headers.containsKey('Authorization'), isFalse);
      return _body({'nickname': '계정B', 'accessToken': 'test-account-b-token'});
    });
    final oldVm = FavoritesViewModel(
      favoriteApi: h.favorites,
      tmdbApi: _Tmdb(),
      sessionGuard: h.bridge.guard,
      accountId: 'a@example.com',
    );
    final loading = oldVm.refresh();
    await requested.future;
    await h.auth.logout();
    await h.auth.login('b@example.com', 'test-password');
    await h.auth.loadMember();
    expect(h.bridge.guard.accountId, 'b@example.com');
    oldResponse.complete(_body(null, status: 401, code: 'AUTH401_4'));
    await loading;
    expect(oldVm.items, isEmpty);
    expect(oldVm.isCurrent, isFalse);
    expect(h.auth.status, AuthStatus.signedIn);
    expect(h.storage.token, 'test-account-b-token');
    expect(h.storage.deletes, 1);
    final newVm = FavoritesViewModel(
      favoriteApi: h.favorites,
      tmdbApi: _Tmdb(),
      sessionGuard: h.bridge.guard,
      accountId: 'b@example.com',
    );
    await newVm.refresh();
    expect(newVm.phase, LoadPhase.empty);
    newVm.dispose();
    oldVm.dispose();
    h.dispose();
  });

  testWidgets('즐겨찾기 토큰 만료는 로그인 화면에서 한 번 안내한다', (tester) async {
    final h = _Harness();
    var requests = 0;
    h.clients.authenticated.httpClientAdapter = _Adapter((options) async {
      expect(options.headers['Authorization'], 'Bearer test-account-a-token');
      requests++;
      return _body(null, status: 401, code: 'AUTH401_4');
    });
    await tester.runAsync(
      () => expectLater(
        h.favorites.checkFavorite(movieId: 550),
        throwsA(isA<DioException>()),
      ),
    );
    final router = AppRouter.createRouter(auth: h.auth)
      ..go('/movies/550', extra: _movie);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.auth),
          Provider<SessionGuard>.value(value: h.bridge.guard),
          Provider<FavoriteApiService>.value(value: h.favorites),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(h.auth.status, AuthStatus.signedOut);
    expect(h.storage.deletes, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('로그인이 만료됐어요. 다시 로그인해 주세요.'), findsOneWidget);
    expect(h.storage.deletes, 1);
    expect(h.storage.token, isNull);
    expect(h.bridge.guard.accountId, isNull);
    expect(h.auth.sessionExpired, isFalse);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await h.auth.logout();
    await tester.pumpAndSettle();
    expect(find.text('로그인이 만료됐어요. 다시 로그인해 주세요.'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
    h.dispose();
  });
}
