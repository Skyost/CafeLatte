import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:webview_flutter/webview_flutter.dart';

/// Presents the instance's verification page without exposing the email or the session to JavaScript.
Future<String?> showLoginChallenge(BuildContext context, String origin) => Navigator.push<String>(
  context,
  MaterialPageRoute(builder: (_) => _LoginChallenge(uri: Uri.parse('$origin/verification-mobile'))),
);

class _LoginChallenge extends StatefulWidget {
  const _LoginChallenge({required this.uri});
  final Uri uri;

  @override
  State<_LoginChallenge> createState() => _LoginChallengeState();
}

class _LoginChallengeState extends State<_LoginChallenge> {
  late final Future<WebViewController> controller = openPage();
  bool failed = false;
  bool completed = false;

  /// Allow the embedded challenge frames while keeping the main page on the selected instance.
  Future<WebViewController> openPage() async {
    final WebViewController view = WebViewController();
    await view.setJavaScriptMode(JavaScriptMode.unrestricted);
    await view.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) => !request.isMainFrame || Uri.tryParse(request.url) == widget.uri ? NavigationDecision.navigate : NavigationDecision.prevent,
        onWebResourceError: (error) {
          if (mounted && error.isForMainFrame == true) {
            setState(() => failed = true);
          }
        },
      ),
    );
    await view.addJavaScriptChannel(
      'CafeLatteChallenge',
      onMessageReceived: (message) {
        final String token = message.message;
        if (mounted && !completed && ModalRoute.of(context)?.isCurrent == true && token.isNotEmpty && token.length <= 2048) {
          completed = true;
          Navigator.pop(context, token);
        }
      },
    );
    await view.loadRequest(widget.uri);
    return view;
  }

  @override
  Widget build(BuildContext context) => FScaffold(
    header: FHeader.nested(
      style: headerStyle,
      title: Text(translations.signIn.challenge),
      prefixes: [FHeaderAction.back(semanticsLabel: translations.common.back, onPress: () => Navigator.pop(context))],
    ),
    child: FutureBuilder<WebViewController>(
      future: controller,
      builder: (context, result) {
        if (failed || result.hasError) {
          return Center(child: Text(translations.signIn.challengeUnavailable));
        }
        if (!result.hasData) {
          return const Center(child: FCircularProgress());
        }
        return WebViewWidget(controller: result.requireData);
      },
    ),
  );
}
