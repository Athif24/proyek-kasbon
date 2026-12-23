class RouteNames {
  RouteNames._();

  static const String splash = 'splash';
  static const String login = 'login';
  static const String register = 'register';
  static const String forgotPassword = 'forgot-password';
  static const String checkEmail = 'check-email';
  static const String changePassword = 'change-password';
  static const String home = 'home';
  static const String debts = 'debts';
  static const String debtForm = 'debt-form';
  static const String debtDetail = 'debt-detail';
  static const String stats = 'stats';
  static const String notifications = 'notifications';
  static const String profile = 'profile';
  static const String contactPicker = 'contact-picker';
  static const String debtSearch = 'debt-search';
  static const String waTemplateEditor = 'wa-template-editor';
  static const String backupExport = 'backup-export';
}

class RoutePaths {
  RoutePaths._();

  /// Path nyata untuk Detail. Jangan menggabungkan [debtDetail]
  /// (yang berupa template ':id') dengan payload secara manual.
  static String debtDetailPath(String id) =>
      '$debts/${Uri.encodeComponent(id)}';

  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String checkEmail = '/check-email';
  static const String changePassword = '/change-password';
  static const String home = '/';
  static const String debts = '/debts';
  static const String debtForm = '/debts/form';
  static const String debtDetail = '/debts/:id';
  static const String stats = '/stats';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String contactPicker = '/debts/contact-picker';
  static const String debtSearch = '/debts/search';
  static const String waTemplateEditor = '/profile/wa-template';
  static const String backupExport = '/profile/backup-export';
}
