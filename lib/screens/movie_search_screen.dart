import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/movie_card.dart';
import '../widgets/movie_page_footer.dart';
import '../widgets/movielog_button.dart';

class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({super.key, required this.onOpenMovie});

  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  final _text = TextEditingController();
  String _submittedQuery = '';
  String? _inputError;

  void _submit(String value) {
    final query = value.trim();
    if (query.isEmpty) {
      setState(() => _inputError = '검색어를 입력해 주세요.');
      return;
    }
    final vm = context.read<PagedMoviesViewModel>();
    if (vm.isLoading && query == _submittedQuery) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _inputError = null;
      _submittedQuery = query;
    });
    vm.loadInitial(query: query);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PagedMoviesViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('영화 검색'), centerTitle: true),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('movieSearchQuery'),
                      controller: _text,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        labelText: '검색어',
                        errorText: _inputError,
                      ),
                      onSubmitted: _submit,
                      onChanged: (_) {
                        if (_inputError != null) {
                          setState(() => _inputError = null);
                        }
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: '검색 실행',
                    onPressed: () => _submit(_text.text),
                    icon: const Icon(Icons.search),
                  ),
                ],
              ),
            ),
            Expanded(child: _results(vm)),
          ],
        ),
      ),
    );
  }

  Widget _results(PagedMoviesViewModel vm) {
    return switch (vm.phase) {
      LoadPhase.idle => const Center(child: Text('검색어를 입력해 주세요.')),
      LoadPhase.loading => const Center(child: CircularProgressIndicator()),
      LoadPhase.empty => const Center(child: Text('검색 결과가 없습니다.')),
      LoadPhase.error => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                vm.errorMessage ?? '검색 결과를 불러오지 못했습니다.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              MovieLogButton(
                label: '다시 시도',
                onPressed: () => vm.loadInitial(query: _submittedQuery),
              ),
            ],
          ),
        ),
      ),
      LoadPhase.ready => ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: vm.movies.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 24),
        itemBuilder: (context, index) {
          if (index == vm.movies.length) return MoviePageFooter(vm: vm);
          final movie = vm.movies[index];
          return MovieCard.tmdb(
            movie: movie,
            compact: true,
            showRating: true,
            onTap: () => widget.onOpenMovie(movie),
          );
        },
      ),
    };
  }
}
