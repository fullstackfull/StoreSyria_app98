import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:get/get.dart';

/// `G4` — A STAR RATING THAT A SCREEN READER CAN READ, AND SET.
/// =================================================================================================
///
/// WHAT WAS MEASURED, AND WHY A WRAPPER RATHER THAN FIVE LABELS. `flutter_rating_bar` 4.0.1 — the
/// pinned version — contains no `Semantics`, no `semanticLabel` and no `MergeSemantics` anywhere.
/// Each star is a bare `GestureDetector` whose `onTapDown` reads `details.localPosition.dx`. Driven
/// on the real review screen at three stars, that produced **five nodes with no label and no value,
/// each offering `tap`**, plus a separate `3 / 5` text node belonging to none of them. A
/// screen-reader user met five identical anonymous controls and could not learn the current rating
/// from any of them.
///
/// The read-only form was worse. With `ignoreGestures: true` — how a review's score is shown on
/// `product_detail_screen` — the bar produces **five nodes with no label and no action at all**:
/// `IgnorePointer` strips the gestures but leaves the nodes, so the score was never announced AND
/// the reader had five blank stops to walk past.
///
/// So this widget replaces the bar's own nodes with ONE, and which one depends on what the bar IS:
///
///  * **a control** (`onRatingUpdate` given) — an adjustable node in the shape Material's own
///    `Slider` exposes: a name, a spoken value, `increasedValue`/`decreasedValue`, and increase and
///    decrease actions. Labelling the five stars individually was rejected: a reader would still
///    never hear the current value, and would be tapping at a target whose meaning depends on where
///    inside it the finger lands.
///  * **content** (`onRatingUpdate` omitted) — one node that names the score and offers nothing,
///    because a review's rating is a fact on a card.
///
/// **Excluding the star nodes costs a screen-reader user nothing they had**, since they could not
/// tell the five apart, and it costs a sighted user nothing at all: semantics exclusion is not
/// hit-test exclusion, so every star is still tappable exactly where it is drawn.
///
/// AN ACTION IS OFFERED ONLY WHERE IT WOULD DO SOMETHING. At five stars there is no `increase` and
/// no `increasedValue`; at the floor there is no `decrease`. An action that is announced and then
/// does nothing is a worse experience than one that is not announced, and the bar's `minRating`
/// means the floor is **one star**, not zero — `math.max(value, minRating)` in the package's own
/// tap handler. Zero is the ABSENCE of a rating, spoken as such rather than as "0 of 5", which is
/// the same honest-absence rule the order screens follow for a withheld figure.
///
/// RTL NEEDS NOTHING HERE, and that was checked rather than assumed: the package reads
/// `Directionality.of(context)` and hands it to its own `Wrap`, so star one is already the
/// rightmost in Arabic. What this widget adds is the spoken half.
class AccessibleRatingBar extends StatelessWidget {
  const AccessibleRatingBar({
    super.key,
    required this.rating,
    required this.itemBuilder,
    required this.itemSize,
    this.itemCount = 5,
    this.minRating = 1,
    this.onRatingUpdate,
    this.unratedColor,
    this.label,
  });

  /// The rating as drawn. `0` means unrated.
  final double rating;

  final IndexedWidgetBuilder itemBuilder;
  final double itemSize;
  final int itemCount;

  /// The lowest rating a tap can produce, mirrored from the bar's own `minRating` so the spoken
  /// floor and the tappable floor cannot disagree.
  final double minRating;

  /// Given, the bar is an adjustable control. Omitted, it is content.
  final ValueChanged<double>? onRatingUpdate;

  final Color? unratedColor;

  /// The control's accessible name. Defaults to the review screen's own visible heading.
  final String? label;

  bool get _interactive => onRatingUpdate != null;

  /// How many whole stars `increase` and `decrease` move. The two surfaces that draw this bar both
  /// use whole stars (`allowHalfRating` is false on the control and the display bar only renders a
  /// stored score), so a step is one.
  static const double _step = 1;

  /// HOW MANY STARS ARE ACTUALLY PAINTED for [value], which is what a reader must be told.
  ///
  /// `allowHalfRating` is false on both surfaces, and the package paints a star for every index
  /// below the value — so `3.5` paints **four** whole stars, not three and a half. Announcing the
  /// raw value would therefore describe something that is not on the screen, which is the one thing
  /// an accessible name may not do. An earlier draft of this widget did exactly that and said in a
  /// comment that it was reading out "what is drawn".
  ///
  /// THE PREMISE, MEASURED RATHER THAN ASSUMED: a fraction cannot reach either surface today.
  /// `ReviewData.fromJson` parses the stored score as `json['rating_no'] as int?`, so a half would
  /// throw before it got here, and the control only ever produces whole steps. So `ceil` is the
  /// identity in practice and exists to keep the spoken and the painted halves of this widget from
  /// ever disagreeing. **If the server starts sending halves, `allowHalfRating` must be turned on
  /// in the same change** — otherwise this reads up and the stars read up with it.
  int _drawnStars(double value) => value.ceil().clamp(0, itemCount);

  String _scoreText(double value) {
    return 'rating_of_count'.trParams(<String, String>{
      'rating': _drawnStars(value).toString(),
      'count': itemCount.toString(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final Widget bar = RatingBar.builder(
      initialRating: rating,
      minRating: minRating,
      direction: Axis.horizontal,
      allowHalfRating: false,
      itemCount: itemCount,
      itemSize: itemSize,
      unratedColor: unratedColor,
      glow: false,
      ignoreGestures: !_interactive,
      itemBuilder: itemBuilder,
      onRatingUpdate: onRatingUpdate ?? (_) {},
    );

    if (!_interactive) {
      return Semantics(
        container: true,
        excludeSemantics: true,
        label: 'rated_rating_of_count'.trParams(<String, String>{
          'rating': _drawnStars(rating).toString(),
          'count': itemCount.toString(),
        }),
        child: bar,
      );
    }

    final bool canIncrease = rating + _step <= itemCount;
    final bool canDecrease = rating - _step >= minRating;

    return Semantics(
      container: true,
      excludeSemantics: true,
      slider: true,
      label: label ?? 'select_your_rate'.tr,
      value: rating <= 0 ? 'not_rated'.tr : _scoreText(rating),
      increasedValue: canIncrease
          ? _scoreText(rating <= 0 ? minRating : rating + _step)
          : '',
      decreasedValue: canDecrease ? _scoreText(rating - _step) : '',
      onIncrease: canIncrease
          ? () => onRatingUpdate!(rating <= 0 ? minRating : rating + _step)
          : null,
      onDecrease: canDecrease ? () => onRatingUpdate!(rating - _step) : null,
      child: bar,
    );
  }
}
