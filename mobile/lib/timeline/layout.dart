import 'package:mediarr_api/api.dart';

import '../l10n/l10n.dart';

const gap = 5.0;
const monthHeaderHeight = 76.0;
const dayHeaderHeight = 40.0;

sealed class TimelineRow {
  double get height;
}

class HeaderRow extends TimelineRow {
  HeaderRow(this.label, {required this.isMonth, this.count});

  final String label;
  final bool isMonth;

  /// How many items the month holds, shown beside its title.
  final int? count;

  @override
  double get height => isMonth ? monthHeaderHeight : dayHeaderHeight;
}

class Tile {
  Tile(this.item, this.index, this.width);

  final TimelineItem item;

  /// The position in the whole timeline, for opening the viewer.
  final int index;
  final double width;
}

/// A tile with its own place inside a [BlockRow].
class PlacedTile extends Tile {
  PlacedTile(
    super.item,
    super.index,
    super.width, {
    required this.left,
    required this.top,
    required this.height,
  });

  final double left;
  final double top;
  final double height;
}

/// One large tile two squares wide and two high, beside two rows of small ones: the mosaic's beat.
class BlockRow extends TimelineRow {
  BlockRow(this.tiles, this.height);

  final List<PlacedTile> tiles;

  @override
  final double height;
}

class TilesRow extends TimelineRow {
  TilesRow(this.tiles, this.height);

  final List<Tile> tiles;

  @override
  final double height;
}

double rowHeightFor(double width) => width < 600 ? 110 : 170;

double _clamp(double ratio) =>
    ratio.isFinite && ratio > 0 ? ratio.clamp(0.4, 4.0).toDouble() : 1;

/// Splits items into rows that fill the width exactly, except for an unfinished last row.
List<TilesRow> justify(
  List<TimelineItem> items,
  int start,
  double width,
  double target,
) {
  final rows = <TilesRow>[];
  final current = <(TimelineItem, int, double)>[];
  var sum = 0.0;

  void close({required bool fill}) {
    final free = width - gap * (current.length - 1);
    var height = free / sum;
    if (!fill && height > target) height = target;
    rows.add(
      TilesRow([
        for (final (item, index, ratio) in current)
          Tile(item, index, ratio * height),
      ], height),
    );
    current.clear();
    sum = 0;
  }

  for (var i = 0; i < items.length; i++) {
    final ratio = _clamp(items[i].ratio);
    current.add((items[i], start + i, ratio));
    sum += ratio;
    if (sum * target + gap * (current.length - 1) >= width) close(fill: true);
  }
  if (current.isNotEmpty) close(fill: false);
  return rows;
}

/// Equal squares, a fixed number to a row.
List<TilesRow> squares(
  List<TimelineItem> items,
  int start,
  double width,
  int perRow,
) {
  final side = (width - gap * (perRow - 1)) / perRow;
  return [
    for (var from = 0; from < items.length; from += perRow)
      TilesRow([
        for (var i = from; i < from + perRow && i < items.length; i++)
          Tile(items[i], start + i, side),
      ], side),
  ];
}

/// How many items a mosaic block holds with [perRow] squares to a row.
int blockSize(int perRow) => 1 + 2 * (perRow - 2);

/// Rows of plain squares between two blocks of the mosaic.
const _rowsBetweenBlocks = 5;

/// Squares with a large tile now and then: the first of each group, and again after a few rows,
/// on alternate sides. Every height is known from the count alone, so nothing moves as images load.
List<TimelineRow> mosaic(
  List<TimelineItem> items,
  int start,
  double width,
  int perRow,
) {
  final size = blockSize(perRow);
  if (perRow < 3 || items.length < size) {
    return squares(items, start, width, perRow);
  }
  final side = (width - gap * (perRow - 1)) / perRow;
  final big = side * 2 + gap;
  final rows = <TimelineRow>[];
  var from = 0;
  var plain = _rowsBetweenBlocks;
  var right = false;
  while (from < items.length) {
    if (plain >= _rowsBetweenBlocks && items.length - from >= size) {
      final bigLeft = right ? width - big : 0.0;
      final smallLeft = right ? 0.0 : big + gap;
      final tiles = [
        PlacedTile(
          items[from],
          start + from,
          big,
          left: bigLeft,
          top: 0,
          height: big,
        ),
      ];
      var k = from + 1;
      for (var row = 0; row < 2; row++) {
        for (var column = 0; column < perRow - 2; column++) {
          tiles.add(
            PlacedTile(
              items[k],
              start + k,
              side,
              left: smallLeft + column * (side + gap),
              top: row * (side + gap),
              height: side,
            ),
          );
          k++;
        }
      }
      rows.add(BlockRow(tiles, big));
      from = k;
      plain = 0;
      right = !right;
      continue;
    }
    final to = from + perRow < items.length ? from + perRow : items.length;
    rows.add(
      TilesRow([
        for (var i = from; i < to; i++) Tile(items[i], start + i, side),
      ], side),
    );
    from = to;
    plain++;
  }
  return rows;
}

/// A whole month from aspect ratios alone, so nothing moves as images load.
List<TimelineRow> layoutMonth(
  List<TimelineItem> items, {
  required int start,
  required double width,
  required String monthLabel,
  required String Function(String localAt) dayLabel,
  int perRow = 0,
  bool byDay = true,
  bool withMosaic = false,
  int? count,
}) {
  final target = rowHeightFor(width);
  List<TimelineRow> arrange(List<TimelineItem> part, int first) => perRow > 0
      ? (withMosaic
            ? mosaic(part, first, width, perRow)
            : squares(part, first, width, perRow))
      : justify(part, first, width, target);
  final rows = <TimelineRow>[
    HeaderRow(monthLabel, isMonth: true, count: count),
  ];
  if (!byDay) {
    rows.addAll(arrange(items, start));
    return rows;
  }
  var from = 0;
  while (from < items.length) {
    final day = items[from].localAt.substring(0, 10);
    var to = from + 1;
    while (to < items.length && items[to].localAt.substring(0, 10) == day) {
      to += 1;
    }
    rows.add(HeaderRow(dayLabel(items[from].localAt), isMonth: false));
    rows.addAll(arrange(items.sublist(from, to), start + from));
    from = to;
  }
  return rows;
}

/// Height of a month that has not loaded yet.
double estimateMonthHeight(
  int count,
  double width, [
  int perRow = 0,
  bool withMosaic = false,
]) {
  if (perRow > 0) {
    final side = (width - gap * (perRow - 1)) / perRow;
    final days = count < 12 ? count : 12;
    var rows = (count / perRow).ceil().toDouble();
    if (withMosaic && perRow >= 3) {
      // A block takes two rows for fewer items than two plain rows hold.
      final size = blockSize(perRow);
      final blocks = (count / (size + perRow * _rowsBetweenBlocks))
          .ceil()
          .clamp(0, count ~/ size);
      rows += blocks * (2 - size / perRow);
    }
    return monthHeaderHeight + days * dayHeaderHeight + rows * (side + gap);
  }
  final target = rowHeightFor(width);
  final fitting = (width / (1.4 * target + gap)).clamp(1.0, 100.0);
  final rows = (count / fitting).ceil();
  return monthHeaderHeight +
      (count < 12 ? count : 12) * dayHeaderHeight +
      rows * (target + gap);
}

/// Month names on their own, as in a heading.
List<String> get _months => [
  l.layoutJanuary,
  l.layoutFebruary,
  l.layoutMarch,
  l.layoutApril,
  l.layoutMay,
  l.layoutJune,
  l.layoutJuly,
  l.layoutAugust,
  l.layoutSeptember,
  l.layoutOctober,
  l.layoutNovember,
  l.layoutDecember,
];

/// Month names inside a date, which some languages decline.
List<String> get _monthsOf => [
  l.layoutJanuaryOf,
  l.layoutFebruaryOf,
  l.layoutMarchOf,
  l.layoutAprilOf,
  l.layoutMayOf,
  l.layoutJuneOf,
  l.layoutJulyOf,
  l.layoutAugustOf,
  l.layoutSeptemberOf,
  l.layoutOctoberOf,
  l.layoutNovemberOf,
  l.layoutDecemberOf,
];

List<String> get _weekdays => [
  l.layoutWeekdayMon,
  l.layoutWeekdayTue,
  l.layoutWeekdayWed,
  l.layoutWeekdayThu,
  l.layoutWeekdayFri,
  l.layoutWeekdaySat,
  l.layoutWeekdaySun,
];

String formatMonth(String month) {
  final parts = month.split('-');
  return l.layoutMonthYear(_months[int.parse(parts[1]) - 1], parts[0]);
}

// Local capture times have no zone. UTC keeps the wall clock of where the photo was taken.
DateTime parseLocal(String localAt) => DateTime.parse('${localAt}Z');

String formatDay(String localAt) {
  final date = parseLocal(localAt);
  return l.layoutDayLabel(
    _weekdays[date.weekday - 1],
    '${date.day}',
    _monthsOf[date.month - 1],
  );
}

String formatDateTime(String localAt) {
  final date = parseLocal(localAt);
  final minute = date.minute.toString().padLeft(2, '0');
  return l.layoutDateTime(
    '${date.day}',
    _monthsOf[date.month - 1],
    '${date.year}',
    '${date.hour}',
    minute,
  );
}

String formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit += 1;
  }
  return unit == 0 ? '$bytes B' : '${value.toStringAsFixed(1)} ${units[unit]}';
}

String formatDuration(int ms) {
  final total = (ms / 1000).round();
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  return hours > 0
      ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds'
      : '$minutes:$seconds';
}
