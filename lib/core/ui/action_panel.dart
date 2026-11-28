// lib/core/ui/action_panel.dart
//
// The app's pop-up panels (Return, Cancel booking, How reliability works, the fine
// dispute, the seat or room report and the no-show dispute). Below 840 dp, the phone
// layout, one opens as a bottom sheet; from 840 dp up as a centred dialog. Open one
// with [showActionPanel] and draw it with [ActionPanel], which takes the form of
// whichever it was opened in. The words, buttons and rules are each panel's own.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../theme/dimens.dart';
import 'breakpoints.dart';

/// What an [ActionPanel] was opened in.
enum _PanelForm { sheet, dialog }

/// Tells the [ActionPanel] below it whether it is in a sheet or a dialog.
class _PanelScope extends InheritedWidget {
  const _PanelScope({required this.form, required super.child});

  final _PanelForm form;

  static _PanelForm? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_PanelScope>()?.form;

  @override
  bool updateShouldNotify(_PanelScope oldWidget) => form != oldWidget.form;
}

/// Opens the panel [builder] builds: a modal bottom sheet below [kExpandedWidth], a
/// dialog from it up. The future completes when the panel closes, however it closed
/// (a button, a tap outside, a swipe down, the back button, or the root navigator
/// popping it), with what it was popped with.
///
/// The sheet is pushed on the root navigator, as a dialog is, so a panel that is
/// closed with `Navigator.of(context, rootNavigator: true).pop()` (the dialog host's
/// way) closes either form. Under reduce motion both appear and leave at once.
Future<T?> showActionPanel<T>({required BuildContext context, required WidgetBuilder builder}) {
  final animationStyle = (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? AnimationStyle.noAnimation : null;
  if (isExpandedWidth(context)) {
    return showDialog<T>(
      context: context,
      animationStyle: animationStyle,
      builder: (_) => _PanelScope(form: _PanelForm.dialog, child: Builder(builder: builder)),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: animationStyle,
    builder: (_) => _PanelScope(form: _PanelForm.sheet, child: Builder(builder: builder)),
  );
}

/// A panel's title, content and actions, drawn as the form [showActionPanel] opened
/// it in.
///
/// - **In a dialog**, or outside any panel: an [AlertDialog] whose title and content
///   scroll together above the actions.
/// - **In a sheet**: the title (`titleLarge`) and the content scroll together, with
///   24 at either side, above the actions, which stay in reach. The actions stand side
///   by side at equal width when every label fits on one line there; otherwise they
///   are stacked at full width, the last (the primary action) on top. 24 below them.
///   The sheet, drag handle included, is at most 90% of the window's height, and it
///   rises above the keyboard.
class ActionPanel extends StatelessWidget {
  const ActionPanel({super.key, required this.title, required this.content, required this.actions});

  final Widget title;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (_PanelScope.maybeOf(context) != _PanelForm.sheet) {
      return AlertDialog(title: title, content: content, actions: actions, scrollable: true);
    }
    final theme = Theme.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // At most 90% of the window with the drag handle above it. With the keyboard up,
    // the room above the keyboard is the tighter limit, and the sheet may use all of
    // it (up to the status bar), so the field being typed in and Send both fit.
    final maxHeight = math.max(0.0, MediaQuery.sizeOf(context).height * 0.9 - kMinInteractiveDimension);
    final titleStyle = theme.textTheme.titleLarge!.copyWith(color: theme.colorScheme.onSurface);
    final contentStyle =
        theme.dialogTheme.contentTextStyle ?? theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: Space.s24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DefaultTextStyle(style: titleStyle, child: Semantics(container: true, child: title)),
                    const SizedBox(height: Space.s16),
                    DefaultTextStyle(style: contentStyle, child: content),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s16),
            Padding(
              // Clear of the system's gesture bar too, when the keyboard is not up.
              padding: EdgeInsets.fromLTRB(Space.s24, 0, Space.s24, Space.s24 + MediaQuery.paddingOf(context).bottom),
              child: _SheetActions(children: actions),
            ),
          ],
        ),
      ),
    );
  }
}

/// A sheet's buttons: side by side at equal width when each one fits its share with
/// its label on one line, otherwise one above another at full width, the last (the
/// primary action) on top.
class _SheetActions extends MultiChildRenderObjectWidget {
  const _SheetActions({required super.children});

  @override
  _RenderSheetActions createRenderObject(BuildContext context) =>
      _RenderSheetActions(textDirection: Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderSheetActions renderObject) {
    renderObject.textDirection = Directionality.of(context);
  }
}

class _SheetActionsParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderSheetActions extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SheetActionsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SheetActionsParentData> {
  _RenderSheetActions({required TextDirection textDirection}) : _textDirection = textDirection;

  /// The space between two buttons, beside or above one another.
  static const _gap = Space.s8;

  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SheetActionsParentData) child.parentData = _SheetActionsParentData();
  }

  Iterable<RenderBox> get _children sync* {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      yield child;
    }
  }

  /// Each button's share of [width] side by side.
  double _share(double width) => (width - _gap * (childCount - 1)) / childCount;

  /// Whether every button, with its label on one line, fits its share of [width].
  bool _sideBySide(double width) {
    if (!width.isFinite) return true;
    final share = _share(width);
    return _children.every((child) => child.getMaxIntrinsicWidth(double.infinity) <= share);
  }

  Size _layout(BoxConstraints constraints, {required bool dry}) {
    assert(constraints.hasBoundedWidth, 'The actions of a sheet need a bounded width.');
    final width = constraints.maxWidth;
    if (childCount == 0) return constraints.constrain(Size(width, 0));
    Size layoutChild(RenderBox child, BoxConstraints childConstraints) {
      if (dry) return child.getDryLayout(childConstraints);
      child.layout(childConstraints, parentUsesSize: true);
      return child.size;
    }

    if (_sideBySide(width)) {
      final share = _share(width);
      final childConstraints = BoxConstraints.tightFor(width: share);
      final sizes = [for (final child in _children) layoutChild(child, childConstraints)];
      final height = sizes.fold(0.0, (tallest, size) => math.max(tallest, size.height));
      if (!dry) {
        var x = 0.0;
        for (final (i, child) in _children.indexed) {
          final dx = textDirection == TextDirection.ltr ? x : width - x - share;
          (child.parentData! as _SheetActionsParentData).offset = Offset(dx, (height - sizes[i].height) / 2);
          x += share + _gap;
        }
      }
      return constraints.constrain(Size(width, height));
    }

    final childConstraints = BoxConstraints.tightFor(width: width);
    var y = 0.0;
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final size = layoutChild(child, childConstraints);
      if (!dry) (child.parentData! as _SheetActionsParentData).offset = Offset(0, y);
      y += size.height + _gap;
    }
    return constraints.constrain(Size(width, y - _gap));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _layout(constraints, dry: true);

  @override
  void performLayout() {
    size = _layout(constraints, dry: false);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _children.fold(0.0, (widest, child) => math.max(widest, child.getMinIntrinsicWidth(double.infinity)));

  @override
  double computeMaxIntrinsicWidth(double height) {
    if (childCount == 0) return 0;
    final widest = _children.fold(0.0, (widest, child) => math.max(widest, child.getMaxIntrinsicWidth(double.infinity)));
    return widest * childCount + _gap * (childCount - 1);
  }

  double _intrinsicHeight(double width, double Function(RenderBox child, double width) measure) {
    if (childCount == 0) return 0;
    if (_sideBySide(width)) {
      final share = width.isFinite ? _share(width) : double.infinity;
      return _children.fold(0.0, (tallest, child) => math.max(tallest, measure(child, share)));
    }
    return _children.fold(0.0, (total, child) => total + measure(child, width)) + _gap * (childCount - 1);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(width, (child, w) => child.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(width, (child, w) => child.getMaxIntrinsicHeight(w));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
