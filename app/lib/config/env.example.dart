// TEMPLATE — copy this file to `env.dart` in the same folder and fill it in.
// `env.dart` is in .gitignore, so your values never reach GitHub.
//
// For local development, run `supabase status` in the project folder and copy:
//   API_URL          -> supabaseUrl
//   PUBLISHABLE_KEY  -> supabasePublishableKey
//
// For the online project (release builds, and --dart-define=KAB_ONLINE=true), fill in
// onlineSupabaseUrl and onlinePublishableKey from the Supabase dashboard
// (Project Settings > API Keys > Publishable key).
//
// Only the publishable (anon) key belongs here. Never put the secret or
// service-role key in the app.
class Env {
  static const supabaseUrl = 'http://127.0.0.1:54321';
  static const supabasePublishableKey = 'PASTE_PUBLISHABLE_KEY_HERE';
  static const onlineSupabaseUrl = 'https://your-project-ref.supabase.co';
  static const onlinePublishableKey = 'sb_publishable_...';

  // Firebase (phone notifications). From the Firebase console: Project settings >
  // General > Your apps. Leave them empty to turn phone notifications off.
  static const firebaseProjectId = '';
  static const firebaseSenderId = ''; // "Project number"
  static const firebaseAndroidApiKey = '';
  static const firebaseAndroidAppId = ''; // 1:...:android:...
  static const firebaseIosApiKey = '';
  static const firebaseIosAppId = ''; // 1:...:ios:...
}
