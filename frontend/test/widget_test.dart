import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/main.dart';

void main() {
  testWidgets('renders chatbot demo screen', (WidgetTester tester) async {
    await tester.pumpWidget(const WhatsAppPocApp());

    expect(find.text('Chatbot PoC'), findsOneWidget);
    expect(find.text('Message'), findsOneWidget);
    expect(
      find.text('Hi, I am your WhatsApp chatbot demo. Send me a message.'),
      findsOneWidget,
    );
  });
}
