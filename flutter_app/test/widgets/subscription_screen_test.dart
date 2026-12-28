import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retro_cam/features/subscription/subscription_screen.dart';
import 'package:retro_cam/services/subscription_service.dart';

/// Mock SubscriptionService that returns a fixed isPro value without async init
class MockSubscriptionService extends SubscriptionService {
  MockSubscriptionService(bool isPro) : super.mock(isPro);
}

void main() {
  testWidgets('SubscriptionScreen shows pro status when user is pro',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subscriptionServiceProvider
              .overrideWith((ref) => MockSubscriptionService(true)),
        ],
        child: const MaterialApp(
          home: SubscriptionScreen(),
        ),
      ),
    );
    // Use pump instead of pumpAndSettle to avoid timeout from async operations
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('当前已开通 PRO 会员，全部相机与功能均可使用。'),
      findsOneWidget,
    );
    expect(find.text('恢复购买'), findsOneWidget);
  });

  testWidgets('SubscriptionScreen shows features when user is free',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subscriptionServiceProvider
              .overrideWith((ref) => MockSubscriptionService(false)),
        ],
        child: const MaterialApp(
          home: SubscriptionScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('UNLOCK ALL CAMERAS'), findsOneWidget);
    expect(find.textContaining('解锁全部复古相机'), findsOneWidget);
    expect(find.text('解锁全部胶片 / CCD / 拍立得虚拟相机'), findsOneWidget);
    expect(find.text('恢复购买'), findsOneWidget);
  });
}
