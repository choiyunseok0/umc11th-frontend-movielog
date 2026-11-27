import 'package:movielog/screens/favorites_screen.dart';
import 'package:movielog/screens/movie_detail_screen.dart';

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
import 'package:movielog/data/services/tmdb_movie_service.dart';
import 'package:movielog/router/app_router.dart';
import 'package:movielog/view_models/auth_view_model.dart';
import 'package:movielog/view_models/favorites_view_model.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/widgets/movie_card.dart';

FavoriteResponseDto _favorite(int id) => FavoriteResponseDto(
  favoriteId: id + 100,
  movieId: id,
  createdAt: DateTime(2026),
);

TmdbMovieDto _movie(int id) => TmdbMovieDto(
  id: id,
  title: '영화 $id',
  overview: '',
  posterPath: null,
  backdropPath: null,
  releaseDate: '',
  genreIds: [],
  voteAverage: 8,
  popularity: 1,
);

class _FavoritesApi extends FavoriteApiService {
  _FavoritesApi() : super(Dio());
  List<FavoriteResponseDto> favorites = [_favorite(550)];
  Future<List<FavoriteResponseDto>> Function()? response;
  int loads = 0;
  int deletes = 0;

  @override
  Future<List<FavoriteResponseDto>> fetchMyFavorites() async {
    loads++;
    return response == null ? List.of(favorites) : response!();
  }

  @override
  Future<FavoriteCheckDto> checkFavorite({required int movieId}) async =>
      FavoriteCheckDto(
        movieId: movieId,
        isFavorite: favorites.any((item) => item.movieId == movieId),
      );

  @override
  Future<void> deleteFavorite({required int movieId}) async {
    deletes++;
    favorites.removeWhere((item) => item.movieId == movieId);
  }
}

class _Tmdb extends TmdbMovieService {
  _Tmdb() : super(Dio());
  final failures = <int>{};
  int active = 0;
  int maxActive = 0;

  @override
  Future<TmdbMovieDto> fetchMovieDetail(int movieId) async {
    active++;
    if (active > maxActive) maxActive = active;
    try {
      await Future<void>.delayed(Duration.zero);
      if (failures.contains(movieId)) throw StateError('영화 조회 실패');
      return _movie(movieId);
    } finally {
      active--;
    }
  }
}

FavoritesViewModel _vm(_FavoritesApi api, _Tmdb tmdb, SessionGuard guard) =>
    FavoritesViewModel(
      favoriteApi: api,
      tmdbApi: tmdb,
      sessionGuard: guard,
      accountId: 'test@example.com',
    );

class _Storage implements TokenStorage {
  @override
  Future<String?> readAccessToken() async => null;
  @override
  Future<void> saveAccessToken(String token) async {}
  @override
  Future<void> deleteAccessToken() async {}
}

void main() {
  test('빈 목록과 목록 전체 조회 실패를 구분한다', () async {
    final api = _FavoritesApi()..favorites = [];
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, _Tmdb(), guard);
    await vm.refresh();
    expect(vm.phase, LoadPhase.empty);
    api.response = () async => throw StateError('목록 조회 실패');
    await vm.refresh();
    expect(vm.phase, LoadPhase.error);
    expect(vm.errorMessage, isNotNull);
    vm.dispose();
  });

  test('영화 정보 한 건 실패는 다른 카드를 보존하며 재조회할 수 있다', () async {
    final api = _FavoritesApi()..favorites = [_favorite(550), _favorite(551)];
    final tmdb = _Tmdb()..failures.add(551);
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, tmdb, guard);
    await vm.refresh();
    expect(vm.phase, LoadPhase.ready);
    expect(vm.items[0].movie?.id, 550);
    expect(vm.items[1].hasMovie, isFalse);
    expect(vm.items[1].favorite.movieId, 551);
    tmdb.failures.clear();
    await vm.refresh();
    expect(vm.items.every((item) => item.hasMovie), isTrue);
    vm.dispose();
  });

  test('영화 정보 조회는 최대 5개씩 실행하고 목록 순서를 유지한다', () async {
    final api = _FavoritesApi()
      ..favorites = List.generate(12, (index) => _favorite(index + 1));
    final tmdb = _Tmdb();
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, tmdb, guard);
    await vm.refresh();
    expect(tmdb.maxActive, 5);
    expect(
      vm.items.map((item) => item.movie!.id),
      List.generate(12, (index) => index + 1),
    );
    vm.dispose();
  });

  test('이전 새로고침의 늦은 결과는 최신 목록을 덮어쓰지 않는다', () async {
    final pending = Completer<List<FavoriteResponseDto>>();
    final api = _FavoritesApi()..response = () => pending.future;
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, _Tmdb(), guard);
    final old = vm.refresh();
    api.response = () async => [];
    await vm.refresh();
    pending.complete([_favorite(550)]);
    await old;
    expect(vm.phase, LoadPhase.empty);
    expect(vm.items, isEmpty);
    vm.dispose();
  });

  test('세션 변경 뒤 이전 목록 응답을 반영하지 않는다', () async {
    final pending = Completer<List<FavoriteResponseDto>>();
    final api = _FavoritesApi()..response = () => pending.future;
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, _Tmdb(), guard);
    final loading = vm.refresh();
    guard.startSession('test@example.com');
    pending.complete([_favorite(550)]);
    await loading;
    expect(vm.isCurrent, isFalse);
    expect(vm.items, isEmpty);
    vm.dispose();
  });

  test('화면 종료 뒤 도착한 목록 응답은 반영하지 않는다', () async {
    final pending = Completer<List<FavoriteResponseDto>>();
    final api = _FavoritesApi()..response = () => pending.future;
    final guard = SessionGuard()..startSession('test@example.com');
    final vm = _vm(api, _Tmdb(), guard);
    final loading = vm.refresh();
    vm.dispose();
    pending.complete([_favorite(550)]);
    await loading;
    expect(vm.items, isEmpty);
  });

  testWidgets('마이페이지에서 진입해 상세에서 해제하고 돌아오면 목록이 갱신된다', (tester) async {
    final api = _FavoritesApi();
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
    final router = AppRouter.createRouter(auth: auth)..go('/my');
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          Provider<SessionGuard>.value(value: guard),
          Provider<FavoriteApiService>.value(value: api),
          Provider<TmdbMovieService>.value(value: _Tmdb()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('내 즐겨찾기'));
    await tester.pumpAndSettle();
    expect(find.byType(FavoritesScreen), findsOneWidget);
    expect(find.byType(MovieCard), findsOneWidget);
    await tester.tap(find.byType(MovieCard));
    await tester.pumpAndSettle();
    expect(find.byType(MovieDetailScreen), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('즐겨찾기 해제'));
    await tester.pumpAndSettle();
    expect(api.deletes, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('아직 즐겨찾기한 영화가 없습니다.'), findsOneWidget);
    expect(api.loads, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
    auth.dispose();
  });
}
