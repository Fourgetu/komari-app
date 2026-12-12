import 'package:flutter_test/flutter_test.dart';
import 'package:komari_app/data/models/komari_models.dart';
import 'package:komari_app/shared/widgets/server_node_card.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('daily traffic covers the tab bar and scrolls on short screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 932);
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Scaffold(
          extendBody: true,
          bottomNavigationBar: const ColoredBox(
            color: Colors.white,
            child: SizedBox(height: 96),
          ),
          body: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showTodayTrafficModal(
                    context,
                    client: null,
                    bundle: const NodeBundle(
                      info: NodeInfo(uuid: 'node', name: 'Tokyo'),
                    ),
                    cachedDaily: NodeDailyTraffic(
                      upBytes: 1024,
                      downBytes: 2048,
                      peakUpSpeed: 512,
                      peakDownSpeed: 1024,
                      peakUpAt: DateTime(2026, 1, 1, 12, 30),
                      peakDownAt: DateTime(2026, 1, 1, 14, 15),
                    ),
                  ),
                  child: const Text('今日流量'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('今日流量'));
    await tester.pumpAndSettle();
    final total = find.textContaining('账期累计');
    for (final label in ['今日上行', '今日下行', '12:30', '14:15', '账期累计']) {
      expect(find.textContaining(label).hitTestable(), findsOneWidget);
    }
    expect(tester.getBottomLeft(total).dy, lessThanOrEqualTo(932 - 34));

    tester.view.physicalSize = const Size(568, 280);
    await tester.pumpAndSettle();
    await tester.ensureVisible(total);
    await tester.pumpAndSettle();
    expect(total.hitTestable(), findsOneWidget);
  });
}
