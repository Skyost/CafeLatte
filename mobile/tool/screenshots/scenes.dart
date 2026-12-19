import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'demo_notebook.dart';

/// A device on which the application is rendered before being placed in a store artwork.
enum CaptureDevice {
  /// Recent Android phone.
  phone(size: Size(390, 844), pixelRatio: 3, padding: EdgeInsets.only(top: 28, bottom: 18)),

  /// Android tablet held in landscape, small enough for the text to stay legible once scaled down in the artwork.
  tablet(size: Size(1024, 640), pixelRatio: 2.5, padding: EdgeInsets.only(top: 28, bottom: 18)),

  /// iPhone with a 6.9-inch display, the size App Store Connect asks for.
  iphone(size: Size(430, 932), pixelRatio: 3, padding: EdgeInsets.only(top: 54, bottom: 34), platform: TargetPlatform.iOS),

  /// iPad held in landscape, in the 4:3 proportions of the 13-inch screenshots of App Store Connect.
  ipad(size: Size(1024, 768), pixelRatio: 2.5, padding: EdgeInsets.only(top: 24, bottom: 20), platform: TargetPlatform.iOS),

  /// Projector or interactive whiteboard showing a class screen, in Full HD.
  screen(size: Size(1024, 576), pixelRatio: 1.875, padding: EdgeInsets.zero);

  const CaptureDevice({required this.size, required this.pixelRatio, required this.padding, this.platform = TargetPlatform.android});

  /// Logical size of the application window.
  final Size size;

  /// Physical pixels per logical pixel of the raw capture.
  final double pixelRatio;

  /// System bars drawn over the application by the device frame.
  final EdgeInsets padding;

  /// Platform the application adapts its widgets to.
  final TargetPlatform platform;
}

/// What the application shows in one capture.
final class AppView {
  /// Creates a view of [device] reached by [open].
  const AppView({required this.device, required this.open, this.dark = false});

  /// Device the view is rendered on.
  final CaptureDevice device;

  /// Navigates from the agenda to the view.
  final Future<void> Function(WidgetTester tester) open;

  /// Whether the evening theme is used.
  final bool dark;

  /// The same view, held on [handheld] instead of a phone or a tablet; a projected screen stays as it is.
  AppView on(CaptureDevice handheld) => device == CaptureDevice.screen ? this : AppView(device: handheld, open: open, dark: dark);
}

/// Background and text colors of an artwork.
enum ArtworkTone {
  /// Paper background with espresso lettering.
  paper,

  /// Roasted background with milky lettering.
  roast,
}

/// A caption whose [highlight] words are drawn in the accent color.
final class Caption {
  /// Creates a caption.
  const Caption({required this.title, required this.highlight, required this.subtitle});

  /// Main sentence, in the serif face.
  final String title;

  /// Part of [title] drawn in the accent color.
  final String highlight;

  /// Supporting sentence.
  final String subtitle;
}

/// One store screenshot: a caption and the application views placed in it.
final class StoreScene {
  /// Creates a scene.
  const StoreScene({required this.id, required this.caption, required this.views, this.tone = ArtworkTone.paper});

  /// Stable file name, which also sets the order of the screenshots in the store.
  final String id;

  /// Text written above or below the devices.
  final Caption caption;

  /// The main view, then an optional secondary one drawn in front of it.
  final List<AppView> views;

  /// Background of the artwork.
  final ArtworkTone tone;

  /// The same scene, held on [handheld] instead of a phone or a tablet.
  StoreScene on(CaptureDevice handheld) => StoreScene(
    id: id,
    caption: caption,
    views: [for (final AppView view in views) view.on(handheld)],
    tone: tone,
  );
}

/// Settles animations without waiting for periodic timers, such as the projected clock, to stop.
Future<void> settle(WidgetTester tester, {int frames = 12}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Scrolls the first widget found by [finder] into view and taps it, then lets the screen settle.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await settle(tester, frames: 4);
  await tester.tap(finder.first);
  await settle(tester);
}

/// Shows the agenda of the displayed day, which the application opens on.
Future<void> openDay(WidgetTester tester) async {}

/// Switches the agenda to the week.
Future<void> _week(WidgetTester tester) => _tap(tester, find.text('Semaine'));

/// Opens the featured lesson and scrolls to its content.
Future<void> _lesson(WidgetTester tester) async {
  await _tap(tester, find.textContaining(DemoNotebook.featuredLessonTitle, findRichText: true));
  if (find.text('Modifier la fiche').evaluate().isNotEmpty) {
    await _tap(tester, find.text('Modifier la fiche'));
  }
  // The form is built lazily: scroll down until the journal heading exists, then bring it to the top.
  final Finder heading = find.text('Cahier de textes');
  for (int attempt = 0; heading.evaluate().isEmpty && attempt < 10; attempt++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await settle(tester, frames: 4);
  }
  await Scrollable.ensureVisible(tester.element(heading.first), alignment: 0.02);
  await settle(tester);
}

/// Opens the memo tab.
Future<void> _memo(WidgetTester tester) => _tap(tester, find.text('Pense-bête'));

/// Opens the editor of the featured class screen.
Future<void> _board(WidgetTester tester) async {
  await _tap(tester, find.text('Écran'));
  await _tap(tester, find.text(DemoNotebook.boardTitle, findRichText: true));
}

/// Projects the featured class screen.
Future<void> _projection(WidgetTester tester) async {
  await _board(tester);
  await _tap(tester, find.text('Projeter'));
}

/// Opens the device and notebook preferences directly from the agenda.
Future<void> _settings(WidgetTester tester) => _tap(tester, find.bySemanticsLabel('Paramètres'));

/// Caption shared by the device settings screenshots.
const Caption _settingsCaption = Caption(
  title: 'Votre carnet à votre façon',
  highlight: 'à votre façon',
  subtitle: 'Choisissez l’apparence, les calendriers et les rappels sur votre appareil.',
);

/// Phone screenshots, in store order.
const List<StoreScene> phoneScenes = [
  StoreScene(
    id: '1_day',
    caption: Caption(
      title: 'Toute votre journée de cours en un coup d’œil',
      highlight: 'en un coup d’œil',
      subtitle: 'Retrouvez vos cours et réunions, puis touchez une séance pour consulter sa fiche.',
    ),
    views: [AppView(device: CaptureDevice.phone, open: openDay)],
  ),
  StoreScene(
    id: '2_lesson',
    tone: ArtworkTone.roast,
    caption: Caption(
      title: 'Chaque séance prête avant la sonnerie',
      highlight: 'prête',
      subtitle: 'Contenu, documents, devoirs et choses à prévoir sur une seule fiche.',
    ),
    views: [AppView(device: CaptureDevice.phone, open: _lesson)],
  ),
  StoreScene(
    id: '3_board',
    caption: Caption(
      title: 'Un écran de classe à projeter',
      highlight: 'à projeter',
      subtitle: 'Consigne, minuteur, étapes, groupes ou tirage au sort pour rythmer la séance.',
    ),
    views: [
      AppView(device: CaptureDevice.screen, open: _projection),
      AppView(device: CaptureDevice.phone, open: _board),
    ],
  ),
  StoreScene(
    id: '4_week',
    tone: ArtworkTone.roast,
    caption: Caption(
      title: 'Votre semaine, heure par heure',
      highlight: 'heure par heure',
      subtitle: 'Cours, conseils de classe et rendez-vous, classe par classe.',
    ),
    views: [AppView(device: CaptureDevice.phone, open: _week)],
  ),
  StoreScene(
    id: '5_memo',
    caption: Caption(
      title: 'Un pense-bête qui n’oublie rien',
      highlight: 'n’oublie rien',
      subtitle: 'Tâches, notes et rappels toujours à portée de main.',
    ),
    views: [AppView(device: CaptureDevice.phone, open: _memo)],
  ),
  StoreScene(
    id: '6_evening',
    tone: ArtworkTone.roast,
    caption: Caption(
      title: 'Votre carnet, même hors ligne',
      highlight: 'hors ligne',
      subtitle: 'Tout fonctionne sans réseau, et se synchronise avec le web si vous avez un compte.',
    ),
    views: [AppView(device: CaptureDevice.phone, open: openDay, dark: true)],
  ),
  StoreScene(
    id: '7_settings',
    caption: _settingsCaption,
    views: [AppView(device: CaptureDevice.phone, open: _settings)],
  ),
];

/// Tablet screenshots, in store order.
const List<StoreScene> tabletScenes = [
  StoreScene(
    id: '1_week',
    caption: Caption(
      title: 'Votre semaine, heure par heure',
      highlight: 'heure par heure',
      subtitle: 'Cours, conseils de classe et rendez-vous dans un agenda pensé pour les profs.',
    ),
    views: [AppView(device: CaptureDevice.tablet, open: _week)],
  ),
  StoreScene(
    id: '2_board',
    tone: ArtworkTone.roast,
    caption: Caption(
      title: 'Un écran de classe à projeter',
      highlight: 'à projeter',
      subtitle: 'Consigne, minuteur, étapes, groupes ou tirage au sort pour rythmer la séance.',
    ),
    views: [AppView(device: CaptureDevice.screen, open: _projection)],
  ),
  StoreScene(
    id: '3_lesson',
    caption: Caption(
      title: 'Chaque séance prête avant la sonnerie',
      highlight: 'prête',
      subtitle: 'Contenu, documents, devoirs et choses à prévoir sur une seule fiche.',
    ),
    views: [AppView(device: CaptureDevice.tablet, open: _lesson)],
  ),
  StoreScene(
    id: '4_memo',
    tone: ArtworkTone.roast,
    caption: Caption(
      title: 'Un pense-bête qui n’oublie rien',
      highlight: 'n’oublie rien',
      subtitle: 'Tâches, notes et rappels toujours à portée de main.',
    ),
    views: [AppView(device: CaptureDevice.tablet, open: _memo)],
  ),
  StoreScene(
    id: '5_settings',
    caption: _settingsCaption,
    views: [AppView(device: CaptureDevice.tablet, open: _settings)],
  ),
];

/// iPhone screenshots of the App Store, the same as the phone ones.
final List<StoreScene> iphoneScenes = [for (final StoreScene scene in phoneScenes) scene.on(CaptureDevice.iphone)];

/// iPad screenshots of the App Store, the same as the tablet ones.
final List<StoreScene> ipadScenes = [for (final StoreScene scene in tabletScenes) scene.on(CaptureDevice.ipad)];
