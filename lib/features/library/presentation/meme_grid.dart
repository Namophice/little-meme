import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../core/db/app_database.dart' show Meme;
import '../../../core/storage/storage_providers.dart';

/// 只读表情网格（D-P07）：缩略图优先，缺失回退原图，再失败显示占位。
class MemeGrid extends StatelessWidget {
  const MemeGrid({super.key, required this.memes});

  final List<Meme> memes;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      itemCount: memes.length,
      itemBuilder: (context, index) => _MemeTile(meme: memes[index]),
    );
  }
}

class _MemeTile extends ConsumerWidget {
  const _MemeTile({required this.meme});

  final Meme meme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paths = ref.watch(appPathsProvider);
    final thumbName = meme.thumbName;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Semantics(
        image: true,
        label: meme.fileName,
        child: Image.file(
          thumbName != null
              ? paths.thumbFile(thumbName)
              : paths.memeFile(meme.fileName),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            if (thumbName == null) {
              return const _MemePlaceholder();
            }
            // 缩略图缺失 / 损坏：回退原图，再失败显示占位。
            return Image.file(
              paths.memeFile(meme.fileName),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  const _MemePlaceholder(),
            );
          },
        ),
      ),
    );
  }
}

class _MemePlaceholder extends StatelessWidget {
  const _MemePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    );
  }
}
