import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:movielog/data/models/tmdb_genre_dto.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';
import 'package:movielog/screens/movie_list_screen.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';

TmdbMoviePageDto _page(int page, List<int> ids, {int total = 2}) =>
    TmdbMoviePageDto(
      page: page,
      totalPages: total,
      totalResults: 1000,
      results: ids
          .map((id) => TmdbMovieDto.fromJson({'id': id, 'title': '영화 $id'}))
          .toList(),
    );

class _Service extends TmdbMovieService {
  _Service(this.respond) : super(Dio());
  final Future<TmdbMoviePageDto> Function(int, String?) respond;
  final requests = <({int page, String? genres})>[];

  @override
  Future<List<TmdbGenreDto>> fetchGenres() async => [
    const TmdbGenreDto(id: 28, name: '액션'),
    const TmdbGenreDto(id: 12, name: '모험'),
  ];

  @override
  Future<TmdbMoviePageDto> discoverMovies({int page = 1, String? withGenres}) {
    requests.add((page: page, genres: withGenres));
    return respond(page, withGenres);
  }
}

void main() {
  test('첫 페이지 한 번 조회, 다음 페이지 실패 재시도와 영화 ID 중복 제거', () async {
    var fail = true;
    final service = _Service((page, _) async {
      if (page == 1) return _page(1, [550, 550, 551]);
      if (fail) throw StateError('offline');
      return _page(2, [551, 552]);
    });
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial(genreIds: [28, 12]);
    expect(service.requests.length, 1);
    expect(vm.movies.map((movie) => movie.id), [550, 551]);
    await vm.loadNextPage();
    expect(vm.nextPage, 2);
    expect(vm.phase, LoadPhase.ready);
    expect(vm.loadMoreError, isNotNull);
    expect(vm.movies.length, 2);
    fail = false;
    await vm.loadNextPage();
    expect(service.requests.map((request) => request.page), [1, 2, 2]);
    expect(
      service.requests.every((request) => request.genres == '28|12'),
      isTrue,
    );
    expect(vm.movies.map((movie) => movie.id), [550, 551, 552]);
    expect(vm.hasMore, isFalse);
    vm.dispose();
  });

  test('더 보기 중 중복 요청을 막는다', () async {
    final gate = Completer<TmdbMoviePageDto>();
    final service = _Service(
      (page, _) async => page == 1 ? _page(1, [1]) : gate.future,
    );
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial();
    final loading = vm.loadNextPage();
    expect(vm.isLoadingMore, isTrue);
    await vm.loadNextPage();
    expect(service.requests.length, 2);
    expect(vm.movies.length, 1);
    gate.complete(_page(2, [2]));
    await loading;
    expect(vm.isLoadingMore, isFalse);
    vm.dispose();
  });

  test('장르 변경 후 늦은 이전 장르 페이지를 무시한다', () async {
    final oldPage = Completer<TmdbMoviePageDto>();
    final service = _Service((page, genres) async {
      if (page == 2 && genres == '28') return oldPage.future;
      return _page(1, [genres == '12' ? 12 : 28]);
    });
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial(genreIds: [28]);
    final loading = vm.loadNextPage();
    final changed = vm.selectGenres([12]);
    expect(vm.movies, isEmpty);
    await changed;
    oldPage.complete(_page(2, [999]));
    await loading;
    expect(vm.movies.single.id, 12);
    expect(vm.nextPage, 2);
    expect(vm.isLoadingMore, isFalse);
    vm.dispose();
  });

  test('서버 total_pages가 커도 500까지만 요청한다', () async {
    final service = _Service(
      (page, _) async => _page(page, [page], total: 900),
    );
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial();
    for (var page = 2; page <= 500; page++) {
      await vm.loadNextPage();
    }
    await vm.loadNextPage();
    expect(vm.totalPages, 500);
    expect(vm.hasMore, isFalse);
    expect(service.requests.last.page, 500);
    expect(service.requests.length, 500);
    vm.dispose();
  });

  test('잘못된 페이지 응답을 적용하지 않고 첫 페이지를 재시도한다', () async {
    var invalid = true;
    final service = _Service(
      (page, _) async => _page(invalid ? 2 : page, [550]),
    );
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial();
    expect(vm.phase, LoadPhase.error);
    expect(vm.movies, isEmpty);
    invalid = false;
    await vm.loadInitial();
    expect(vm.movies.single.id, 550);
    expect(service.requests.every((request) => request.page == 1), isTrue);
    vm.dispose();
  });

  test('새로고침 실패 후 기존 다음 페이지 번호를 유지한다', () async {
    var fail = false;
    final service = _Service((page, _) async {
      if (fail) throw StateError('offline');
      return _page(page, [page], total: 3);
    });
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial();
    await vm.loadNextPage();
    fail = true;
    await vm.refresh();
    vm.dismissError();
    expect(vm.movies.map((movie) => movie.id), [1, 2]);
    expect(vm.nextPage, 3);
    fail = false;
    await vm.loadNextPage();
    expect(service.requests.last.page, 3);
    expect(vm.movies.map((movie) => movie.id), [1, 2, 3]);
    vm.dispose();
  });

  testWidgets('더 보기 버튼은 로딩 후 다음 페이지를 추가하고 끝을 표시한다', (tester) async {
    final gate = Completer<TmdbMoviePageDto>();
    final service = _Service(
      (page, _) async => page == 1 ? _page(1, [550]) : gate.future,
    );
    final vm = PagedMoviesViewModel(tmdbApi: service);
    await vm.loadInitial();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: const MaterialApp(home: MovieListScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('더 보기'));
    await tester.pump();
    expect(vm.isLoadingMore, isTrue);
    expect(vm.movies.single.id, 550);
    gate.complete(_page(2, [551]));
    await tester.pumpAndSettle();
    expect(vm.movies.map((movie) => movie.id), [550, 551]);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(find.text('더 이상 조회할 페이지가 없습니다.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    vm.dispose();
  });
}
