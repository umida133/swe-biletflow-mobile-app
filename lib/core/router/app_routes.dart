/// Every route path and name in one place.
///
/// Screens navigate with `context.goNamed(AppRoutes.scannerName, ...)` rather
/// than hard-coded strings, so a path change is a one-line edit here.
final class AppRoutes {
  const AppRoutes._();

  static const String splash = '/';
  static const String splashName = 'splash';

  static const String login = '/login';
  static const String loginName = 'login';

  static const String events = '/events';
  static const String eventsName = 'events';

  /// Nested under [events]; carries the event id so the scanner is
  /// deep-linkable (e.g. from a push notification).
  static const String scannerPath = ':eventId/scan';
  static const String scannerName = 'scanner';

  static String scannerFor(String eventId) => '$events/$eventId/scan';

  /// A sibling of the scanner route, not a child: a child would keep the
  /// scanner mounted underneath, with the camera still running.
  static const String attendeeSearchPath = ':eventId/scan/search';
  static const String attendeeSearchName = 'attendeeSearch';

  static String attendeeSearchFor(String eventId) =>
      '${scannerFor(eventId)}/search';
}
