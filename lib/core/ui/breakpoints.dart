// lib/core/ui/breakpoints.dart
//
// The one breakpoint and the page gutter. Below [kExpandedWidth] the app is the
// phone layout (docked bar, bottom sheets); from it up, a rail, centred dialogs
// and a content column. The default 800 x 600 test window is the phone layout.

import 'package:flutter/widgets.dart';
import '../theme/dimens.dart';

/// Material's "expanded" width, in logical pixels: the app switches layout here.
const double kExpandedWidth = 840;

/// From this width up the page gutter widens from 16 to 24.
const double _kWideGutterWidth = 600;

/// Whether the window around [context] is wide enough for the expanded layout.
bool isExpandedWidth(BuildContext context) => MediaQuery.sizeOf(context).width >= kExpandedWidth;

/// The space either side of a page's content: 16, or 24 from 600 dp up.
double pageGutter(BuildContext context) => MediaQuery.sizeOf(context).width >= _kWideGutterWidth ? Space.s24 : Space.s16;
