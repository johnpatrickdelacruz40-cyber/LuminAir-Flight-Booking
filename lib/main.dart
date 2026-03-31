// lib/main.dart
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart'; // Add this dependency to pubspec.yaml if not there

/// Single-file Flutter app (Hive for local persistence).
/// - Put into lib/main.dart
/// - Add hive & hive_flutter & intl in pubspec.yaml and run flutter pub get

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  // Open boxes
  await Hive.openBox('luminair');
  await Hive.openBox('settings'); // Box for theme setting

  // Initialize ThemeController to load initial state
  await ThemeController.init();
  
  runApp(const LuminAirApp());
}

// --- Theme Management Class ---
class ThemeController {
  static final Box _settingsBox = Hive.box('settings');
  static final ValueNotifier<ThemeMode> currentThemeMode = ValueNotifier(ThemeMode.light); // Default is Light

  static Future<void> init() async {
    final modeString = _settingsBox.get('themeMode') as String? ?? 'light';
    currentThemeMode.value = (modeString == 'dark' ? ThemeMode.dark : ThemeMode.light);
  }

  static void toggleTheme() {
    final newMode = currentThemeMode.value == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    currentThemeMode.value = newMode;
    _settingsBox.put('themeMode', newMode.toString().split('.').last);
  }
}

// --- Theme Definitions ---
class AppThemes {
  static final lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    // 1. PRIMARY COLOR: Soft Pink (Rose Quartz)
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFFB6C1), brightness: Brightness.light), 
    
    // 2. SCAFFOLD BG: Very Pale Pink/Rosy White
    scaffoldBackgroundColor: const Color(0xFFFBF0F5), 
    
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 1,
      centerTitle: false, // Set to false to left-align the logo/title
    ),
    cardColor: Colors.white,
    // Style for the main search/input card
    cardTheme: CardThemeData( 
      color: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      // 3. INPUT FILL: Pale Pinkish Lavender
      fillColor: const Color(0xFFF3E5F5), 
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide.none,
      ),
      labelStyle: const TextStyle(color: Colors.black54),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        // 4. ACCENT/BUTTON BG: Deep Blue Violet for high contrast
        backgroundColor: const Color(0xFF8A2BE2), 
        foregroundColor: Colors.white,
      ),
    ),
  );

  static final darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(seedColor: Colors.purple, brightness: Brightness.dark),
    scaffoldBackgroundColor: const Color(0xFF0B0B0C), // Dark background
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent, // Use transparent for gradient visibility
      elevation: 0,
      centerTitle: true,
      foregroundColor: Colors.white,
    ),
    cardColor: const Color(0xFF111213),
    cardTheme: CardThemeData( 
      color: const Color(0xFF111213),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Color(0x33FFFFFF), // Subtle light fill for input
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide.none,
      ),
      labelStyle: TextStyle(color: Colors.white70),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
      ),
    ),
  );
}

class LuminAirApp extends StatelessWidget {
  const LuminAirApp({super.key});

  @override
  Widget build(BuildContext context) {
    // ValueListenableBuilder listens to changes in currentThemeMode
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.currentThemeMode,
      builder: (context, themeMode, child) {
        return MaterialApp(
          title: 'LuminAir',
          debugShowCheckedModeBanner: false,
          theme: AppThemes.lightTheme, // Default Light Theme
          darkTheme: AppThemes.darkTheme, // Dark Theme
          themeMode: themeMode, // Use the persisted/current theme mode
          home: const EntryDecider(),
        );
      },
    );
  }
}

/// --- Simple helpers for Hive storage ---
/// We store JSON encoded strings under keys:
/// - 'users' -> JSON map username -> password
/// - 'bookings_<username>' -> JSON list of bookings
class Storage {
  static Box get box => Hive.box('luminair');

  static Future<Map<String, String>> loadUsers() async {
    final s = box.get('users') as String?;
    if (s == null) return {};
    final Map<String, dynamic> m = jsonDecode(s);
    return m.map((k, v) => MapEntry(k.toString(), v.toString()));
  }

  static Future<void> saveUsers(Map<String, String> users) async {
    await box.put('users', jsonEncode(users));
  }
  
  // NOTE: Removed persistent session storage from Hive (currentUser, setCurrentUser)

  static Future<List<Map<String, dynamic>>> loadBookings(String username) async {
    final s = box.get('bookings_$username') as String?;
    if (s == null) return [];
    final List<dynamic> arr = jsonDecode(s);
    return arr.cast<Map<String, dynamic>>();
  }

  static Future<void> saveBookings(String username, List<Map<String, dynamic>> bookings) async {
    await box.put('bookings_$username', jsonEncode(bookings));
  }
}

/// EntryDecider: Manages the active session state and listens to app lifecycle.
class EntryDecider extends StatefulWidget {
  const EntryDecider({super.key});
  @override
  State<EntryDecider> createState() => _EntryDeciderState();
}

// ADDED WidgetsBindingObserver to detect app lifecycle changes
class _EntryDeciderState extends State<EntryDecider> with WidgetsBindingObserver {
  // Session state is now held in memory
  String? _currentUser;

  @override
  void initState() {
    super.initState();
    // Start listening to app lifecycle events
    WidgetsBinding.instance.addObserver(this);
    // Since we removed the Hive session persistence, _currentUser starts as null.
  }

  @override
  void dispose() {
    // Stop listening when the widget is removed
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // --- LIFECYCLE METHOD ---
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    // This block handles the desired session behavior:
    // If the app is PAUSED (sent to background or killed), we clear the session state.
    if (state == AppLifecycleState.paused) {
      // Clear the session state when the app is backgrounded/killed.
      // This means if the user returns after a hard close, they will land on the login screen.
      setState(() {
        _currentUser = null;
      });
      // NOTE: We don't clear on 'inactive' (e.g., pulling down notifications or incoming call)
      // We only clear on 'paused' which indicates the app is no longer visible.
    }
  }

  void _login(String username) {
    setState(() {
      _currentUser = username;
    });
  }

  void _logout() {
    setState(() {
      _currentUser = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUser != null) {
      return HomePage(
        username: _currentUser!, 
        onLogout: _logout, // Pass logout callback to HomePage
      );
    }
    // If not logged in, show the WelcomeScreen and pass the login callback
    return WelcomeScreen(onLoginSuccess: _login);
  }
}

/// ---------------- Welcome / Register / Login (with Theme Toggle) ----------------

class WelcomeScreen extends StatefulWidget {
  final ValueChanged<String> onLoginSuccess;
  const WelcomeScreen({super.key, required this.onLoginSuccess});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool showLogin = true;
  void toggle() => setState(() => showLogin = !showLogin);

  @override
  Widget build(BuildContext context) {
    // Listen to theme changes to adjust the background color of the screen wrapper
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.currentThemeMode,
      builder: (context, mode, child) {
        final isDark = mode == ThemeMode.dark;

        return Scaffold(
          // Use a container for the login screen background (simple light/dark color)
          body: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0B0B0C) : const Color(0xFFFBF0F5), // Using new light BG color
            ),
            child: Stack(
              children: [
                Center(
                  child: showLogin 
                      ? LoginCard(onSignupTap: toggle, onLoginSuccess: widget.onLoginSuccess) 
                      : SignupCard(onLoginTap: toggle, onLoginSuccess: widget.onLoginSuccess),
                ),
                // Mode Switch Button (Top Right)
                Positioned(
                  top: 50,
                  right: 20,
                  child: IconButton(
                    icon: Icon(
                      isDark ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                      color: isDark ? Colors.yellow : Colors.blueGrey,
                      size: 28,
                    ),
                    onPressed: ThemeController.toggleTheme,
                  ),
                ),
              ],
            ),
          ),
        );
      }
    );
  }
}

class LoginCard extends StatefulWidget {
  final VoidCallback onSignupTap;
  final ValueChanged<String> onLoginSuccess;
  const LoginCard({super.key, required this.onSignupTap, required this.onLoginSuccess});
  @override
  State<LoginCard> createState() => _LoginCardState();
}

class _LoginCardState extends State<LoginCard> {
  final userCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool loading = false;

  void snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> tryLogin() async {
    final u = userCtrl.text.trim();
    final p = passCtrl.text;
    if (u.isEmpty || p.isEmpty) {
      snack("Enter username & password");
      return;
    }
    setState(() => loading = true);
    final users = await Storage.loadUsers();
    await Future.delayed(const Duration(milliseconds: 250));
    if (users[u] == p) {
      // Call the success callback, which updates the EntryDecider's state
      widget.onLoginSuccess(u); 
    } else {
      snack("Wrong username or password");
    }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = Theme.of(context).elevatedButtonTheme.style?.backgroundColor?.resolve({}) ?? Colors.blue;

    return Container(
      width: 440,
      padding: const EdgeInsets.all(20),
      // Card appearance depends on theme mode
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: isDark ? null : [BoxShadow(color: Colors.grey.withOpacity(0.3), blurRadius: 10)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // --- LOGO IMPLEMENTATION (Large) ---
        ClipRRect(
          borderRadius: BorderRadius.circular(10.0),
          child: Image.asset(
            'assets/LuminAirLogo.png', // <--- CORRECTED LOGO PATH
            height: 60, // Specified height
            fit: BoxFit.contain,
          ),
        ),
        const SizedBox(height: 6),
        Text("Login to your account", style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
        const SizedBox(height: 16),
        TextField(controller: userCtrl, decoration: const InputDecoration(labelText: "Username")),
        const SizedBox(height: 8),
        TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: "Password")),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: loading ? null : tryLogin,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            backgroundColor: accentColor, // Use the new accent color
            foregroundColor: Colors.white,
          ),
          child: loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white)) : const Text("Login"),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: widget.onSignupTap,
          child: Text("Don't have an account? Register", style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
        )
      ]),
    );
  }
}

class SignupCard extends StatefulWidget {
  final VoidCallback onLoginTap;
  final ValueChanged<String> onLoginSuccess;
  const SignupCard({super.key, required this.onLoginTap, required this.onLoginSuccess});
  @override
  State<SignupCard> createState() => _SignupCardState();
}

class _SignupCardState extends State<SignupCard> {
  final userCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final pass2Ctrl = TextEditingController();
  bool loading = false;

  void snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> trySignup() async {
    final u = userCtrl.text.trim();
    final p = passCtrl.text;
    final p2 = pass2Ctrl.text;
    if (u.isEmpty || p.isEmpty || p2.isEmpty) {
      snack("Fill everything");
      return;
    }
    if (p != p2) {
      snack("Passwords do not match");
      return;
    }
    setState(() => loading = true);
    final users = await Storage.loadUsers();
    if (users.containsKey(u)) {
      snack("Username already exists");
      setState(() => loading = false);
      return;
    }
    users[u] = p;
    await Storage.saveUsers(users);
    await Storage.saveBookings(u, []); // initialize
    await Future.delayed(const Duration(milliseconds: 200));
    
    // Call the success callback, which updates the EntryDecider's state
    widget.onLoginSuccess(u); 
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = Theme.of(context).elevatedButtonTheme.style?.backgroundColor?.resolve({}) ?? Colors.blue;

    return Container(
      width: 440,
      padding: const EdgeInsets.all(20),
      // Card appearance depends on theme mode
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: isDark ? null : [BoxShadow(color: Colors.grey.withOpacity(0.3), blurRadius: 10)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // --- LOGO IMPLEMENTATION (Large) ---
        ClipRRect(
          borderRadius: BorderRadius.circular(10.0),
          child: Image.asset(
            'assets/LuminAirLogo.png', // <--- CORRECTED LOGO PATH
            height: 60, // Specified height
            fit: BoxFit.contain,
          ),
        ),
        const SizedBox(height: 6),
        Text("Create account", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).textTheme.titleLarge?.color)),
        const SizedBox(height: 12),
        TextField(controller: userCtrl, decoration: const InputDecoration(labelText: "Username")),
        const SizedBox(height: 8),
        TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: "Password")),
        const SizedBox(height: 8),
        TextField(controller: pass2Ctrl, obscureText: true, decoration: const InputDecoration(labelText: "Repeat Password")),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: loading ? null : trySignup,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            backgroundColor: accentColor, // Use the new accent color
            foregroundColor: Colors.white,
          ),
          child: loading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white)) : const Text("Register"),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: widget.onLoginTap,
          child: Text("Already have an account? Login", style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
        )
      ]),
    );
  }
}

/// ---------------- Home / Search / Bookings ----------------

class HomePage extends StatefulWidget {
  final String username;
  final VoidCallback onLogout; // Added logout callback
  const HomePage({super.key, required this.username, required this.onLogout});
  @override
  State<HomePage> createState() => _HomePageState();
}

// Added SingleTickerProviderStateMixin for animation controller
class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  // Trip type
  bool isRoundTrip = true;

  // Animation controllers
  late AnimationController _controller;
  late Animation<Offset> _offsetAnimation;

  // Big mock list of places (city + code + name)
  final List<Map<String, String>> places = List.unmodifiable([
    {"city": "Manila", "code": "MNL", "name": "Ninoy Aquino Intl"},
    {"city": "Cebu", "code": "CEB", "name": "Mactan–Cebu Intl"},
    {"city": "Davao", "code": "DVO", "name": "Francisco Bangoy"},
    {"city": "Taipei", "code": "TPE", "name": "Taiwan Taoyuan"},
    {"city": "Tokyo", "code": "NRT", "name": "Narita Intl"},
    {"city": "Osaka", "code": "KIX", "name": "Kansai Intl"},
    {"city": "Seoul", "code": "ICN", "name": "Incheon Intl"},
    {"city": "Singapore", "code": "SIN", "name": "Changi"},
    {"city": "Hong Kong", "code": "HKG", "name": "Hong Kong Intl"},
    {"city": "Bangkok", "code": "BKK", "name": "Suvarnabhumi"},
    {"city": "Kuala Lumpur", "code": "KUL", "name": "Kuala Lumpur Intl"},
    {"city": "Clark", "code": "CRK", "name": "Clark Intl"},
    {"city": "Los Angeles", "code": "LAX", "name": "LAX"},
    {"city": "San Francisco", "code": "SFO", "name": "SFO"},
    {"city": "Sydney", "code": "SYD", "name": "Sydney Intl"},
    {"city": "Melbourne", "code": "MEL", "name": "Melbourne Intl"},
    {"city": "Jakarta", "code": "CGK", "name": "Soekarno–Hatta"},
    {"city": "Hanoi", "code": "HAN", "name": "Noi Bai"},
    {"city": "Ho Chi Minh", "code": "SGN", "name": "Tan Son Nhat"},
    {"city": "Beijing", "code": "PEK", "name": "Beijing Capital"},
    {"city": "Shanghai", "code": "PVG", "name": "Pudong"},
    {"city": "Mumbai", "code": "BOM", "name": "Chhatrapati Shivaji"},
    {"city": "Delhi", "code": "DEL", "name": "Indira Gandhi"},
    {"city": "Manila - NAIA 1", "code": "MNL1", "name": "NAIA T1"},
    {"city": "Manila - NAIA 3", "code": "MNL3", "name": "NAIA T3"},
    {"city": "Solo (Surakarta)", "code": "SOC", "name": "Adi Soemarmo International Airport"},
  ]);

  Map<String, String>? from;
  Map<String, String>? to;
  DateTime? depart;
  DateTime? ret;
  String cabin = "Economy";

  // Travelers categories
  int adult = 1;
  int student = 0;
  int senior = 0;
  int youth = 0;
  int child = 0;
  int toddler = 0;
  int infant = 0;

  List<Map<String, dynamic>> bookings = [];

  @override
  void initState() {
    super.initState();
    _loadBookings();

    // Animation setup for the main search card
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    )..forward();

    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.2), // Start slightly below
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadBookings() async {
    final b = await Storage.loadBookings(widget.username);
    setState(() => bookings = b);
  }

  int totalTravelers() => adult + student + senior + youth + child + toddler + infant;

  void logout() {
    // Call the logout callback passed from EntryDecider
    widget.onLogout();
    // Since EntryDecider will rebuild and show WelcomeScreen, no navigation needed here.
  }

  Future<void> pickDate(bool isDepart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        if (isDepart) depart = picked;
        else ret = picked;
      });
    }
  }

  void openPlacePicker(bool forFrom) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent, // For dark theme modals
      builder: (ctx) {
        final TextEditingController search = TextEditingController();
        List<Map<String, String>> filtered = places;
        return StatefulBuilder(builder: (c, setS) {
          void doFilter(String q) {
            if (q.isEmpty) {
              setS(() => filtered = places);
            } else {
              final low = q.toLowerCase();
              setS(() => filtered = places.where((p) {
                    return p['city']!.toLowerCase().contains(low) ||
                        p['code']!.toLowerCase().contains(low) ||
                        (p['name'] ?? '').toLowerCase().contains(low);
                  }).toList());
            }
          }

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor, // Use scaffold background for consistency
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              height: 520,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      controller: search,
                      decoration: const InputDecoration(labelText: "Search city or code"),
                      onChanged: doFilter,
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final p = filtered[i];
                        return ListTile(
                          title: Text("${p['city']} (${p['code']})", style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(p['name'] ?? '', style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
                          onTap: () {
                            setState(() {
                              if (forFrom) from = p;
                              else to = p;
                            });
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  void openTravelersDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        int a = adult, s = student, sr = senior, y = youth, c = child, t = toddler, i = infant;
        return StatefulBuilder(builder: (cxt, setS) {
          int currentTotal() => a + s + sr + y + c + t + i;

          Widget row(String label, int value, void Function() dec, void Function() inc) {
            // Helper function to check max total travelers (e.g., 9)
            void safeInc() {
              if (currentTotal() < 9) inc();
            }
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Expanded(child: Text(label)),
                Row(children: [
                  IconButton(onPressed: dec, icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent)),
                  Text("$value"),
                  IconButton(onPressed: safeInc, icon: Icon(Icons.add_circle_outline, color: isDark ? Colors.lightGreen : Colors.green)),
                ])
              ]),
            );
          }

          return AlertDialog(
            title: const Text("Travelers"),
            content: SingleChildScrollView(
              child: Column(children: [
                row("Adults (18-64)", a, () => setS(() { if (a>1) a--; }), () => setS(() => a++)),
                row("Students (18+)", s, () => setS(() { if (s>0) s--; }), () => setS(() => s++)),
                row("Seniors (65+)", sr, () => setS(() { if (sr>0) sr--; }), () => setS(() => sr++)),
                row("Youths (12-17)", y, () => setS(() { if (y>0) y--; }), () => setS(() => y++)),
                row("Children (2-11)", c, () => setS(() { if (c>0) c--; }), () => setS(() => c++)),
                row("Toddlers seat (<2)", t, () => setS(() { if (t>0) t--; }), () => setS(() => t++)),
                row("Infants on lap (<2)", i, () => setS(() { if (i>0) i--; }), () => setS(() => i++)),
                Padding(
                  padding: const EdgeInsets.only(top: 12.0),
                  child: Text("Total Travelers: ${currentTotal()}", style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    adult = a; student = s; senior = sr; youth = y; child = c; toddler = t; infant = i;
                  });
                  Navigator.pop(ctx);
                },
                child: const Text("Apply"),
              )
            ]
          );
        });
      },
    );
  }

  void openCabinSelector() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (ct) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Text("Select Cabin Class", style: Theme.of(ct).textTheme.titleLarge),
            ),
            ...["Economy", "Premium Economy", "Business", "First"].map((c) {
              return ListTile(
                title: Text(c),
                trailing: c == cabin ? Icon(Icons.check, color: isDark ? Colors.lightGreen : Colors.green) : null,
                onTap: () {
                  setState(() => cabin = c);
                  Navigator.pop(ct);
                },
              );
            }).toList()
          ]),
        );
      },
    );
  }

  double cabinMultiplier(String c) {
    switch (c) {
      case "Economy":
        return 1.0;
      case "Premium Economy":
        return 1.25;
      case "Business":
        return 1.7;
      case "First":
        return 2.4;
      default:
        return 1.0;
    }
  }

  int basePrice(String fromCode, String toCode) {
    // consistent pseudo-random base by hashing codes
    final seed = fromCode.hashCode ^ toCode.hashCode;
    final rnd = Random(seed);
    return 1000 + rnd.nextInt(4000); // ₱1000 - ₱4999 base
  }

  // Reload fix applied here
  void searchFlights() async {
    if (from == null || to == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Pick From & To")));
      return;
    }
    if (depart == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Pick departure date")));
      return;
    }
    if (isRoundTrip && ret == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Pick return date")));
      return;
    }
    // Added check to ensure return date is after departure date
    if (isRoundTrip && ret != null && ret!.isBefore(depart!)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Return date must be after departure date")));
      return;
    }

    final base = basePrice(from!['code']!, to!['code']!);
    final multiplier = cabinMultiplier(cabin);
    final perPerson = (base * multiplier).round();

    // generate many mock flights
    final List<Map<String, dynamic>> flights = List.generate(30, (i) {
      final rnd = Random(base + i);
      final depHour = 1 + rnd.nextInt(22);
      final depMin = [0, 15, 30, 45][rnd.nextInt(4)];
      final durHours = 1 + rnd.nextInt(8);
      final durMins = [0, 15, 30, 45][rnd.nextInt(4)];
      final stops = rnd.nextBool() ? "nonstop" : "${1 + rnd.nextInt(2)} stop";
      final price = max(800, perPerson + rnd.nextInt(1200) - 200);
      return {
        "airline": (i % 3 == 0) ? "Philippine Airlines" : ((i % 3 == 1) ? "Cebu Pacific" : "AirAsia"),
        "flightNo": "${(100 + i)}-${from!['code']}-${to!['code']}",
        "departTime": "${depHour.toString().padLeft(2,'0')}:${depMin.toString().padLeft(2,'0')}",
        "duration": "${durHours}h ${durMins}m",
        "stops": stops,
        "price": price,
      };
    });

    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => ResultsPage(
        username: widget.username,
        from: from!,
        to: to!,
        depart: depart!,
        ret: isRoundTrip ? ret : null,
        flights: flights,
        travelers: totalTravelers(),
        cabin: cabin,
        isRound: isRoundTrip,
      ),
    ));

    // RELOAD BOOKINGS HERE after returning from the booking flow
    _loadBookings();
  }
  // End reload fix

  Future<void> cancelBooking(int idx) async {
    final b = await Storage.loadBookings(widget.username);
    b.removeAt(idx);
    await Storage.saveBookings(widget.username, b);
    _loadBookings();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Booking cancelled successfully.")));
  }

  String formatDate(DateTime d) => DateFormat('MM/dd/yyyy').format(d);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        // --- LOGO IMPLEMENTATION in AppBar ---
        title: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(5.0),
              child: Image.asset(
                'assets/LuminAirLogo.png', // <--- CORRECTED LOGO PATH
                height: 30, // Specified height
                width: 30,  // Specified width
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 8),
            Text("Hello, ${widget.username}", style: TextStyle(fontSize: 18)),
          ],
        ),
        // --- End LOGO IMPLEMENTATION in AppBar ---
        actions: [
          IconButton(
            onPressed: logout,
            icon: Icon(Icons.logout, color: isDark ? Colors.redAccent : Colors.red),
          ),
          IconButton(
            icon: Icon(
              isDark ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
              color: isDark ? Colors.yellow : Colors.indigo,
            ),
            onPressed: ThemeController.toggleTheme,
          ),
        ],
      ),
      // Background handling for Light/Dark mode
      body: Container(
        decoration: isDark
            ? const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.0, -0.6),
                  radius: 1.0,
                  colors: [
                    Color(0xFF1E0B38),
                    Color(0xFF0B0B0C),
                  ],
                  stops: [0.0, 1.0],
                ),
              )
            : BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor, // Use new light color
              ),
        child: ListView(padding: const EdgeInsets.all(12), children: [
          // Section: Book a flight - Wrapped in SlideTransition
          SlideTransition(
            position: _offsetAnimation,
            child: FadeTransition(
              opacity: _controller,
              child: Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text("Book a flight", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Row(children: [
                      ChoiceChip(
                        label: const Text("Round Trip"),
                        selected: isRoundTrip,
                        onSelected: (_) => setState(() => isRoundTrip = true),
                        selectedColor: Theme.of(context).colorScheme.primary, // Use primary color
                        labelStyle: TextStyle(color: isDark ? Colors.white : Colors.black),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text("One Way"),
                        selected: !isRoundTrip,
                        onSelected: (_) => setState(() => isRoundTrip = false),
                        selectedColor: Theme.of(context).colorScheme.primary, // Use primary color
                        labelStyle: TextStyle(color: isDark ? Colors.white : Colors.black),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    _buildPlaceTile(
                      icon: Icons.flight_takeoff,
                      title: from == null ? "From (tap to choose)" : "${from!['city']} (${from!['code']})",
                      subtitle: from == null ? null : from!['name'] ?? '',
                      onTap: () => openPlacePicker(true),
                    ),
                    const SizedBox(height: 8),
                    _buildPlaceTile(
                      icon: Icons.flight_land,
                      title: to == null ? "To (tap to choose)" : "${to!['city']} (${to!['code']})",
                      subtitle: to == null ? null : to!['name'] ?? '',
                      onTap: () => openPlacePicker(false),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: _buildDateTile(
                          isDepart: true,
                          date: depart,
                          onTap: () => pickDate(true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isRoundTrip)
                        Expanded(
                          child: _buildDateTile(
                            isDepart: false,
                            date: ret,
                            onTap: () => pickDate(false),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 8),
                    _buildGenericTile(
                      icon: Icons.people,
                      title: "Travelers: ${totalTravelers()}",
                      subtitle: "Tap to manage",
                      onTap: openTravelersDialog,
                    ),
                    const SizedBox(height: 8),
                    _buildGenericTile(
                      icon: Icons.airline_seat_recline_extra,
                      title: "Cabin: $cabin",
                      onTap: openCabinSelector,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: searchFlights,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 52),
                        backgroundColor: Theme.of(context).elevatedButtonTheme.style?.backgroundColor?.resolve({}) ?? Colors.blue, // Use new accent
                        foregroundColor: Colors.white,
                        shadowColor: isDark ? Colors.purple.withOpacity(0.8) : Theme.of(context).elevatedButtonTheme.style?.backgroundColor?.resolve({})?.withOpacity(0.5) ?? Colors.blue.withOpacity(0.5),
                        elevation: 10,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text("Search Flights", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Section: My Bookings
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text("My bookings", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                bookings.isEmpty
                    ? const Padding(padding: EdgeInsets.all(8), child: Text("No bookings yet"))
                    : Column(children: bookings.asMap().entries.map((e) {
                        final idx = e.key;
                        final b = e.value;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(color: isDark ? Colors.blueGrey.withOpacity(0.2) : Colors.grey.shade300, width: 1),
                            ),
                            color: isDark ? const Color(0xFF141416) : Colors.grey.shade100,
                            child: ListTile(
                              title: Text(
                                "${b['fromCode']} → ${b['toCode']} • ₱${b['total']}",
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                "${b['airline']} • ${b['departDate']}${b['returnDate'] != null ? ' - ${b['returnDate']}' : ''}",
                                style: TextStyle(color: isDark ? Colors.white70 : Colors.black54),
                              ),
                              trailing: PopupMenuButton(
                                icon: Icon(Icons.more_vert, color: isDark ? Colors.white70 : Colors.black54),
                                itemBuilder: (_) => [
                                  const PopupMenuItem(value: 'cancel', child: Text('Cancel Booking', style: TextStyle(color: Colors.redAccent))),
                                ],
                                onSelected: (v) {
                                  if (v == 'cancel') {
                                    cancelBooking(idx);
                                  }
                                },
                              ),
                            ),
                          ),
                        );
                      }).toList())
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildPlaceTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;

    return ListTile(
      tileColor: isDark ? const Color(0xFF1A1A1C) : const Color(0xFFF3E5F5), // Use input fill color
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      leading: Icon(icon, color: isDark ? Colors.lightBlueAccent : primaryColor),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: subtitle != null ? Text(subtitle, style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)) : null,
      trailing: Icon(Icons.chevron_right, color: isDark ? Colors.white70 : Colors.black54),
      onTap: onTap,
    );
  }

  Widget _buildDateTile({
    required bool isDepart,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      tileColor: isDark ? const Color(0xFF1A1A1C) : const Color(0xFFF3E5F5), // Use input fill color
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      leading: Icon(isDepart ? Icons.calendar_today : Icons.calendar_today_outlined, color: isDark ? Colors.lightGreen : Colors.green),
      title: Text(date == null ? (isDepart ? "Departure" : "Return") : (isDepart ? "Depart: ${formatDate(date)}" : "Return: ${formatDate(date)}")),
      onTap: onTap,
    );
  }

  Widget _buildGenericTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      tileColor: isDark ? const Color(0xFF1A1A1C) : const Color(0xFFF3E5F5), // Use input fill color
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      leading: Icon(icon, color: isDark ? Colors.orangeAccent : Colors.orange),
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle, style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)) : null,
      trailing: Icon(Icons.chevron_right, color: isDark ? Colors.white70 : Colors.black54),
      onTap: onTap,
    );
  }
}

/// ---------------- Results -> Confirm -> Book ----------------

class ResultsPage extends StatelessWidget {
  final String username;
  final Map<String, String> from;
  final Map<String, String> to;
  final DateTime depart;
  final DateTime? ret;
  final List<Map<String, dynamic>> flights;
  final int travelers;
  final String cabin;
  final bool isRound;

  const ResultsPage({
    super.key,
    required this.username,
    required this.from,
    required this.to,
    required this.depart,
    required this.ret,
    required this.flights,
    required this.travelers,
    required this.cabin,
    required this.isRound,
  });

  String fmt(DateTime d) => DateFormat('MM/dd/yyyy').format(d);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text("${from['code']} → ${to['code']}"),
        // Background color handled by theme now
        elevation: 4,
      ),
      body: Container(
        color: Theme.of(context).scaffoldBackgroundColor, // Maintain consistent background
        child: ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: flights.length,
          itemBuilder: (_, i) {
            final f = flights[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Card(
                color: isDark ? const Color(0xFF151517) : Colors.white, // Card color distinction
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                child: ListTile(
                  title: Text("${f['airline']} • ${f['flightNo']}", style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("${f['departTime']} • ${f['duration']} • ${f['stops']}", style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text("₱${f['price']}", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? Colors.lightGreen : Colors.green)),
                    
                    const SizedBox(height: 2), 
                    
                    ElevatedButton(
                      onPressed: () {
                        // go to confirmation
                        Navigator.push(context, MaterialPageRoute(builder: (_) => ConfirmPage(
                          username: username,
                          from: from,
                          to: to,
                          depart: depart,
                          ret: ret,
                          flight: f,
                          travelers: travelers,
                          cabin: cabin,
                          isRound: isRound,
                        )));
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).elevatedButtonTheme.style?.backgroundColor?.resolve({}) ?? Colors.blue, // Use new accent
                        
                        // FIX FOR OVERFLOW: Reduced padding and minimum size
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap, // Makes button occupy less space
                      ),
                      // FIX FOR OVERFLOW: Use smaller font size
                      child: const Text("Select", style: TextStyle(fontSize: 11)),
                    )
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class ConfirmPage extends StatefulWidget {
  final String username;
  final Map<String, String> from;
  final Map<String, String> to;
  final DateTime depart;
  final DateTime? ret;
  final Map<String, dynamic> flight;
  final int travelers;
  final String cabin;
  final bool isRound;
  const ConfirmPage({
    super.key,
    required this.username,
    required this.from,
    required this.to,
    required this.depart,
    required this.ret,
    required this.flight,
    required this.travelers,
    required this.cabin,
    required this.isRound,
  });

  @override
  State<ConfirmPage> createState() => _ConfirmPageState();
}

class _ConfirmPageState extends State<ConfirmPage> {
  bool paying = false;

  double cabinMultiplier(String c) {
    switch (c) {
      case "Economy":
        return 1.0;
      case "Premium Economy":
        return 1.25;
      case "Business":
      case "First":
        return 2.4;
      default:
        return 1.0;
    }
  }

  int calculateTotal() {
    final perPersonBase = (widget.flight['price'] as int);
    final roundFactor = widget.isRound ? 2 : 1;
    final mult = cabinMultiplier(widget.cabin);
    final finalPer = (perPersonBase * mult * roundFactor).round();
    final taxes = (finalPer * 0.12).round();
    const baggage = 0; // included (mock)
    return (finalPer + taxes + baggage) * widget.travelers;
  }

  Future<void> doPayAndSave() async {
    setState(() => paying = true);
    await Future.delayed(const Duration(seconds: 1)); // simulate payment
    final total = calculateTotal();
    // create booking map
    final booking = {
      'from': widget.from['city'],
      'to': widget.to['city'],
      'fromCode': widget.from['code'],
      'toCode': widget.to['code'],
      'airline': widget.flight['airline'],
      'flightNo': widget.flight['flightNo'],
      'departDate': DateFormat('MM/dd/yyyy').format(widget.depart),
      'returnDate': widget.ret == null ? null : DateFormat('MM/dd/yyyy').format(widget.ret!),
      'cabin': widget.cabin,
      'travelers': widget.travelers,
      'total': total,
      'timestamp': DateTime.now().toIso8601String(),
    };

    final b = await Storage.loadBookings(widget.username);
    b.add(booking);
    await Storage.saveBookings(widget.username, b);
    setState(() => paying = false);

    // show success then pop to home
    showDialog(context: context, builder: (dctx) {
      return AlertDialog(
        title: const Text("Booking Confirmed! ✈️"),
        content: Text("Your booking of ₱$total is confirmed for flight ${widget.flight['flightNo']}."),
        actions: [
          TextButton(onPressed: () {
            Navigator.pop(dctx);
            
            // Pop twice to get back to the HomePage
            Navigator.pop(context); // Pops ConfirmPage -> ResultsPage
            Navigator.pop(context); // Pops ResultsPage -> HomePage (which then triggers _loadBookings in searchFlights)
          }, child: const Text("Done"))
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // Calculated only once
    final perPerson = widget.flight['price'] as int;
    final roundFactor = widget.isRound ? 2 : 1;
    final mult = cabinMultiplier(widget.cabin);
    final finalPer = (perPerson * mult * roundFactor).round();
    final taxes = (finalPer * 0.12).round();
    final total = calculateTotal(); // Use the dedicated method

    return Scaffold(
      appBar: AppBar(title: const Text("Confirm Booking")),
      body: Container(
        color: Theme.of(context).scaffoldBackgroundColor, // Background
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            color: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  "${widget.from['city']} (${widget.from['code']}) → ${widget.to['city']} (${widget.to['code']})",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.lightBlueAccent : Theme.of(context).colorScheme.primary), // Use primary color
                ),
                Divider(height: 20, color: isDark ? Colors.white12 : Colors.grey.shade300),
                _buildInfoRow("Airline", "${widget.flight['airline']} (${widget.flight['flightNo']})"),
                _buildInfoRow("Departure Time", "${widget.flight['departTime']} (${widget.flight['duration']})"),
                _buildInfoRow("Trip Type", widget.isRound ? "Round trip" : "One-way"),
                _buildInfoRow("Cabin Class", widget.cabin),
                _buildInfoRow("Travelers", "${widget.travelers}", valueColor: isDark ? Colors.purpleAccent : Theme.of(context).elevatedButtonTheme.style?.backgroundColor?.resolve({}) ?? Colors.indigo), // Use accent color
                Divider(height: 20, color: isDark ? Colors.white12 : Colors.grey.shade300),
                _buildPriceRow("Price per Person (Base)", "₱${perPerson}"),
                _buildPriceRow("Adjusted Fare (Cabin/Round)", "₱$finalPer"),
                _buildPriceRow("Taxes/Fees (Approx)", "₱${taxes * widget.travelers}"),
                Divider(height: 20, color: isDark ? Colors.white12 : Colors.grey.shade300),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("TOTAL PRICE", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    Text("₱$total", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: isDark ? Colors.lightGreen : Colors.green)),
                  ],
                ),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: paying ? null : doPayAndSave,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
              backgroundColor: isDark ? Colors.lightGreen : Colors.green, // Green for 'Pay' action
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 8,
            ),
            child: paying ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.black)) : const Text("Pay & Book", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          )
        ]),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color valueColor = Colors.white}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
          Text(value, style: TextStyle(fontWeight: FontWeight.w500, color: valueColor)),
        ],
      ),
    );
  }

  Widget _buildPriceRow(String label, String value, {Color valueColor = Colors.white}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
          Text(value, style: TextStyle(fontWeight: FontWeight.w500, color: isDark ? Colors.white : Colors.black)),
        ],
      ),
    );
  }
}