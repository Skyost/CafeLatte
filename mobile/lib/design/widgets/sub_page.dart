import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// The sub-page frame: a nested header with a back arrow, and a scrolling body.
class SubPage extends StatelessWidget {
  /// Creates a sub-page.
  const SubPage({
    super.key,
    required this.title,
    required this.children,
    this.scrollController,
    this.actions = const [],
    this.footer,
    this.formKey,
    this.formFields = const [],
  });

  /// Title shown in the header.
  final String title;

  /// Content of the scrolling body.
  final List<Widget> children;

  /// Optional controller for pages that retain their reading position across a refresh.
  final ScrollController? scrollController;

  /// Validates the fields at the start of an editor.
  final GlobalKey<FormState>? formKey;

  /// The form stays mounted during scrolling so an invalid field can be revealed.
  final List<Widget> formFields;

  /// Persistent action below the scrolling body, when needed.
  final Widget? footer;

  /// Header actions shown after the title.
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => FScaffold(
    header: FHeader.nested(
      style: headerStyle,
      title: Text(title),
      prefixes: [
        FHeaderAction.back(
          semanticsLabel: translations.common.back,
          onPress: () => Navigator.maybePop(context),
        ),
      ],
      suffixes: actions,
    ),
    footer: footer,
    child: formKey == null
        ? ListView(controller: scrollController, padding: const EdgeInsets.fromLTRB(LatteSpace.xs, LatteSpace.sm, LatteSpace.xs, LatteSpace.xxxl), children: children)
        : CustomScrollView(
            controller: scrollController,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(LatteSpace.xs, LatteSpace.sm, LatteSpace.xs, 0),
                sliver: SliverToBoxAdapter(
                  child: Form(
                    key: formKey,
                    child: Column(crossAxisAlignment: .stretch, children: formFields),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(LatteSpace.xs, 0, LatteSpace.xs, LatteSpace.xxxl),
                sliver: SliverList.list(children: children),
              ),
            ],
          ),
  );
}
