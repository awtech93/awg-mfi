/// Feature & route restrictions (Zero Supabase dependency).
class UserFeatureRestrictions {
  static const Set<String> restrictedEmails = {};

  static bool isRestrictedEmail(String? email) => false;

  static bool isRestrictedUser({String? profileEmail}) => false;

  static bool isRestrictedRoute(String location) => false;
}
