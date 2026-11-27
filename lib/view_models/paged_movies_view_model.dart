import 'package:flutter/foundation.dart';

import '../core/utils/safe_notify.dart';
import '../data/models/tmdb_genre_dto.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/tmdb_movie_service.dart';
import 'load_phase.dart';

class PagedMoviesViewModel extends ChangeNotifier with SafeNotify {
  PagedMoviesViewModel({required this.tmdbApi});

  final TmdbMovieService tmdbApi;
  static const maxTmdbPage = 500;

  LoadPhase phase = LoadPhase.idle;
  List<TmdbMovieDto> movies = const [];
  List<TmdbGenreDto> genres = const [];
  List<int> selectedGenreIds = const [];
  int nextPage = 1;
  int totalPages = 1;
  bool isLoadingMore = false;
  bool isRefreshing = false;
  String? errorMessage;
  String? loadMoreError;
  int _requestGeneration = 0;
  String _query = '';

  bool get isLoading => phase == LoadPhase.loading;
  bool get hasMore => nextPage <= totalPages && nextPage <= maxTmdbPage;
  bool _canApply(int generation) =>
      !isDisposed && generation == _requestGeneration;

  Future<void> loadInitial({
    List<int>? genreIds,
    String? query,
    bool keepMovies = false,
  }) async {
    if (isDisposed || (query != null && query.trim().isEmpty)) return;
    _query = query?.trim() ?? '';
    final requestedQuery = _query;
    final previousNextPage = nextPage;
    final previousTotalPages = totalPages;
    final generation = ++_requestGeneration;
    selectedGenreIds = List.unmodifiable(genreIds ?? selectedGenreIds);
    final requestedGenres = selectedGenreIds;
    phase = LoadPhase.loading;
    errorMessage = null;
    loadMoreError = null;
    isLoadingMore = false;
    isRefreshing = keepMovies;
    if (!keepMovies) movies = const [];
    nextPage = 1;
    totalPages = 1;
    notifyIfAlive();

    try {
      if (requestedQuery.isEmpty && genres.isEmpty) {
        final result = await tmdbApi.fetchGenres();
        if (!_canApply(generation)) return;
        genres = List.unmodifiable(result);
      }
      final page = await _fetchPage(1, requestedGenres, requestedQuery);
      if (!_canApply(generation)) return;
      movies = _dedupe(page.results, const []);
      _advancePage(page);
      phase = movies.isEmpty ? LoadPhase.empty : LoadPhase.ready;
    } catch (_) {
      if (!_canApply(generation)) return;
      if (keepMovies && movies.isNotEmpty) {
        nextPage = previousNextPage;
        totalPages = previousTotalPages;
      }
      phase = LoadPhase.error;
      errorMessage = requestedQuery.isEmpty
          ? '영화를 불러오지 못했어요. 다시 시도해 주세요.'
          : '검색 결과를 불러오지 못했어요. 다시 시도해 주세요.';
    } finally {
      if (_canApply(generation)) {
        isRefreshing = false;
        notifyIfAlive();
      }
    }
  }

  Future<void> loadNextPage() async {
    if (isDisposed || isLoadingMore || !hasMore || phase != LoadPhase.ready) {
      return;
    }
    final generation = _requestGeneration;
    final pageToLoad = nextPage;
    final requestedQuery = _query;
    final requestedGenres = selectedGenreIds;
    isLoadingMore = true;
    loadMoreError = null;
    notifyIfAlive();
    try {
      final page = await _fetchPage(
        pageToLoad,
        requestedGenres,
        requestedQuery,
      );
      if (!_canApply(generation)) return;
      movies = [...movies, ..._dedupe(page.results, movies)];
      _advancePage(page);
    } catch (_) {
      if (!_canApply(generation)) return;
      loadMoreError = '다음 페이지를 불러오지 못했어요.';
    } finally {
      if (_canApply(generation)) {
        isLoadingMore = false;
        notifyIfAlive();
      }
    }
  }

  Future<TmdbMoviePageDto> _fetchPage(
    int page,
    List<int> genreIds,
    String query,
  ) async {
    final result = query.isNotEmpty
        ? await tmdbApi.searchMovies(page: page, query: query)
        : await tmdbApi.discoverMovies(
            page: page,
            withGenres: genreIds.isEmpty ? null : genreIds.join('|'),
          );
    if (result.page != page || result.totalPages < 0) {
      throw const FormatException('영화 페이지 정보가 올바르지 않습니다.');
    }
    return result;
  }

  List<TmdbMovieDto> _dedupe(
    List<TmdbMovieDto> incoming,
    List<TmdbMovieDto> existing,
  ) {
    final seen = existing.map((movie) => movie.id).toSet();
    return incoming.where((movie) => seen.add(movie.id)).toList();
  }

  void _advancePage(TmdbMoviePageDto page) {
    totalPages = page.totalPages.clamp(0, maxTmdbPage);
    nextPage = page.page + 1;
  }

  Future<void> refresh() async {
    if (isDisposed || isLoading || isLoadingMore) return;
    await loadInitial(keepMovies: true, query: _query.isEmpty ? null : _query);
  }

  Future<void> selectGenres(List<int> ids) async {
    if (isDisposed || listEquals(ids, selectedGenreIds)) return;
    await loadInitial(genreIds: ids);
  }

  void dismissError() {
    if (isDisposed || movies.isEmpty) return;
    errorMessage = null;
    phase = LoadPhase.ready;
    notifyIfAlive();
  }
}
