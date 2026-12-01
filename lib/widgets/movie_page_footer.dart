import 'package:flutter/material.dart';

import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import 'movielog_button.dart';

class MoviePageFooter extends StatelessWidget {
  const MoviePageFooter({super.key, required this.vm, this.moreLabel = '더 보기'});

  final PagedMoviesViewModel vm;
  final String moreLabel;

  @override
  Widget build(BuildContext context) {
    if (!vm.hasMore && !vm.isLoadingMore && vm.loadMoreError == null) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Text('더 이상 조회할 페이지가 없습니다.', textAlign: TextAlign.center),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      child: Column(
        children: [
          if (vm.loadMoreError case final message?) ...[
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
          ],
          MovieLogButton(
            width: double.infinity,
            label: vm.loadMoreError == null ? moreLabel : '다음 페이지 다시 시도',
            isLoading: vm.isLoadingMore,
            onPressed: vm.phase == LoadPhase.ready && !vm.isLoadingMore
                ? vm.loadNextPage
                : null,
          ),
        ],
      ),
    );
  }
}
