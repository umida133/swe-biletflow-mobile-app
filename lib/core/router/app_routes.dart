/// Every route path in one place.
///
/// Screens navigate with `context.push(AppRoutes.event(id))` rather than
/// hard-coded strings, so a path change is a one-line edit here.
final class AppRoutes {
  const AppRoutes._();

  // --- shell + auth -------------------------------------------------------
  static const String splash = '/';
  static const String home = '/home';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password'; // ?token=
  static const String verifyEmail = '/verify-email'; // ?token=

  // --- attendee -----------------------------------------------------------
  static const String discover = '/discover';
  static String event(String id) => '/home/events/$id';
  static String checkout(String eventId) => '/home/events/$eventId/checkout';
  static const String tickets = '/tickets';
  static String ticket(String id) => '/home/tickets/$id';
  static const String orders = '/home/orders';
  static String order(String id) => '/home/orders/$id';

  // --- account / support / notifications ----------------------------------
  static const String account = '/account';
  static const String notifications = '/home/notifications';
  static const String support = '/home/support';
  static const String supportNew =
      '/home/support/new'; // ?event=&order=&ticket=
  static String supportCase(String id) => '/home/support/$id';

  // --- door staff (Event Admin) --------------------------------------------
  static String checkInEvent(String eventId) => '/home/checkin/$eventId';

  // --- organizer ----------------------------------------------------------
  static const String organizer = '/organizer';
  static const String organizerNewEvent = '/home/organizer/events/new';
  static String organizerEvent(String id) => '/home/organizer/events/$id';
  static String organizerEditEvent(String id) =>
      '/home/organizer/events/$id/edit';
  static String organizerTickets(String id) =>
      '/home/organizer/events/$id/tickets';
  static String organizerOrders(String id) =>
      '/home/organizer/events/$id/orders';
  static String organizerAttendees(String id) =>
      '/home/organizer/events/$id/attendees';
  static String organizerStaff(String id) => '/home/organizer/events/$id/staff';
  static String organizerCampaigns(String id) =>
      '/home/organizer/events/$id/campaigns';
  static String organizerTimeline(String id) =>
      '/home/organizer/events/$id/timeline';
  static String organizerPaidSales(String id) =>
      '/home/organizer/events/$id/paid-sales';
  static const String organizerProfile = '/home/organizer/profile';

  // --- platform admin -----------------------------------------------------
  static const String admin = '/admin';
  static const String adminUsers = '/home/admin/users';
  static const String adminEvents = '/home/admin/events';
  static const String adminOrders = '/home/admin/orders';
  static const String adminPayments = '/home/admin/payments';
  static const String adminActivations = '/home/admin/activations';
  static const String adminSettings = '/home/admin/settings';
  static const String adminReports = '/home/admin/reports';
  static const String adminReportedEvents = '/home/admin/reported-events';
  static const String adminDisputes = '/home/admin/disputes';
  static const String adminPromoActivity = '/home/admin/promo-activity';
}
