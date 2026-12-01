import '../view_models/favorite_detail_view_model.dart';
import '../widgets/favorite_button.dart';
// 평점 팝업을 열고, 저장에 성공하면 영화 상세화면에 결과를 보여주는 파일

import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:provider/provider.dart';

import '../view_models/movie_detail_view_model.dart';

import '../data/mock_movies.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../widgets/movie_poster.dart';
import '../widgets/rating_dialog.dart';

class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({super.key, required this.movieId, this.tmdbMovie});

  final int movieId;
  final TmdbMovieDto? tmdbMovie;

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoriteDetailViewModel?>()?.load();
    });
  }

  Future<void> _openRatingDialog() async {
    final vm = context.read<MovieDetailViewModel?>();
    if (vm == null) {
      final message = widget.tmdbMovie == null
          ? 'TMDB 영화에서 평점을 남길 수 있어요.'
          : '먼저 로그인해 주세요.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    // 2. 입력창을 열면서 저장 함수를 넘겨줌
    final rating = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (context) => RatingDialog(
        movieId: widget.movieId,
        initialRating: vm.rating?.score.toDouble() ?? 0,
        initialComment: vm.rating?.comment,
        onSubmit: vm.saveRating,
        showErrorSnackBar: true,
      ),
    );
    if (!mounted || rating == null) return;
    // 3. 저장에 성공하면 setState()로 내 평점을 갱신하고 아래에 '평점을 저장했다'는 알림을 띄움
    if (!vm.isCurrentSession) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('평점을 저장했습니다.')));
  }

  @override
  Widget build(BuildContext context) {
    final favorite = context.watch<FavoriteDetailViewModel?>();
    final savedRating = context.watch<MovieDetailViewModel?>()?.rating;
    final tmdbMovie = widget.tmdbMovie;
    final movie = tmdbMovie == null ? findMovieById(widget.movieId) : null;

    if ((movie == null && tmdbMovie == null) ||
        (tmdbMovie != null && tmdbMovie.id != widget.movieId)) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('영화 정보를 찾을 수 없습니다.')),
      );
    }

    final title = tmdbMovie?.title ?? movie!.title;
    final overview = tmdbMovie?.overview ?? movie!.synopsis;
    final averageRating = tmdbMovie?.ratingOutOfFive ?? movie!.averageRating;
    final metadata = tmdbMovie != null
        ? (tmdbMovie.releaseDate.isEmpty ? '개봉일 정보 없음' : tmdbMovie.releaseDate)
        : '${movie!.year} · ${movie.genre} · ${movie.durationMinutes}분';

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          '영화 상세',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: const Color(0xFFFFFCFA),
        surfaceTintColor: Colors.transparent,
      ),
      backgroundColor: const Color(0xFFFFFCFA),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AspectRatio(
              aspectRatio: 1.56,
              child: tmdbMovie != null
                  ? MoviePoster(url: tmdbMovie.posterUrl, title: title)
                  : Image.asset(
                      movie!.posterAsset,
                      fit: BoxFit.cover,
                      semanticLabel: '$title 포스터',
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            metadata,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    if (context.read<FavoriteDetailViewModel?>() != null)
                      const FavoriteButton(),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    RatingBarIndicator(
                      rating: averageRating,
                      itemCount: 5,
                      itemSize: 22,
                      unratedColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      itemBuilder: (context, index) => Icon(
                        Icons.star_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      // DTO에서 TMDB평균을 2로 나눠서 계산함
                      '${averageRating.toStringAsFixed(1)} / 5',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (movie != null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: movie.tags
                        .map(
                          (tag) => Chip(
                            label: Text(tag),
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                            side: BorderSide.none,
                          ),
                        )
                        .toList(),
                  ),
                const SizedBox(height: 28),
                Text(
                  overview.isEmpty ? '줄거리 정보가 없습니다.' : overview,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.8,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _openRatingDialog,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(savedRating == null ? '평점 남기기' : '다시 선택하기'),
                  ),
                ),
                if (favorite?.errorMessage case final message?) ...[
                  const SizedBox(height: 28),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1ED),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      message,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
                if (savedRating != null) ...[
                  const SizedBox(height: 24),
                  Text(
                    // 내가 입력한 평점은 1~5까지의 정수값만 입력가능하게 해둠
                    '내 평점 ${savedRating.score} / 5',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
