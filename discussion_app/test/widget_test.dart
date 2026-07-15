import 'package:flutter_test/flutter_test.dart';
import 'package:discussion_app/main.dart';

void main() {
  testWidgets('App should launch successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const DiscussionApp());

    // Verify the app renders the bottom navigation
    expect(find.text('对话'), findsWidgets);
    expect(find.text('历史'), findsWidgets);
    expect(find.text('设置'), findsWidgets);
  });
}
