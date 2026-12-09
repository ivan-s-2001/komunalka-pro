// Adapted from Cashew GPL-3.0, revision 9cfbe50, widgets/lineGraph.dart. Calendar and currency callbacks replace wallet state.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'compat.dart';
import 'openBottomSheet.dart';
import 'textWidgets.dart';
class CashewLineGraph extends StatefulWidget {
  CashewLineGraph({
    required this.spots,
    required this.maxPair,
    required this.minPair,
    required this.color,
    this.isCurved = false,
    required this.labelAt,
    required this.formatValue,
    required this.formatAxis,
    this.endDate,
    this.verticalLineAt,
    this.horizontalLineAt,
    required this.enableTouch,
    this.extraLeftPaddingIfSmall = 0,
    this.colors = const [],
    this.amountBefore = 0,
    Key? key,
  }) : super(key: key);

  final List<List<FlSpot>> spots;
  final Pair maxPair;
  final Pair minPair;
  final Color color;
  final List<Color> colors;
  final bool isCurved;
  final String Function(int) labelAt;
  final String Function(double) formatValue, formatAxis;
  final DateTime? endDate;
  final double? verticalLineAt;
  final double? horizontalLineAt;
  final bool enableTouch;
  final double extraLeftPaddingIfSmall;
  final double amountBefore;

  @override
  State<CashewLineGraph> createState() => CashewLineGraphState();
}

class CashewLineGraphState extends State<CashewLineGraph> with WidgetsBindingObserver {
  bool loaded = false;
  double extraHorizontalPadding = 10;
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 0), () {
      if (!mounted) return;
      setState(() {
        loaded = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          right: 15 + extraHorizontalPadding, top: 8, bottom: 0),
      child: GestureDetector(
        child: LineChart(
          data,
          duration: const Duration(milliseconds: 2000),
          curve: Curves.fastLinearToSlowEaseIn,
          chartRendererKey: ValueKey(1),
        ),
      ),
    );
  }

  LineChartData get data => LineChartData(
        lineTouchData: lineTouchData,
        gridData: gridData,
        borderData: borderData,
        lineBarsData: lineBarsData,
        minX: 0,
        maxX: widget.maxPair.x,
        minY: loaded
            ?
            // (widget.maxPair.y > 0 && widget.minPair.y > 0) ||
            //         (widget.maxPair.y < 0 && widget.minPair.y < 0)
            //     ? 0
            //     : widget.minPair.y
            widget.minPair.y == 0
                ? -0.000001
                : widget.minPair.y
            : widget.minPair.y - (widget.minPair.y - widget.amountBefore) * 0.7,
        maxY: loaded
            ? widget.maxPair.y == 0
                ? 0.000001
                : widget.maxPair.y
            : widget.maxPair.y + (widget.maxPair.y - widget.amountBefore) * 0.7,
        // axisTitleData: axisTitleData,
        titlesData: titlesData,
        extraLinesData: extraLinesData,
        // clipData: FlClipData.all(),
      );

  ExtraLinesData get extraLinesData => ExtraLinesData(
        horizontalLines: [
          ...(((widget.minPair.y > 0 && widget.maxPair.y > 0) ||
                  (widget.minPair.y < 0 && widget.maxPair.y < 0))
              ? []
              : [
                  HorizontalLine(
                    strokeWidth: 2,
                    y: 0,
                    color: dynamicPastel(context, widget.color, amount: 0.3)
                        .withOpacity(0.4),
                  ),
                ]),
          HorizontalLine(
            y: 0,
            color: dynamicPastel(context, widget.color, amount: 0.3)
                .withOpacity(0.4),
          ),
          ...(widget.horizontalLineAt == null
              ? []
              : [
                  HorizontalLine(
                    y: widget.horizontalLineAt!,
                    color: dynamicPastel(context, widget.color, amount: 0.3)
                        .withOpacity(0.7),
                    dashArray: [2, 2],
                  ),
                ])
        ],
        verticalLines: [
          VerticalLine(
            x: 0.0001,
            dashArray: [2, 5],
            strokeWidth: 2,
            color: dynamicPastel(context, widget.color, amount: 0.3)
                .withOpacity(0.2),
          ),
          ...(widget.verticalLineAt != null
              ? [
                  VerticalLine(
                    x: widget.maxPair.x - widget.verticalLineAt!,
                    dashArray: [2, 2],
                    strokeWidth: 2,
                    color: dynamicPastel(context, widget.color, amount: 0.3)
                        .withOpacity(0.7),
                  )
                ]
              : [])
        ],
      );

  FlTitlesData get titlesData => FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          axisNameSize: 25,
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: (value, titleMeta) {
              if (value == widget.maxPair.x + 1) {
                return SizedBox.shrink();
              }
              if ((value-value.round()).abs()>0.01) return const SizedBox.shrink();
              final text=widget.labelAt(value.round());
              return MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(1.0)),
                child: Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: TextFont(
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    fontSize: 13,
                    text: text,
                    textColor: dynamicPastel(context, widget.color,
                            amount: 0.8, inverse: true)
                        .withOpacity(0.5),
                  ),
                ),
              );
            },
            reservedSize: 28,
            interval: (widget.maxPair.x / (getIsFullScreen(context) ? 6 : 4)).ceil().clamp(1,1000).toDouble(),
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: (
              value,
              titleMeta,
            ) {
              bool show = false;
              if (value == titleMeta.max || value == titleMeta.min) {
                return SizedBox.shrink();
              } else if (value == 0) {
                show = true;
              } else if (value < widget.maxPair.y &&
                  value > 1 &&
                  value < titleMeta.max) {
                show = true;
              } else if (value > widget.minPair.y &&
                  value < 1 &&
                  value > titleMeta.min) {
                show = true;
              } else {
                return SizedBox.shrink();
              }

              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(1.0)),
                  child: TextFont(
                    overflow: TextOverflow.fade,
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.end,
                    text: widget.formatAxis(value),
                    textColor: dynamicPastel(context, widget.color,
                            amount: 0.5, inverse: true)
                        .withOpacity(0.3),
                    fontSize: 13,
                  ),
                ),
              );
            },
            // If the interval is equal to a really small number (almost 0, it freezes the app!)
            interval: double.parse((widget.maxPair.y - widget.minPair.y)
                        .toStringAsFixed(5)) ==
                    0.0
                ? 0.001
                : ((widget.maxPair.y - widget.minPair.y) /
                        (getIsFullScreen(context) ? 7 : 4))
                    .abs(),
            reservedSize: 7 +
                (widget.minPair.y <= -10000
                    ? 55
                    : widget.minPair.y <= -1000
                        ? 45
                        : widget.minPair.y <= -100
                            ? 40 + widget.extraLeftPaddingIfSmall / 2
                            : (widget.maxPair.y >= 100
                                    ? (widget.maxPair.y >= 1000 ? 37 : 33)
                                    : 25 + widget.extraLeftPaddingIfSmall) +
                                extraHorizontalPadding) +
                10 +
                12,
            // This interval needs more work
            // interval: ((((widget.maxPair.y).abs() + (widget.minPair.y).abs()) /
            //                 (getIsFullScreen(context) ? 7 : 3.6)) /
            //             5)
            //         .ceil() *
            //     5,
          ),
        ),
        topTitles: AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      );

  // FlAxisTitleData get axisTitleData => FlAxisTitleData(
  //       bottomTitle: AxisTitle(
  //         showTitle: false,
  //         titleText: "Monthly Spending",
  //         margin: 10,
  //         textStyle: TextStyle(
  //           fontSize: 15,
  //           fontWeight: FontWeight.bold,
  //         ),
  //       ),
  //     );

  int? touchedValue = null;

  LineTouchData get lineTouchData => LineTouchData(
        enabled: widget.enableTouch,
        touchSpotThreshold: 1000,
        getTouchedSpotIndicator:
            (LineChartBarData barData, List<int> spotIndexes) {
          // only show touch data for primary colored lines
          bool transparent = false;
          if (barData.color != lightenPastel(widget.color, amount: 0.3)) {
            transparent = true;
          }
          return spotIndexes.map((index) {
            return TouchedSpotIndicatorData(
              FlLine(
                color: transparent
                    ? Colors.transparent
                    : widget.color.withOpacity(0.9),
                strokeWidth: 2,
                dashArray: [2, 2],
              ),
              FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                  radius: 3,
                  color: transparent
                      ? Colors.transparent
                      : widget.color.withOpacity(0.9),
                  strokeWidth: 2,
                  strokeColor: transparent
                      ? Colors.transparent
                      : widget.color.withOpacity(0.9),
                ),
              ),
            );
          }).toList();
        },
        touchCallback: (FlTouchEvent event, LineTouchResponse? touchResponse) {
          if (!event.isInterestedForInteractions || touchResponse == null || touchResponse.lineBarSpots == null || touchResponse.lineBarSpots!.isEmpty) {
            touchedValue = null;
            return;
          }

          // print(event.runtimeType);

          double value = touchResponse.lineBarSpots![0].x;
          if (event.runtimeType == FlLongPressStart) {
            HapticFeedback.selectionClick();
          } else if (touchedValue != value.toInt() &&
              (event.runtimeType == FlLongPressMoveUpdate ||
                  event.runtimeType == FlPanUpdateEvent)) {
            HapticFeedback.selectionClick();
          }

          touchedValue = value.toInt();
        },
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => widget.color.withOpacity(0.7),
          tooltipRoundedRadius: 8,
          fitInsideVertically: true,
          fitInsideHorizontally: true,
          tooltipPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          getTooltipItems: (List<LineBarSpot> lineBarsSpot) {
            return lineBarsSpot.map((LineBarSpot lineBarSpot) {
              // only show touch data for primary colored lines
              if (lineBarSpot.bar.color !=
                  lightenPastel(widget.color, amount: 0.3)) {
                return null;
              }
              return LineTooltipItem(
                widget.labelAt(lineBarSpot.x.round())+"\n"+widget.formatValue(lineBarSpot.y),
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  fontFamilyFallback: ['Inter'],
                ),
              );
            }).toList();
          },
        ),
      );

  List<LineChartBarData> get lineBarsData => [
        for (int spotsListIndex = 0;
            spotsListIndex < widget.spots.length;
            spotsListIndex++)
          lineChartBarData(widget.spots[spotsListIndex], spotsListIndex),
      ];

  FlGridData get gridData => FlGridData(
        show: true,
        // If the interval is equal to a really small number (almost 0, it freezes the app!)
        verticalInterval: double.parse(
                    (((widget.maxPair.x).abs() + (widget.minPair.x).abs()) /
                            (getIsFullScreen(context) ? 6 : 4))
                        .toStringAsFixed(5)) ==
                0
            ? 5
            : ((widget.maxPair.x).abs() + (widget.minPair.x).abs()) /
                (getIsFullScreen(context) ? 6 : 4),
        // This interval needs more work, maybe follow the one from budgetHistoryLineGraph.dart
        // horizontalInterval:
        //     ((widget.maxPair.y).abs() + (widget.minPair.y).abs()) /
        //         (getIsFullScreen(context) ? 6 : 3.5),

        getDrawingVerticalLine: (value) {
          // print((widget.maxPair.y) /
          //     ((widget.maxPair.y).abs() + (widget.minPair.y).abs()));
          // print(((widget.minPair.y)) /
          //     ((widget.maxPair.y).abs() + (widget.minPair.y).abs()));
          return FlLine(
            color: dynamicPastel(context, widget.color, amount: 0.3)
                .withOpacity(0.2),
            // color: Colors.transparent,
            strokeWidth: 2,
            dashArray: [2, 8],
          );
        },
        // If the interval is equal to a really small number (almost 0, it freezes the app!)
        horizontalInterval: double.parse(
                    (widget.maxPair.y - widget.minPair.y).toStringAsFixed(5)) ==
                0.0
            ? 0.001
            : ((widget.maxPair.y - widget.minPair.y) /
                    (getIsFullScreen(context) ? 7 : 4))
                .abs(),
        getDrawingHorizontalLine: (value) {
          return FlLine(
            color: dynamicPastel(context, widget.color, amount: 0.3)
                .withOpacity(0.2),
            strokeWidth: 2,
            dashArray: [2, 8],
          );
        },
      );

  FlBorderData get borderData => FlBorderData(
        show: false,
      );

  LineChartBarData lineChartBarData(List<FlSpot> spots, int index) {
    return LineChartBarData(
      color: widget.colors.length > 0
          ? lightenPastel(widget.colors[index], amount: 0.3)
          : lightenPastel(widget.color, amount: 0.3),
      barWidth: 3,
      isStrokeCapRound: true,
      dotData: FlDotData(show: false),
      isCurved: widget.isCurved,
      curveSmoothness:
          appStateSettings["removeZeroTransactionEntries"] == true ? 0.1 : 0.3,
      preventCurveOverShooting: true,
      preventCurveOvershootingThreshold: 8,
      aboveBarData: BarAreaData(
        applyCutOffY: true,
        cutOffY: 0,
        show: widget.minPair.y >= 0 && widget.maxPair.y >= 0
            ? false
            : index != 0
                ? false
                : true,
        gradient: LinearGradient(
          colors: [
            index == 0
                ? widget.color.withAlpha(100)
                : widget.color.withAlpha(1),
            widget.color.withAlpha(1),
          ],
          begin: Alignment.bottomCenter,
          end: Alignment(
              0,
              widget.maxPair.y > 0
                  ? -(widget.minPair.y).abs() /
                      ((widget.maxPair.y).abs() + (widget.minPair.y).abs())
                  : -1),
        ),
        // gradientFrom: Offset(
        //     0,
        //     ((widget.maxPair.y).abs()) /
        //         ((widget.maxPair.y).abs() + (widget.minPair.y).abs())),
      ),
      belowBarData: BarAreaData(
        applyCutOffY: true,
        cutOffY: 0,
        show: widget.minPair.y <= 0 && widget.maxPair.y <= 0 ? false : true,
        gradient: LinearGradient(
          colors: [
            index == 0
                ? widget.color.withAlpha(100)
                : widget.color.withAlpha(1),
            widget.color.withAlpha(1),
          ],
          begin: Alignment.topCenter,
          end: Alignment(
              0,
              (widget.maxPair.y).abs() /
                  ((widget.maxPair.y).abs() + (widget.minPair.y).abs())),
        ),
        // gradientTo: Offset(
        //     0,
        //     ((widget.maxPair.y).abs()) /
        //         ((widget.maxPair.y).abs() + (widget.minPair.y).abs())),
      ),
      spots: spots,
    );
  }
}

class Pair {
  Pair(this.x, this.y, {this.dateTime});

  double x;
  double y;
  DateTime? dateTime;

  @override
  String toString() {
    return 'x: $x, y: $y, dateTime: $dateTime';
  }

  static Map<DateTime?, double> convertListToDateTimeMap(List<Pair> pairs) {
    Map<DateTime?, double> resultMap = {};
    for (Pair pair in pairs) resultMap[pair.dateTime] = pair.y;
    return resultMap;
  }
}

