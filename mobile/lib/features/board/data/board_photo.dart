import 'dart:convert';

import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

/// Backgrounds of the class screen, by identifier.
final Map<String, String> boardBackgrounds = {
  'chalk': translations.board.chalk,
  'slate': translations.board.slate,
  'bing': translations.board.bing,
  'nasa': translations.board.nasa,
  'met': translations.board.met,
  'cleveland': translations.board.cleveland,
};

/// A background photo and the credit shown with it.
typedef BoardPhoto = ({String url, String credit});

/// Fetches the photo of the day for [source], through the server unless the notebook is local.
Future<BoardPhoto> fetchBoardPhoto(String source, String origin) async {
  final bool local = origin.isEmpty;
  if (local && (source == 'met' || source == 'cleveland')) {
    final String asset = source == 'met' ? 'artworks' : 'cleveland';
    final List<dynamic> catalogue = jsonDecode(await rootBundle.loadString('packages/cafe_latte_shared/assets/$asset.json')) as List<dynamic>;
    // The artwork changes at local midnight, like the server's at midnight in France.
    final DateTime now = clock.now();
    final int day = DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    final Map<dynamic, dynamic> work = catalogue[day % catalogue.length] as Map;
    return (
      url: work['image'] as String,
      credit: translations.board.artCredit(museum: source == 'met' ? 'The Met' : 'Cleveland Museum of Art', title: work['title'] as String, artist: work['artist'] as String),
    );
  }
  final Uri uri = Uri.parse(
    !local
        ? '$origin/api/backgrounds/$source'
        : source == 'bing'
        ? 'https://www.bing.com/HPImageArchive.aspx?format=js&idx=0&n=1&mkt=fr-FR'
        : 'https://www.nasa.gov/feeds/iotd-feed/',
  );
  final http.Response response = await http.get(uri).timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) {
    throw FormatException(translations.board.photoUnavailable);
  }
  final String body = utf8.decode(response.bodyBytes);
  if (!local) {
    final Map<dynamic, dynamic> photo = jsonDecode(body) as Map;
    return (url: photo['url'] as String, credit: photo['credit'] as String);
  }
  if (source == 'bing') {
    final dynamic photo = jsonDecode(body)['images'][0];
    return (
      url: uri.resolve(photo['url'] as String).toString(),
      credit: photo['copyright'] as String,
    );
  }
  final XmlElement item = XmlDocument.parse(body)
      .findAllElements('item')
      .firstWhere(
        (item) => item.getElement('enclosure')?.getAttribute('url')?.startsWith('https://www.nasa.gov/') == true,
      );
  return (
    url: item.getElement('enclosure')!.getAttribute('url')!,
    credit: translations.board.nasaCredit(innerText: item.getElement('title')?.innerText ?? ''),
  );
}
