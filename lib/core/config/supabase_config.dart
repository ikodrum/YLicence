class SupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://lcurkxkouemddgvwqgvb.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_ZLrsD92Zcad4i3fTehuSog_pOCeyyBB',
  );

  static const String redirectScheme = 'com.fouassi.ylicence://login-callback';
}
