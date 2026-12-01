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
        Container(
          width: 64,
          height: 72,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFD8D0E3)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: busy
              ? Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                )
              : IconButton(
                  tooltip: vm.isFavorite ? '즐겨찾기 해제' : '즐겨찾기 등록',
                  color: Theme.of(context).colorScheme.primary,
                  iconSize: 30,
                  onPressed: vm.hasLoadedStatus && vm.isCurrent
                      ? () => _toggle(context, vm)
                      : null,
                  icon: Icon(
                    vm.isFavorite ? Icons.bookmark : Icons.bookmark_border,
                  ),
                ),
        ),
        const SizedBox(height: 8),
        Text(
          '즐겨찾기',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),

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
