import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../view_models/favorite_detail_view_model.dart';

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key});

  Future<void> _toggle(BuildContext context, FavoriteDetailViewModel vm) async {
    await vm.toggle();
    if (!context.mounted || !vm.isCurrent) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          vm.errorMessage ??
              (vm.isFavorite ? '즐겨찾기에 추가했습니다.' : '즐겨찾기에서 삭제했습니다.'),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FavoriteDetailViewModel>();
    final busy = vm.isLoading || vm.isSaving;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 62,
          height: 56,
          child: busy
              ? const Center(
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  tooltip: vm.isFavorite ? '즐겨찾기 해제' : '즐겨찾기 등록',
                  color: Theme.of(context).colorScheme.primary,
                  onPressed: vm.hasLoadedStatus && vm.isCurrent
                      ? () => _toggle(context, vm)
                      : null,
                  icon: Icon(
                    vm.isFavorite ? Icons.bookmark : Icons.bookmark_border,
                  ),
                ),
        ),
        const Text('즐겨찾기'),
        if (vm.errorMessage != null && !vm.hasLoadedStatus) ...[
          const SizedBox(height: 4),
          const Text('확인 실패', style: TextStyle(fontSize: 12)),
          IconButton(
            tooltip: '즐겨찾기 여부 다시 확인',
            onPressed: busy || !vm.isCurrent ? null : vm.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ],
    );
  }
}
