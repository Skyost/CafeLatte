import 'dart:math' as math;
import 'dart:ui';

import 'package:cafe_latte/core/utils/json.dart';
import 'package:cafe_latte/features/board/domain/board_modules.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart' show BoxFit;

/// Appearance and arrangement of a class screen, stored in the `layout` field of its entry.
///
/// The modules stay in their stored form, because the editor changes them in place.
@immutable
class BoardLayout {
  /// Creates a layout, with the defaults of a new screen.
  const BoardLayout({
    this.background = 'chalk',
    this.backgroundFit = BoxFit.cover,
    this.cardOpacity = 100,
    this.showModuleTitles = true,
    this.snap = true,
    this.columns = 2,
    this.free = false,
  });

  /// Reads a stored layout, keeping the default of each missing or invalid setting.
  factory BoardLayout.fromJson(Json? json) => BoardLayout(
    background: json?['background'] as String? ?? 'chalk',
    backgroundFit: json?['backgroundFit'] == 'contain' ? BoxFit.contain : BoxFit.cover,
    cardOpacity: json?['cardOpacity'] as int? ?? 100,
    showModuleTitles: json?['showModuleTitles'] as bool? ?? true,
    snap: json?['snap'] as bool? ?? true,
    columns: json?['columns'] as int? ?? 2,
    free: json?['mode'] == 'free',
  );

  /// Plain board color or source of a daily image.
  final String background;

  /// Fit of daily images, stored independently of the placement of modules.
  final BoxFit backgroundFit;

  /// Common opacity of all module surfaces, in percent.
  final int cardOpacity;

  /// Shows the type and icon above each module in the preview and projection.
  final bool showModuleTitles;

  /// Enables snap guides during touch placement.
  final bool snap;

  /// Number of columns of the grid.
  final int columns;

  /// Whether modules use their saved rectangles rather than the grid.
  final bool free;

  /// Returns a copy with the given settings changed.
  BoardLayout copyWith({String? background, BoxFit? backgroundFit, int? cardOpacity, bool? showModuleTitles, bool? snap, int? columns, bool? free}) => BoardLayout(
    background: background ?? this.background,
    backgroundFit: backgroundFit ?? this.backgroundFit,
    cardOpacity: cardOpacity ?? this.cardOpacity,
    showModuleTitles: showModuleTitles ?? this.showModuleTitles,
    snap: snap ?? this.snap,
    columns: columns ?? this.columns,
    free: free ?? this.free,
  );

  /// Stores this layout with its [modules], over the fields of a previous [stored] layout.
  Json toJson(List<BoardModule> modules, [Json? stored]) => {
    ...?stored,
    'columns': columns,
    'mode': free ? 'free' : 'grid',
    'background': background,
    'backgroundFit': backgroundFit.name,
    'cardOpacity': cardOpacity,
    'showModuleTitles': showModuleTitles,
    'snap': snap,
    'widgets': modules,
  };
}

/// A module's zero-based grid cell and number of occupied columns.
typedef BoardCell = ({int row, int column, int span});

/// Places modules in reading order, honoring explicit breaks and available space.
List<BoardCell> gridCells(List<BoardModule> modules, int columns) {
  int row = 0;
  int column = 0;
  final List<BoardCell> cells = [];
  for (final BoardModule module in modules) {
    final int span = module.span.clamp(1, columns);
    if (column > 0 && (module.newRow || column + span > columns)) {
      row++;
      column = 0;
    }
    cells.add((row: row, column: column, span: span));
    column += span;
  }
  return cells;
}

/// Seeds missing positions in thousandths of the board, following the web grid.
void placeModules(List<BoardModule> modules, int columns) {
  final List<BoardCell> cells = gridCells(modules, columns);
  final int rows = math.max(2, (cells.lastOrNull?.row ?? 0) + 1);
  for (final (int index, BoardModule module) in modules.indexed) {
    final BoardCell cell = cells[index];
    module['frame'] ??= <String, dynamic>{
      'x': cell.column * 1000 ~/ columns + 6,
      'y': cell.row * 1000 ~/ rows + 3,
      'width': cell.span * 1000 ~/ columns - 12,
      'height': 1000 ~/ rows - 6,
    };
  }
}

/// Checks persisted geometry before restoring a board from a backup.
bool validBoardFrame(Object? frame) => switch (frame) {
  {'x': int x, 'y': int y, 'width': int w, 'height': int h} => x >= 0 && y >= 0 && w > 0 && h > 0 && x + w <= 1000 && y + h <= 1000,
  _ => false,
};

/// Reads the normalized rectangle of a placed module.
Rect boardFrame(BoardModule module) {
  final Json frame = module['frame'] as Json;
  return Rect.fromLTWH(
    (frame['x'] as num).toDouble(),
    (frame['y'] as num).toDouble(),
    (frame['width'] as num).toDouble(),
    (frame['height'] as num).toDouble(),
  );
}

/// Returns a moved or resized frame with all four edges inside the canvas.
Json adjustFrame(Rect start, Offset delta, {required bool resize}) {
  final double width = resize ? (start.width + delta.dx).clamp(math.min(start.width, 160), 1000 - start.left) : start.width;
  final double height = resize ? (start.height + delta.dy).clamp(math.min(start.height, 120), 1000 - start.top) : start.height;
  return {
    'x': (resize ? start.left : (start.left + delta.dx).clamp(0, 1000 - width)).round(),
    'y': (resize ? start.top : (start.top + delta.dy).clamp(0, 1000 - height)).round(),
    'width': width.round(),
    'height': height.round(),
  };
}

/// Magnetic destinations, in normalized board coordinates.
typedef BoardTargets = ({List<double> x, List<double> y});

/// Coordinates of the guides visible during a drag.
typedef BoardGuides = ({double? x, double? y});

/// Adjusted bounds and matching guides for one pointer update.
typedef BoardPlacement = ({Json frame, BoardGuides guides});

/// Freezes canvas and neighbor edges and centers at the start of a gesture.
BoardTargets alignmentTargets(Iterable<Rect> neighbors) {
  final List<double> x = [500, 0, 1000];
  final List<double> y = [500, 0, 1000];
  for (final Rect frame in neighbors) {
    x.addAll([frame.left, frame.center.dx, frame.right]);
    y.addAll([frame.top, frame.center.dy, frame.bottom]);
  }
  return (x: x, y: y);
}

/// Snaps to the nearest reachable alignment within six logical pixels on each axis.
BoardPlacement snapFrame(Rect start, Offset delta, Size canvas, BoardTargets targets, {required bool resize}) {
  final Json frame = adjustFrame(start, delta, resize: resize);
  double? align(String axis, String size, double movement, double pixels, List<double> targets, double minimum) {
    final String field = resize ? size : axis;
    final int leading = frame[axis] as int;
    final int length = frame[size] as int;
    final int origin = frame[field] as int;
    final List<double> anchors = resize ? [(leading + length).toDouble()] : [leading + length / 2, leading.toDouble(), (leading + length).toDouble()];
    final double tolerance = movement == 0 ? 0 : 6000 / pixels;
    double nearest = double.infinity;
    double? guide;
    for (final double target in targets) {
      for (final double anchor in anchors) {
        final double distance = (target - anchor).abs();
        final int candidate = (origin + target - anchor).round();
        if (distance <= tolerance && distance < nearest && candidate >= (resize ? minimum : 0) && candidate <= 1000 - (resize ? leading : length)) {
          nearest = distance;
          guide = target;
          frame[field] = candidate;
        }
      }
    }
    return guide;
  }

  final double? x = align('x', 'width', delta.dx, canvas.width, targets.x, math.min(start.width, 160));
  final double? y = align('y', 'height', delta.dy, canvas.height, targets.y, math.min(start.height, 120));
  return (frame: frame, guides: (x: x, y: y));
}
