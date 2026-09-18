import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/widgets/ios_tab_bar.dart';

void main() {
  testWidgets('bottom tabs leave the scaffold body visible and tappable',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var bodyTaps = 0;
    var selected = 0;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(splashFactory: NoSplash.splashFactory),
      home: Scaffold(
        body: SizedBox.expand(
          key: const Key('body'),
          child: Center(
            child: ElevatedButton(
              onPressed: () => bodyTaps++,
              child: const Text('Start study'),
            ),
          ),
        ),
        bottomNavigationBar: IOSTabBar(
          currentIndex: 0,
          onTap: (index) => selected = index,
          items: const [
            IOSTabItem(icon: Icons.home, label: 'Home', color: Colors.blue),
            IOSTabItem(
                icon: Icons.grid_view, label: 'More', color: Colors.green),
            IOSTabItem(icon: Icons.person, label: 'Profile', color: Colors.red),
          ],
        ),
      ),
    ));
    expect(
        tester.getSize(find.byKey(const Key('body'))).height, greaterThan(700));
    expect(tester.getSize(find.byType(IOSTabBar)).height, lessThan(100));
    await tester.tap(find.text('Start study'));
    expect(bodyTaps, 1);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(tester.takeException(), isNull);
  });
}
