import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/load_phase.dart';
import '../widgets/movie_card.dart';
import '../widgets/movielog_button.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.onOpenMovie});

  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  bool _openingMovie = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoritesViewModel>().refresh();
    });
  }

  Future<void> _openMovie(TmdbMovieDto movie) async {
    if (_openingMovie) return;
    _openingMovie = true;
    final vm = context.read<FavoritesViewModel>();
    try {
      await widget.onOpenMovie(movie);
      if (mounted && vm.isCurrent) await vm.refresh();
    } finally {
      _openingMovie = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FavoritesViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('내 즐겨찾기'), centerTitle: true),
      body: SafeArea(
        child: switch (vm.phase) {
          LoadPhase.idle ||
          LoadPhase.loading => const Center(child: CircularProgressIndicator()),
          LoadPhase.empty => const Center(child: Text('아직 즐겨찾기한 영화가 없습니다.')),
          LoadPhase.error => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    vm.errorMessage ?? '조회 오류입니다.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  MovieLogButton(label: '다시 시도', onPressed: vm.refresh),
                ],
              ),
            ),
          ),
          LoadPhase.ready => RefreshIndicator(
            onRefresh: vm.refresh,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              itemCount: vm.items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 24),
              itemBuilder: (context, index) {
                final item = vm.items[index];
                final movie = item.movie;
                if (movie == null) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(Icons.broken_image_outlined, size: 64),
                          const SizedBox(height: 12),
                          Text('영화 #${item.favorite.movieId}'),
                          Text(item.errorMessage ?? '영화 정보가 없습니다.'),
                          const SizedBox(height: 12),
                          MovieLogButton(
                            label: '정보 재조회',
                            onPressed: vm.refresh,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return MovieCard.tmdb(
                  movie: movie,
                  compact: true,
                  showRating: true,
                  onTap: () => _openMovie(movie),
                );
              },
            ),
          ),
        },
      ),
    );
  }
}
