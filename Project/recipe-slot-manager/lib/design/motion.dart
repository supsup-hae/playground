/// The app's motion, one place for every role
/// (`design/canvas/MotionSystem.dc.html`, `docs/plans/motion-system.plan.md`):
///
/// * the head and bars stand still; only words in them roll over
///   ([StillChrome], [RollSwitcher])
/// * a tab turns like a dial ([ScreenTurn])
/// * a neighbour in the same list winds in like film ([FilmStrip])
/// * a page opens out of the card pressed ([AppPageRoute], [OpenFrom])
/// * a confirm, a menu or a sheet covers the screen for a moment
///   ([showAppDialog], [showAppSheet], [coverAnimation])
/// * small motion inside a screen ([Reveal], [PressScale], [pressGive])
///
/// Lengths and the curve are in [AppMotion].
library;

export 'motion/covers.dart';
export 'motion/feedback.dart';
export 'motion/film_strip.dart';
export 'motion/page_route.dart';
export 'motion/screen_turn.dart';
