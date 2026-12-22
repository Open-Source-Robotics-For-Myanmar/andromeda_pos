import 'package:material_ui/material_ui.dart';

/// Short landscape displays such as the 10.1" 1024x600 POS terminal need
/// tighter vertical spacing while keeping touch targets usable.
const double compactHeightBreakpoint = 680;

bool useCompactLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).height < compactHeightBreakpoint;

EdgeInsets adaptiveCardPadding(BuildContext context) =>
    EdgeInsets.all(useCompactLayout(context) ? 14 : 20);
