// Supabase settings. Anon (publishable) key secret nahi hoti, par service_role key yahan KABHI mat daalna.
const String kSupabaseUrl = 'https://kahxjymkfdhriobtwjwq.supabase.co';
const String kSupabaseAnonKey = 'sb_publishable_FPJl7H9yv6-ogOO8ClEmRQ_g_NUQxsD';

// Mobile par Google/Facebook login ke baad app par wapas aane ka deep link.
const String kAuthRedirect = 'veloure://login-callback/';

// true = jab user ki koi real chat na ho to 3 SAMPLE chats dikhao (sirf dikhane ke liye).
// Release se pehle false kar do.
const bool kShowDemoChats = false;
