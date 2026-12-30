import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/common/progress_lock.dart';
import 'package:little_meme/features/common/widgets/progress_dialog_guard.dart';

void main() {
  group('ProgressLockController', () {
    test('acquire / release / isLocked 幂等且正确', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final lock = container.read(progressLockProvider.notifier);

      expect(lock.isLocked, isFalse);

      lock.acquire('import');
      expect(lock.isLocked, isTrue);

      // 重复加锁幂等。
      lock.acquire('import');
      expect(lock.isLocked, isTrue);

      lock.release('import');
      await Future<void>.delayed(Duration.zero); // release 经微任务延迟
      expect(lock.isLocked, isFalse);

      // 重复释放幂等。
      lock.release('import');
      await Future<void>.delayed(Duration.zero);
      expect(lock.isLocked, isFalse);
    });

    test('多键独立加锁互不影响', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final lock = container.read(progressLockProvider.notifier);

      lock.acquire('backup');
      lock.acquire('restore');
      expect(lock.isLocked, isTrue);

      lock.release('backup');
      await Future<void>.delayed(Duration.zero);
      expect(lock.isLocked, isTrue); // restore 仍锁定

      lock.release('restore');
      await Future<void>.delayed(Duration.zero);
      expect(lock.isLocked, isFalse);
    });
  });

  group('DialogCloseGuard 生命周期', () {
    testWidgets('锁定时加锁、解锁时释放', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: DialogCloseGuard(
              locked: true,
              lockKey: 'test',
              child: SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump(); // acquire 经 post-frame 延迟
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DialogCloseGuard)),
      );
      expect(container.read(progressLockProvider.notifier).isLocked, isTrue);

      // 解锁：重建为 locked=false。
      await tester.pumpWidget(
        const ProviderScope(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: DialogCloseGuard(
              locked: false,
              lockKey: 'test',
              child: SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(); // 释放经微任务 + post-frame
      expect(container.read(progressLockProvider.notifier).isLocked, isFalse);
    });

    testWidgets('锁定态 PopScope canPop=false，解锁态 canPop=true', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: DialogCloseGuard(
              locked: true,
              lockKey: 'test',
              child: SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<PopScope>(find.byType(PopScope)).canPop,
        isFalse,
      );

      await tester.pumpWidget(
        const ProviderScope(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: DialogCloseGuard(
              locked: false,
              lockKey: 'test',
              child: SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<PopScope>(find.byType(PopScope)).canPop,
        isTrue,
      );
    });
  });

  group('SafeEnabledButton', () {
    testWidgets('禁用时 IgnorePointer 生效且语义 disabled', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SafeEnabledButton(
            enabled: false,
            onPressed: () => tapped = true,
            label: '关闭',
          ),
        ),
      );
      await tester.pump();

      expect(
        tester.widget<IgnorePointer>(find.byType(IgnorePointer).first).ignoring,
        isTrue,
      );
      expect(
        tester.widget<Semantics>(find.byType(Semantics).first).properties.enabled,
        isFalse,
      );
      await tester.tap(find.text('关闭'));
      expect(tapped, isFalse);
    });

    testWidgets('启用时可点击', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SafeEnabledButton(
            enabled: true,
            onPressed: () => tapped = true,
            label: '关闭',
          ),
        ),
      );
      await tester.pump();

      expect(
        tester.widget<IgnorePointer>(find.byType(IgnorePointer).first).ignoring,
        isFalse,
      );
      await tester.tap(find.text('关闭'));
      expect(tapped, isTrue);
    });
  });
}
