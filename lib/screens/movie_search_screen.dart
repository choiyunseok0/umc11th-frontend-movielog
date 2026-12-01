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
      backgroundColor: const Color(0xFFFFFCFA),
      appBar: AppBar(
        title: Text(
          '영화 검색',
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFFFFFCFA),
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: TextField(
                key: const Key('movieSearchQuery'),
                controller: _text,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: '검색어를 입력해 주세요.',
                  errorText: _inputError,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFD8D0E3)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFD8D0E3)),
                  ),
                  suffixIcon: Tooltip(
                    message: '검색 실행',
                    child: TextButton(
                      onPressed: () => _submit(_text.text),
                      child: const Text('검색'),
                    ),
                  ),
                ),
                onSubmitted: _submit,
                onChanged: (_) {
                  if (_inputError != null) {
                    setState(() => _inputError = null);
                  }
                },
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
      LoadPhase.empty => Center(
        child: Text(
          '검색 결과가 없습니다.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      LoadPhase.error => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '검색 결과를 불러오지 못했습니다.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: 228,
                child: MovieLogButton(
                  label: '다시 시도',
                  onPressed: () => vm.loadInitial(query: _submittedQuery),
                ),
              ),
            ],
          ),
        ),
      ),
      LoadPhase.ready => Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: vm.movies.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final movie = vm.movies[index];
                return MovieCard.tmdb(
                  movie: movie,
                  horizontal: true,
                  caption: '영화 상세 보기',
                  onTap: () => widget.onOpenMovie(movie),
                );
              },
            ),
          ),
          MoviePageFooter(vm: vm, moreLabel: '검색 결과 더 보기'),
        ],
      ),
    };
  }
}
