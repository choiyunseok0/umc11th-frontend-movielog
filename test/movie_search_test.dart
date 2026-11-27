import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:movielog/data/models/tmdb_genre_dto.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';
import 'package:movielog/router/app_router.dart';
import 'package:movielog/screens/movie_detail_screen.dart';
import 'package:movielog/screens/movie_list_screen.dart';
import 'package:movielog/screens/movie_search_screen.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/widgets/movie_card.dart';

TmdbMoviePageDto _page(int page, List<int> ids) => TmdbMoviePageDto(
  page: page,
  totalPages: 2,
  totalResults: 3,
  results: ids
      .map((id) => TmdbMovieDto.fromJson({'id': id, 'title': '검색 영화 $id'}))
      .toList(),
);

class _Service extends TmdbMovieService {
  _Service() : super(Dio());
  final searches = <({int page, String query})>[];
  int discovers = 0;
  int genres = 0;
  Future<TmdbMoviePageDto> Function(int, String)? response;

  @override
  Future<List<TmdbGenreDto>> fetchGenres() async {
    genres++;
    return [];
  }

  @override
  Future<TmdbMoviePageDto> discoverMovies({
    int page = 1,
    String? withGenres,
  }) async {
    discovers++;
    return _page(page, [550]);
  }

  @override
  Future<TmdbMoviePageDto> searchMovies({
    required int page,
    required String query,
  }) async {
    searches.add((page: page, query: query));
    return response == null ? _page(page, [900]) : response!(page, query);
  }
}

void main() {
  test('빈 검색어는 요청하지 않고 검색에는 장르 API를 호출하지 않는다', () async {
    final service = _Service();
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial(query: '   ');
    expect(vm.phase, LoadPhase.idle);
    expect(service.searches, isEmpty);
    await vm.loadInitial(query: '  영화  ');
    expect(service.searches.single.query, '영화');
    expect(service.genres, 0);
    expect(service.discovers, 0);
    vm.dispose();
  });

  test('검색 더 보기 실패는 같은 검색어와 페이지로 재시도한다', () async {
    var fail = true;
    final service = _Service()
      ..response = (page, _) async {
        if (page == 1) return _page(1, [1]);
        if (fail) throw StateError('offline');
        return _page(2, [1, 2]);
      };
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial(query: '검색어');
    await vm.loadNextPage();
    expect(vm.movies.single.id, 1);
    expect(vm.nextPage, 2);
    fail = false;
    await vm.loadNextPage();
    expect(service.searches, [
      (page: 1, query: '검색어'),
      (page: 2, query: '검색어'),
      (page: 2, query: '검색어'),
    ]);
    expect(vm.movies.map((movie) => movie.id), [1, 2]);
    vm.dispose();
  });

  test('이전 검색어 첫 응답이 늦게 와도 새 결과를 덮어쓰지 않는다', () async {
    final old = Completer<TmdbMoviePageDto>();
    final service = _Service()
      ..response = (page, query) async =>
          query == '이전' ? old.future : _page(1, [2]);
    final vm = PagedMoviesViewModel(tmdbApi: service);
    final pending = vm.loadInitial(query: '이전');
    await vm.loadInitial(query: '새검색');
    old.complete(_page(1, [1]));
    await pending;
    expect(vm.movies.single.id, 2);
    expect(vm.phase, LoadPhase.ready);
    vm.dispose();
  });

  test('새 검색 후 이전 더 보기 응답이 목록에 섞이지 않는다', () async {
    final oldPage = Completer<TmdbMoviePageDto>();
    final service = _Service()
      ..response = (page, query) async {
        if (query == '이전' && page == 2) return oldPage.future;
        return _page(1, [query == '이전' ? 1 : 2]);
      };
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial(query: '이전');
    final pending = vm.loadNextPage();
    final changed = vm.loadInitial(query: '새검색');
    expect(vm.movies, isEmpty);
    await changed;
    oldPage.complete(_page(2, [999]));
    await pending;
    expect(vm.movies.single.id, 2);
    expect(vm.nextPage, 2);
    expect(vm.isLoadingMore, isFalse);
    vm.dispose();
  });

  test('검색 API는 query와 page를 보내고 빈 query는 차단한다', () async {
    final dio = Dio();
    var calls = 0;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          calls++;
          expect(options.path, '/search/movie');
          expect(options.queryParameters, {
            'query': '한글 영화',
            'page': 2,
            'language': 'ko-KR',
            'include_adult': false,
          });
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'page': 2,
                'total_pages': 2,
                'total_results': 1,
                'results': [
                  {'id': 550, 'title': '영화'},
                ],
              },
            ),
          );
        },
      ),
    );
    final service = TmdbMovieService(dio);
    expect((await service.searchMovies(page: 2, query: ' 한글 영화 ')).page, 2);
    await expectLater(
      service.searchMovies(page: 1, query: ' '),
      throwsArgumentError,
    );
    expect(calls, 1);
    dio.close();
  });

  testWidgets('검색은 제출할 때 실행하고 빈 결과·오류·재시도를 구분한다', (tester) async {
    final service = _Service()..response = (page, _) async => _page(page, []);
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: MaterialApp(home: MovieSearchScreen(onOpenMovie: (_) async {})),
      ),
    );
    await tester.tap(find.byTooltip('검색 실행'));
    await tester.pump();
    expect(service.searches, isEmpty);
    await tester.enterText(find.byKey(const Key('movieSearchQuery')), '빈검색');
    await tester.pump(const Duration(seconds: 1));
    expect(service.searches, isEmpty);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없습니다.'), findsOneWidget);
    service.response = (_, _) async => throw StateError('offline');
    await tester.enterText(find.byKey(const Key('movieSearchQuery')), '실패검색');
    await tester.tap(find.byTooltip('검색 실행'));
    await tester.pumpAndSettle();
    expect(find.text('다시 시도'), findsOneWidget);
    service.response = (page, _) async => _page(page, [900]);
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.byType(MovieCard), findsOneWidget);
    expect(service.searches.last.query, '실패검색');
    await tester.pumpWidget(const SizedBox.shrink());
    vm.dispose();
  });

  testWidgets('목록에서 검색과 상세로 이동해도 원래 목록 상태를 유지한다', (tester) async {
    final service = _Service();
    final router = AppRouter.createRouter()..go('/movies');
    await tester.pumpWidget(
      Provider<TmdbMovieService>.value(
        value: service,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    final listVm = tester
        .element(find.byType(MovieListScreen))
        .read<PagedMoviesViewModel>();
    await tester.tap(find.byTooltip('영화 검색'));
    await tester.pumpAndSettle();
    expect(find.byType(MovieSearchScreen), findsOneWidget);
    expect(service.searches, isEmpty);
    await tester.enterText(find.byKey(const Key('movieSearchQuery')), '영화');
    await tester.tap(find.byTooltip('검색 실행'));
    await tester.pumpAndSettle();
    final card = find.byType(MovieCard).first;
    await tester.tap(card);
    await tester.pumpAndSettle();
    final detail = tester.widget<MovieDetailScreen>(
      find.byType(MovieDetailScreen),
    );
    expect(detail.movieId, 900);
    expect(detail.tmdbMovie?.id, 900);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(MovieListScreen), findsOneWidget);
    expect(listVm.movies.single.id, 550);
    expect(service.discovers, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });
}
