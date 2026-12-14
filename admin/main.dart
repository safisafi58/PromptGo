import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, AuthState, AuthException, Session, FileOptions;
import 'package:firebase_database/firebase_database.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as html_parser;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

const options = FirebaseOptions(
  apiKey: 'AIzaSyBbLn0_NN2gghyaZpy2FPBCjUYz8LGUkgc',
  appId: '1:915531372851:android:0d4b4ae112f12390ce4646',
  messagingSenderId: '915531372851',
  projectId: 'romptgo',
  databaseURL: 'https://romptgo-default-rtdb.firebaseio.com',
  storageBucket: 'romptgo.firebasestorage.app',
);
const supabaseUrl = 'https://evaammherpizsntcbzbf.supabase.co';
const supabasePublishableKey = 'sb_publishable_ZYPPNKKdKoi2-_gMiIl-cw_nJ87SQCZ';
const adminEmail = 'noorrahmansayede07@gmail.com';

const creatorSocialPlatforms = <String>['facebook', 'instagram', 'telegram', 'tiktok', 'youtube', 'x', 'linkedin', 'website'];

const promptCategories = <String>[
  'Video Prompt', 'Kids', 'DP Maker', 'Game', 'Cinematic', 'Anime & Cartoon',
  'Drawing and sketch', 'Photo Editing', 'Logo Design', 'Products',
];

Future<List<String>> loadPromptCategoryNames() async {
  final names = <String>{...promptCategories};
  try {
    final snapshot = await FirebaseDatabase.instance.ref('categories').get();
    if (snapshot.value is Map) {
      for (final value in (snapshot.value as Map).values) {
        if (value is Map) {
          final name = (value['name'] ?? '').toString().trim();
          if (name.isNotEmpty) names.add(name);
        }
      }
    }
  } catch (_) {}
  return names.toList()..sort();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: options);
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  runApp(const PromptGoAdmin());
}


ThemeData adminPromptGoTheme({required bool dark}) {
  final base = ColorScheme.fromSeed(
    seedColor: dark ? const Color(0xffa78bfa) : const Color(0xff7654df),
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    tertiary: const Color(0xff00d4ff),
    surface: dark ? const Color(0xff15182b) : const Color(0xfffbfaff),
  );
  final glass = dark ? const Color(0xff252943).withValues(alpha: .76) : Colors.white.withValues(alpha: .84);
  final edge = dark ? const Color(0xff9b8cff).withValues(alpha: .25) : const Color(0xff8068df).withValues(alpha: .16);
  final radius = BorderRadius.circular(20);
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: dark ? const Color(0xff090b18) : const Color(0xfff2f1fb),
    cardColor: glass,
    cardTheme: CardThemeData(
      color: glass,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: edge)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: base.onSurface),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: glass,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: edge)),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: edge)),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: base.primary, width: 1.6)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: base.primary,
      foregroundColor: base.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    chipTheme: ChipThemeData(shape: const StadiumBorder(), side: BorderSide(color: edge), backgroundColor: glass, selectedColor: base.primaryContainer),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: base.tertiary),
    dividerTheme: DividerThemeData(color: edge, thickness: 1),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: ZoomPageTransitionsBuilder(),
      TargetPlatform.linux: ZoomPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    }),
  );
}

class PromptGoAdmin extends StatelessWidget {
  const PromptGoAdmin({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PromptGo Admin',
    debugShowCheckedModeBanner: false,
    themeMode: ThemeMode.system,
    theme: adminPromptGoTheme(dark: false),
    darkTheme: adminPromptGoTheme(dark: true),
    home: const AdminSplash(),
  );
}

class AdminSplash extends StatefulWidget {
  const AdminSplash({super.key});
  @override
  State<AdminSplash> createState() => _AdminSplashState();
}
class _AdminSplashState extends State<AdminSplash> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync:this,duration:const Duration(milliseconds:1500))..forward();
  late final Animation<double> scale = CurvedAnimation(parent:controller,curve:Curves.elasticOut);
  late final Animation<double> fade = CurvedAnimation(parent:controller,curve:Curves.easeIn);
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AdminGate()));
    });
  }
  @override
  void dispose(){controller.dispose();super.dispose();}
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: FadeTransition(opacity:fade,child:ScaleTransition(scale:scale,child:Column(mainAxisSize:MainAxisSize.min,children:[
    Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(shape:BoxShape.circle,color:Theme.of(context).colorScheme.primaryContainer,boxShadow:[BoxShadow(color:Theme.of(context).colorScheme.primary.withValues(alpha:.25),blurRadius:30,spreadRadius:4)]),child:Icon(Icons.auto_awesome_rounded,size:76,color:Theme.of(context).colorScheme.primary)),
    const SizedBox(height:18),
    const Text('PromptGo Admin',style:TextStyle(fontSize:28,fontWeight:FontWeight.w900)),
    const SizedBox(height:22),const SizedBox(width:26,height:26,child:CircularProgressIndicator(strokeWidth:2.5)),
  ])))));
}

class AdminGate extends StatelessWidget {
  const AdminGate({super.key});

  Future<Map<String, dynamic>> _checkAccess(Session session) async {
    final response = await Supabase.instance.client.functions.invoke(
      'promptgo-admin',
      body: {'action': 'check_access'},
      headers: {'Authorization': 'Bearer ${session.accessToken}'},
    );
    final data = response.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {'ok': false, 'error': 'Unexpected access response.'};
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: Supabase.instance.client.auth.onAuthStateChange,
    builder: (context, snapshot) {
      final session = snapshot.data?.session ?? Supabase.instance.client.auth.currentSession;
      if (session == null) return const AdminLoginPage();
      return FutureBuilder<Map<String, dynamic>>(
        future: _checkAccess(session),
        builder: (context, access) {
          if (access.connectionState != ConnectionState.done) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (access.hasError || access.data?['ok'] != true) {
            return AdminAccessDenied(message: (access.data?['error'] ?? access.error ?? 'This account has no admin access.').toString());
          }
          return AdminHome(isOwner: access.data?['role'] == 'owner', initialNotifications: (access.data?['notifications'] as List? ?? const []));
        },
      );
    },
  );
}

class AdminAccessDenied extends StatelessWidget {
  final String message;
  const AdminAccessDenied({super.key, required this.message});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.gpp_bad_outlined, size: 64, color: Colors.redAccent),
        const SizedBox(height: 16),
        const Text('Access denied', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => Supabase.instance.client.auth.signOut(),
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
      ]),
    )),
  );
}

class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key});
  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}
class _AdminLoginPageState extends State<AdminLoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false, hidePassword = true;
  String? error;
  @override
  void dispose() { email.dispose(); password.dispose(); super.dispose(); }

  String readableError(AuthException e) {
    final message = e.message.toLowerCase();
    if (message.contains('invalid login credentials')) return 'Email or password is incorrect.';
    if (message.contains('already registered')) return 'This email already has an account. Sign in instead.';
    if (message.contains('password') && message.contains('least')) return 'Password must be at least 6 characters.';
    if (message.contains('email')) return 'Please check the email address and confirmation status.';
    if (message.contains('rate limit')) return 'Too many attempts. Please try again later.';
    return e.message;
  }

  Future<void> submit() async {
    final enteredEmail = email.text.trim().toLowerCase();
    if (enteredEmail.isEmpty || !enteredEmail.contains('@')) {
      setState(() => error = 'Enter a valid email address.');
      return;
    }
    if (password.text.isEmpty) {
      setState(() => error = 'Enter your password.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      await Supabase.instance.client.auth.signInWithPassword(email: enteredEmail, password: password.text);
    } on AuthException catch (e) {
      if (mounted) setState(() => error = readableError(e));
    } catch (e) {
      if (mounted) setState(() => error = 'Sign-in failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resetPassword() async {
    final enteredEmail = email.text.trim().toLowerCase();
    if (enteredEmail.isEmpty || !enteredEmail.contains('@')) {
      setState(() => error = 'Enter your admin email first.');
      return;
    }
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(enteredEmail);
      if (mounted) setState(() => error = 'Password reset email sent. Check your inbox.');
    } on AuthException catch (e) {
      if (mounted) setState(() => error = readableError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.admin_panel_settings_rounded, size: 68, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 18),
          const Text('Admin Sign In', textAlign: TextAlign.center, style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('Sign in to manage your prompt library.', textAlign: TextAlign.center),
          const SizedBox(height: 28),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(labelText: 'Admin email address', prefixIcon: Icon(Icons.email_outlined), border: OutlineInputBorder())),
          const SizedBox(height: 14),
          TextField(controller: password, obscureText: hidePassword, decoration: InputDecoration(labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline), border: const OutlineInputBorder(), suffixIcon: IconButton(onPressed: () => setState(() => hidePassword = !hidePassword), icon: Icon(hidePassword ? Icons.visibility : Icons.visibility_off)))),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600))),
          const SizedBox(height: 18),
          FilledButton(onPressed: busy ? null : submit, child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Sign in')),
          TextButton(onPressed: busy ? null : resetPassword, child: const Text('Forgot password?')),
          const SizedBox(height: 8),
          const Text('Secure sign-in powered by Supabase Auth.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
        ],
      )),
    )),
  );
}

class AdminAdsPage extends StatefulWidget {
  const AdminAdsPage({super.key});
  @override
  State<AdminAdsPage> createState() => _AdminAdsPageState();
}
class _AdminAdsPageState extends State<AdminAdsPage> {
  final DatabaseReference adsRef = FirebaseDatabase.instance.ref('appAds');
  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (date == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }
  Future<void> _editAd({String? id, Map<dynamic, dynamic>? old}) async {
    final title = TextEditingController(text: (old?['title'] ?? '').toString());
    final image = TextEditingController(text: (old?['imageUrl'] ?? '').toString());
    final description = TextEditingController(text: (old?['description'] ?? '').toString());
    final buttonText = TextEditingController(text: (old?['buttonText'] ?? 'Open').toString());
    final buttonUrl = TextEditingController(text: (old?['buttonUrl'] ?? '').toString());
    DateTime start = DateTime.fromMillisecondsSinceEpoch(old?['startAt'] is num ? (old!['startAt'] as num).toInt() : DateTime.now().millisecondsSinceEpoch);
    DateTime end = DateTime.fromMillisecondsSinceEpoch(old?['endAt'] is num ? (old!['endAt'] as num).toInt() : DateTime.now().add(const Duration(days: 7)).millisecondsSinceEpoch);
    bool enabled = old?['enabled'] != false;
    bool uploadingImage = false;
    String? error;
    String fmt(DateTime d) => '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}  ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      title: Text(id == null ? 'Create advertisement' : 'Edit advertisement'),
      content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Ad title (optional)', prefixIcon: Icon(Icons.title))),
        const SizedBox(height: 10),
        TextField(controller: image, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Image URL (or choose from gallery)', prefixIcon: Icon(Icons.image_outlined))),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: uploadingImage ? null : () async {
            final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
            if (picked == null) return;
            setDialogState(() => uploadingImage = true);
            try {
              final storagePath = 'ads/${DateTime.now().millisecondsSinceEpoch}.jpg';
              final storage = Supabase.instance.client.storage.from('promptgo-media');
              await storage.uploadBinary(storagePath, await picked.readAsBytes(), fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
              image.text = storage.getPublicUrl(storagePath);
              if (dialogContext.mounted) setDialogState(() {});
            } catch (e) {
              if (dialogContext.mounted) setDialogState(() => error = 'Supabase image upload failed: $e');
            } finally {
              if (dialogContext.mounted) setDialogState(() => uploadingImage = false);
            }
          },
          icon: uploadingImage ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.photo_library_outlined),
          label: Text(uploadingImage ? 'Uploading to Supabase...' : 'Choose image from gallery'),
        ),
        if (image.text.trim().startsWith('http')) ...[
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(image.text.trim(), height: 110, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
        ],
        const SizedBox(height: 10),
        TextField(controller: description, maxLines: 2, decoration: const InputDecoration(labelText: 'Description (optional)')),
        const SizedBox(height: 10),
        TextField(controller: buttonText, decoration: const InputDecoration(labelText: 'Button name *', prefixIcon: Icon(Icons.smart_button_outlined))),
        const SizedBox(height: 10),
        TextField(controller: buttonUrl, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Button link URL *', prefixIcon: Icon(Icons.link))),
        const SizedBox(height: 14),
        ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.schedule), title: const Text('Show from'), subtitle: Text(fmt(start)), trailing: IconButton(icon: const Icon(Icons.edit_calendar), onPressed: () async { final d = await _pickDateTime(start); if (d != null) setDialogState(() => start = d); })),
        ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.event_available), title: const Text('Show until'), subtitle: Text(fmt(end)), trailing: IconButton(icon: const Icon(Icons.edit_calendar), onPressed: () async { final d = await _pickDateTime(end); if (d != null) setDialogState(() => end = d); })),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Advertisement enabled'), value: enabled, onChanged: (v) => setDialogState(() => enabled = v)),
        if (error != null) Align(alignment: Alignment.centerLeft, child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ]))),
      actions: [
        TextButton(onPressed: uploadingImage ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton.icon(onPressed: uploadingImage ? null : () async {
          final imageUri = Uri.tryParse(image.text.trim());
          final linkUri = Uri.tryParse(buttonUrl.text.trim());
          if (imageUri == null || !imageUri.hasScheme || !['http','https'].contains(imageUri.scheme) || linkUri == null || !linkUri.hasScheme || !['http','https'].contains(linkUri.scheme) || buttonText.text.trim().isEmpty) {
            setDialogState(() => error = 'Enter a valid image URL, button name and button link.');
            return;
          }
          if (!end.isAfter(start)) { setDialogState(() => error = 'End time must be after start time.'); return; }
          final data = <String, dynamic>{'title': title.text.trim(), 'imageUrl': image.text.trim(), 'description': description.text.trim(), 'buttonText': buttonText.text.trim(), 'buttonUrl': buttonUrl.text.trim(), 'startAt': start.millisecondsSinceEpoch, 'endAt': end.millisecondsSinceEpoch, 'enabled': enabled, 'updatedAt': ServerValue.timestamp};
          try {
            if (id == null) { data['createdAt'] = ServerValue.timestamp; await adsRef.push().set(data); }
            else { await adsRef.child(id).update(data); }
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(this.context).showSnackBar(const SnackBar(content: Text('Advertisement saved.')));
          } catch (e) { setDialogState(() => error = 'Could not save: $e'); }
        }, icon: const Icon(Icons.save_outlined), label: const Text('Save')),
      ],
    )));
    title.dispose(); image.dispose(); description.dispose(); buttonText.dispose(); buttonUrl.dispose();
  }
  Future<void> _deleteAd(String id) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Delete advertisement?'), content: const Text('This advertisement will be removed from the User app immediately.'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete'))]));
    if (confirm == true) await adsRef.child(id).remove();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Advertisements')),
    floatingActionButton: FloatingActionButton.extended(onPressed: () => _editAd(), icon: const Icon(Icons.add), label: const Text('New ad')),
    body: StreamBuilder<DatabaseEvent>(stream: adsRef.onValue, builder: (context, snapshot) {
      if (snapshot.hasError) return Center(child: Text('Database error: ${snapshot.error}'));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final raw = snapshot.data!.snapshot.value;
      if (raw is! Map || raw.isEmpty) return const Center(child: Text('No advertisements yet. Tap New ad.'));
      final entries = raw.entries.where((e) => e.value is Map).toList();
      return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 90), children: [
        const Padding(padding: EdgeInsets.all(8), child: Text('Ads appear in the User app only while enabled and within their scheduled time.')),
        for (final entry in entries) Builder(builder: (context) {
          final id = entry.key.toString();
          final data = Map<dynamic,dynamic>.from(entry.value as Map);
          final startAt = data['startAt'] is num ? DateTime.fromMillisecondsSinceEpoch((data['startAt'] as num).toInt()) : null;
          final endAt = data['endAt'] is num ? DateTime.fromMillisecondsSinceEpoch((data['endAt'] as num).toInt()) : null;
          final now = DateTime.now();          final active = data['enabled'] == true && startAt != null && endAt != null && !now.isBefore(startAt) && now.isBefore(endAt);
          return Card(child: ListTile(
            leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network((data['imageUrl'] ?? '').toString(), width: 58, height: 58, fit: BoxFit.cover, errorBuilder: (_,__,___) => const SizedBox(width:58,height:58,child: Icon(Icons.image_not_supported)))),
            title: Text((data['title'] ?? 'Advertisement').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${active ? 'LIVE NOW' : data['enabled'] == true ? 'Scheduled / inactive' : 'Disabled'}\n${startAt == null ? '' : startAt.toLocal()} → ${endAt == null ? '' : endAt.toLocal()}', maxLines: 3),
            isThreeLine: true,
            trailing: PopupMenuButton<String>(onSelected: (v) {
              if (v == 'edit') _editAd(id: id, old: data);
              if (v == 'toggle') adsRef.child(id).update({'enabled': data['enabled'] != true});
              if (v == 'delete') _deleteAd(id);
            }, itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: ListTile(dense:true, leading: Icon(Icons.edit), title: Text('Edit'))),
              PopupMenuItem(value: 'toggle', child: ListTile(dense:true, leading: Icon(data['enabled'] == true ? Icons.pause : Icons.play_arrow), title: Text(data['enabled'] == true ? 'Disable' : 'Enable'))),
              const PopupMenuItem(value: 'delete', child: ListTile(dense:true, leading: Icon(Icons.delete_outline), title: Text('Delete'))),
            ]),
          ));
        }),
      ]);
    }),
  );
}

class AdminHome extends StatefulWidget {
  final bool isOwner;
  final List<dynamic> initialNotifications;
  const AdminHome({super.key, this.isOwner = false, this.initialNotifications = const []});
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  bool get isOwner => widget.isOwner;

  late Future<Map<String, dynamic>> _drawerProfileFuture;

  @override
  void initState() {
    super.initState();
    _drawerProfileFuture = AdminApi.call('get_my_profile').then((data) {
      final raw = data['profile'];
      return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _showStartupNotifications());
  }

  Future<void> _showStartupNotifications() async {
    if (!mounted || widget.initialNotifications.isEmpty) return;
    final items = widget.initialNotifications.whereType<Map>().toList();
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('New notifications'),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: items.map((n) => ListTile(
          leading: const Icon(Icons.notifications_active_outlined),
          title: Text((n['title'] ?? '').toString()),
          subtitle: Text((n['message'] ?? '').toString()),
        )).toList(),
      ))),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
    ));
    for (final n in items) {
      try { await AdminApi.call('mark_notification_read', {'id': n['id']}); } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseDatabase.instance.ref('prompts');
    return Scaffold(
      drawer: Drawer(child: SafeArea(child: ListView(padding: EdgeInsets.zero, children: [
        FutureBuilder<Map<String, dynamic>>(
          future: _drawerProfileFuture,
          builder: (context, snapshot) {
            final profile = snapshot.data ?? const <String, dynamic>{};
            final firstName = (profile['first_name'] ?? '').toString().trim();
            final lastName = (profile['last_name'] ?? '').toString().trim();
            final metadata = Supabase.instance.client.auth.currentUser?.userMetadata ?? const <String, dynamic>{};
            final fallbackName = (metadata['full_name'] ?? metadata['name'] ?? '').toString().trim();
            final profileName = [firstName, lastName].where((part) => part.isNotEmpty).join(' ');
            final displayName = profileName.isNotEmpty ? profileName : (fallbackName.isNotEmpty ? fallbackName : 'Admin Profile');
            final profileEmail = (profile['email'] ?? Supabase.instance.client.auth.currentUser?.email ?? 'Admin account').toString();
            final avatarUrl = (profile['avatar_url'] ?? '').toString().trim();
            final isVerified = profile['is_verified'] == true;
            return UserAccountsDrawerHeader(
              margin: EdgeInsets.zero,
              accountName: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(displayName, style: const TextStyle(fontWeight: FontWeight.w900), overflow: TextOverflow.ellipsis)),
                if (isVerified) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.verified, color: Color(0xff1687ff), size: 19)),
              ]),
              accountEmail: Text(profileEmail),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                backgroundImage: avatarUrl.startsWith('http') ? NetworkImage(avatarUrl) : null,
                child: avatarUrl.isEmpty ? const Icon(Icons.admin_panel_settings_rounded, size: 30) : null,
              ),
            );
          },
        ),
        ListTile(leading: const Icon(Icons.person_outline), title: const Text('Admin profile'), subtitle: const Text('Edit your personal details'), onTap: () async { Navigator.pop(context); await Navigator.push(context, MaterialPageRoute(builder: (_) => AdminProfilePage(isOwner: isOwner))); if (!mounted) return; setState(() { _drawerProfileFuture = AdminApi.call('get_my_profile').then((data) { final raw = data['profile']; return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{}; }); }); }),
        ListTile(leading: const Icon(Icons.report_problem_outlined), title: Text(isOwner ? 'Admin reports' : 'Report a problem'), subtitle: Text(isOwner ? 'View reports from secondary admins' : 'Send a report to the primary admin'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => AdminReportsPage(isOwner: isOwner))); }),
        if (isOwner) ListTile(leading: const Icon(Icons.admin_panel_settings_outlined), title: const Text('Manage Admins'), subtitle: const Text('Only the primary admin can add or remove admins'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminAccountsPage())); }),
        ListTile(leading: const Icon(Icons.analytics_outlined), title: const Text('Usage analytics'), subtitle: const Text('Daily active users and prompt copy counts'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const UsageAnalyticsPage())); }),
        ListTile(leading: const Icon(Icons.category_outlined), title: const Text('Manage categories'), subtitle: const Text('Create categories and choose their round images'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminCategoriesPage())); }),
        ListTile(leading: const Icon(Icons.short_text_rounded), title: const Text('Short Prompts'), subtitle: const Text('Manage short title-and-prompt cards'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => AdminShortPromptsPage(isOwner: isOwner))); }),
        if (isOwner) ListTile(leading: const Icon(Icons.campaign_outlined), title: const Text('Advertisements'), subtitle: const Text('Create, schedule, edit or remove ads'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminAdsPage())); }),
        if (isOwner) ListTile(leading: const Icon(Icons.manage_accounts_outlined), title: const Text('App information & creator'), subtitle: const Text('Edit creator details and contacts'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminManagementPage())); }),
        ListTile(leading: const Icon(Icons.telegram), title: const Text('Add Telegram post'), subtitle: const Text('Import image and text from a public channel'), onTap: () { Navigator.pop(context); addTelegramPrompt(context, ref); }),
        if (isOwner) ListTile(leading: const Icon(Icons.system_update_alt), title: const Text('App update'), subtitle: const Text('Publish a required user app update'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminManagementPage(initialTab: 1))); }),
        const ListTile(leading: Icon(Icons.info_outline), title: Text('PromptGo Admin'), subtitle: Text('Version 1.0.0')),
        ListTile(leading: const Icon(Icons.logout), title: const Text('Sign out'), onTap: () { Navigator.pop(context); Supabase.instance.client.auth.signOut(); }),
      ]))),
      appBar: AppBar(
        title: const Text('PromptGo Admin', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          if (isOwner) IconButton(tooltip: 'Advertisements', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminAdsPage())), icon: const Icon(Icons.campaign_outlined)),
          IconButton(tooltip: 'Manage categories', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminCategoriesPage())), icon: const Icon(Icons.category_outlined)),
          IconButton(tooltip: 'Add Telegram post', onPressed: () => addTelegramPrompt(context, ref), icon: const Icon(Icons.telegram)),
          if (isOwner) IconButton(tooltip: 'App settings', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminManagementPage())), icon: const Icon(Icons.settings_suggest_outlined)),
          IconButton(tooltip: 'Sign out', onPressed: () => Supabase.instance.client.auth.signOut(), icon: const Icon(Icons.logout)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => editPrompt(context, ref), icon: const Icon(Icons.add), label: const Text('New prompt')),
      body: StreamBuilder<DatabaseEvent>(
        stream: ref.onValue,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Database error: ${snapshot.error}')));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final raw = snapshot.data!.snapshot.value;
          if (raw is! Map || raw.isEmpty) return const Center(child: Text('No prompts yet. Tap New prompt to add one.'));

          final grouped = <String, List<Map<String, dynamic>>>{};
          for (final entry in raw.entries) {
            if (entry.value is! Map) continue;
            final data = Map<dynamic, dynamic>.from(entry.value as Map);
            final category = (data['category'] ?? 'Video Prompt').toString();
            grouped.putIfAbsent(category, () => <Map<String, dynamic>>[]).add({
              'id': entry.key.toString(),
              'data': data,
              'title': (data['title'] ?? 'Untitled').toString(),
              'imageUrl': (data['imageUrl'] ?? '').toString(),
              'content': (data['content'] ?? '').toString(),
              'isTrending': data['isTrending'] == true,
            });
          }
          if (grouped.isEmpty) return const Center(child: Text('No prompts yet. Tap New prompt to add one.'));
          for (final posts in grouped.values) {
            posts.sort((a, b) => a['title'].toString().toLowerCase().compareTo(b['title'].toString().toLowerCase()));
          }
          final categories = <String>[
            ...promptCategories.where(grouped.containsKey),
            ...grouped.keys.where((category) => !promptCategories.contains(category)).toList()..sort(),
          ];

          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 100),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text(
                  '${grouped.values.fold<int>(0, (total, posts) => total + posts.length)} posts • ${categories.length} categories',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w700),
                ),
              ),
              for (final category in categories)
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                      child: Icon(Icons.category_outlined, color: Theme.of(context).colorScheme.primary),
                    ),
                    title: Text(category, style: const TextStyle(fontWeight: FontWeight.w900)),
                    subtitle: Text('${grouped[category]!.length} posts'),
                    children: [
                      const Divider(height: 1),
                      for (final post in grouped[category]!)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                          leading: post['imageUrl'].toString().isEmpty
                              ? const CircleAvatar(child: Icon(Icons.image_outlined))
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(9),
                                  child: Image.network(
                                    post['imageUrl'].toString(),
                                    width: 54,
                                    height: 54,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const CircleAvatar(child: Icon(Icons.broken_image_outlined)),
                                  ),
                                ),
                          title: Text(
                            post['title'].toString(),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${post['isTrending'] == true ? 'TRENDING • ' : ''}${post['content']}'
                            '${isOwner && ((post['data'] as Map)['createdByEmail'] ?? '').toString().isNotEmpty ? '\nPosted by: ${(post['data'] as Map)['createdByName'] ?? (post['data'] as Map)['createdByEmail']}' : ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: (isOwner || ((post['data'] as Map)['createdByUid'] ?? '') == (Supabase.instance.client.auth.currentUser?.id ?? '')) ? PopupMenuButton<String>(
                            tooltip: 'Manage post',
                            onSelected: (value) {
                              final id = post['id'].toString();
                              final data = post['data'] as Map<dynamic, dynamic>;
                              if (value == 'edit') editPrompt(context, ref, id: id, old: data);
                              if (value == 'delete') deletePrompt(context, ref, id, isOwner: isOwner);
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: ListTile(dense: true, leading: Icon(Icons.edit_outlined), title: Text('Edit'))),
                              PopupMenuItem(value: 'delete', child: ListTile(dense: true, leading: Icon(Icons.delete_outline), title: Text('Delete'))),
                            ],
                          ) : null,
                        ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Imports a post from a PUBLIC Telegram channel and saves its photo and caption
/// into the same Firebase fields used by regular prompts. The channel name is
/// deliberately not stored as a display title or shown in the user app.
Future<void> addTelegramPrompt(BuildContext context, DatabaseReference ref) async {
  final link = TextEditingController();
  final title = TextEditingController();
  final categoryOptions = await loadPromptCategoryNames();
  String category = categoryOptions.first;
  bool trending = false;
  bool busy = false;
  final formKey = GlobalKey<FormState>();

  String? parsePostPath(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return null;
    if (uri.host != 't.me' && uri.host != 'www.t.me') return null;
    final parts = uri.pathSegments.where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    final offset = parts.first == 's' ? 1 : 0;
    if (parts.length < offset + 2) return null;
    final channel = parts[offset];
    final postId = parts[offset + 1];
    if (channel.isEmpty || int.tryParse(postId) == null) return null;
    return '$channel/$postId';
  }

  await showDialog<void>(
    context: context,
    barrierDismissible: !busy,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Row(children: [
          Icon(Icons.telegram, color: Color(0xff229ED9)),
          SizedBox(width: 10),
          Expanded(child: Text('Add Telegram post')),
        ]),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Paste a post link from a public Telegram channel. PromptGo will import its photo and caption.', style: TextStyle(height: 1.4)),
                const SizedBox(height: 14),
                TextFormField(
                  controller: link,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'Telegram post link', hintText: 'https://t.me/channel/123', prefixIcon: Icon(Icons.link)),
                  validator: (v) => parsePostPath(v ?? '') == null ? 'Enter a valid public Telegram post link' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(controller: title, decoration: const InputDecoration(labelText: 'Display title', hintText: 'Optional title')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: categoryOptions.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) { if (v != null) setDialogState(() => category = v); },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mark as Trending'),
                  subtitle: const Text('Show this post in the Trending section'),
                  value: trending,
                  onChanged: (v) => setDialogState(() => trending = v),
                ),
                if (busy) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator()),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton.icon(
            onPressed: busy ? null : () async {
              if (!formKey.currentState!.validate()) return;
              setDialogState(() => busy = true);
              try {
                final path = parsePostPath(link.text)!;
                // Request the exact Telegram post, not the channel feed.
                final embedUri = Uri.parse('https://t.me/$path?embed=1&mode=tme');
                final response = await http.get(embedUri, headers: const {
                  'User-Agent': 'Mozilla/5.0 (Linux; Android 10) AppleWebKit/537.36 Chrome/120.0 Mobile Safari/537.36',
                }).timeout(const Duration(seconds: 20));
                if (response.statusCode != 200) {
                  throw Exception('Telegram could not open this post. Check that the channel is public.');
                }
                final document = html_parser.parse(response.body);
                final postElement = document.querySelector('.tgme_widget_message_wrap[data-post="$path"]')
                    ?? document.querySelector('.tgme_widget_message');
                if (postElement == null) {
                  throw Exception('The exact Telegram post was not found. Copy the link directly from that photo post.');
                }
                final textElement = postElement.querySelector('.tgme_widget_message_text');
                final caption = (textElement?.text ?? '').trim();
                final photoElement = postElement.querySelector('.tgme_widget_message_photo_wrap');
                final photoStyle = photoElement?.attributes['style'] ?? '';
                final photoMatch = RegExp(r"""url\(['"]?(.*?)['"]?\)""").firstMatch(photoStyle);
                var photoUrl = photoMatch?.group(1) ?? '';
                if (photoUrl.isEmpty) {
                  photoUrl = postElement.querySelector('img.tgme_widget_message_photo')?.attributes['src'] ?? '';
                }
                if (photoUrl.isEmpty) {
                  photoUrl = document.querySelector('meta[property="og:image"]')?.attributes['content'] ?? '';
                }
                if (caption.isEmpty) {
                  throw Exception('No text was found in this Telegram post. Please use a post that contains the prompt text.');
                }
                if (!photoUrl.startsWith('https://')) {
                  throw Exception('No public photo was found in this Telegram post. Please check the link.');
                }
                final data = <String, Object>{
                  'title': title.text.trim().isEmpty ? (caption.split('\n').first.trim().length > 60 ? caption.split('\n').first.trim().substring(0, 60) : caption.split('\n').first.trim()) : title.text.trim(),
                  'category': category,
                  'content': caption,
                  'imageUrl': photoUrl,
                  'sourceType': 'telegram',
                  'telegramUrl': link.text.trim(),
                  'isTrending': trending,
                  'createdAt': ServerValue.timestamp,
                  'updatedAt': ServerValue.timestamp,
                  ...currentAdminAttribution(),
                };
                await ref.push().set(data);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Telegram photo and prompt imported successfully.')));
              } catch (e) {
                if (dialogContext.mounted) {
                  setDialogState(() => busy = false);
                  ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Import failed: $e')));
                }
              }
            },
            icon: const Icon(Icons.download_rounded),
            label: const Text('Import post'),
          ),
        ],
      ),
    ),
  );
  link.dispose();
  title.dispose();
}


class AdminApi {
  static Future<Map<String, dynamic>> call(String action, [Map<String, dynamic>? values]) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) throw Exception('Please sign in again.');
    final response = await Supabase.instance.client.functions.invoke(
      'promptgo-admin',
      body: {'action': action, ...?values},
      headers: {'Authorization': 'Bearer ${session.accessToken}'},
    );
    if (response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);
      if (response.status >= 400 || data['ok'] == false) {
        throw Exception(data['error'] ?? 'Admin request failed.');
      }
      return data;
    }
    throw Exception('Unexpected server response.');
  }
}

class AdminProfilePage extends StatefulWidget {
  final bool isOwner;
  final String? targetUserId;
  final Map<String, dynamic>? initialProfile;
  const AdminProfilePage({super.key, required this.isOwner, this.targetUserId, this.initialProfile});
  @override
  State<AdminProfilePage> createState() => _AdminProfilePageState();
}

class _AdminProfilePageState extends State<AdminProfilePage> {
  final first = TextEditingController();
  final last = TextEditingController();
  final age = TextEditingController();
  final phone = TextEditingController();
  final whatsapp = TextEditingController();
  final email = TextEditingController();
  final avatar = TextEditingController();
  final password = TextEditingController();
  bool loading = true, saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = widget.initialProfile ?? (await AdminApi.call('get_my_profile'))['profile'] as Map;
      first.text = (profile['first_name'] ?? '').toString();
      last.text = (profile['last_name'] ?? '').toString();
      age.text = (profile['age'] ?? '').toString();
      phone.text = (profile['phone'] ?? '').toString();
      whatsapp.text = (profile['whatsapp'] ?? '').toString();
      email.text = (profile['email'] ?? Supabase.instance.client.auth.currentUser?.email ?? '').toString();
      avatar.text = (profile['avatar_url'] ?? '').toString();
      if (mounted) setState(() => loading = false);
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });    }
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1000);
    if (picked == null) return;
    setState(() => saving = true);
    try {
      final path = 'admin-profiles/${widget.targetUserId ?? Supabase.instance.client.auth.currentUser!.id}/${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storage = Supabase.instance.client.storage.from('promptgo-media');
      await storage.uploadBinary(path, await picked.readAsBytes(), fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
      avatar.text = storage.getPublicUrl(path);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Photo upload failed: $e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      final values = <String, dynamic>{
        'first_name': first.text.trim(), 'last_name': last.text.trim(),
        'email': email.text.trim(), 'avatar_url': avatar.text.trim(),
        if (widget.isOwner) ...{
          if (password.text.trim().isNotEmpty) 'password': password.text.trim(),
          'age': age.text.trim().isEmpty ? null : int.tryParse(age.text.trim()), 'phone': phone.text.trim(), 'whatsapp': whatsapp.text.trim(),
        },
        if (widget.targetUserId != null) 'target_user_id': widget.targetUserId,
      };
      await AdminApi.call('update_profile', values);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved successfully.')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save profile: $e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    first.dispose(); last.dispose(); age.dispose(); phone.dispose(); whatsapp.dispose(); email.dispose(); avatar.dispose(); password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Admin profile')),
    body: loading ? const Center(child: CircularProgressIndicator()) : error != null
      ? Center(child: Text(error!))
      : ListView(padding: const EdgeInsets.all(18), children: [
        Center(child: Column(children: [
          CircleAvatar(radius: 48, backgroundImage: avatar.text.startsWith('http') ? NetworkImage(avatar.text) : null,
            child: avatar.text.isEmpty ? const Icon(Icons.person, size: 44) : null),
          TextButton.icon(onPressed: saving ? null : _pickPhoto, icon: const Icon(Icons.photo_camera_outlined), label: const Text('Change profile photo')),
        ])),
        TextField(controller: first, decoration: const InputDecoration(labelText: 'First name')),
        const SizedBox(height: 10),
        TextField(controller: last, decoration: const InputDecoration(labelText: 'Last name')),
        const SizedBox(height: 10),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email address')),
        if (widget.isOwner) ...[
          const SizedBox(height: 10),
          TextField(controller: age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age')),
          const SizedBox(height: 10),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number')),
          const SizedBox(height: 10),
          TextField(controller: whatsapp, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp number')),
          const SizedBox(height: 10),
          TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Set new password (optional; leave blank to keep current)')),
        ],
        const SizedBox(height: 22),
        FilledButton.icon(onPressed: saving ? null : _save, icon: const Icon(Icons.save_outlined),
          label: Text(saving ? 'Saving...' : 'Save profile')),
      ]),
  );
}

class AdminReportsPage extends StatefulWidget {
  final bool isOwner;
  const AdminReportsPage({super.key, required this.isOwner});
  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  final subject = TextEditingController();
  final message = TextEditingController();
  bool busy = false, loading = true;
  String? error;
  List<Map<String, dynamic>> reports = [];

  @override
  void initState() {
    super.initState();
    if (widget.isOwner) _load();
    else loading = false;
  }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final data = await AdminApi.call('list_reports');
      reports = (data['reports'] as List? ?? []).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
    } catch (e) { error = e.toString(); }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _submit() async {
    setState(() => busy = true);
    try {
      final result = await AdminApi.call('submit_report', {'subject': subject.text.trim(), 'message': message.text.trim()});
      if (mounted) {
        subject.clear(); message.clear();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((result['message'] ?? 'Report submitted.').toString())));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Report failed: $e')));
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> _status(Map<String,dynamic> report, String status) async {
    await AdminApi.call('update_report_status', {'id': report['id'], 'status': status});
    await _load();
  }

  Future<void> _deleteReport(Map<String,dynamic> report) async {
    if (!widget.isOwner) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete report?'),
        content: const Text('This report will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await AdminApi.call('delete_report', {'id': report['id']});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report deleted.')));
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete report: $e')));
    }
  }

  @override
  void dispose() { subject.dispose(); message.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (!widget.isOwner) return Scaffold(
      appBar: AppBar(title: const Text('Report a problem')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        const Text('Send a report directly to the primary admin. You can describe a problem or request help.'),
        const SizedBox(height: 14),
        TextField(controller: subject, decoration: const InputDecoration(labelText: 'Subject')),
        const SizedBox(height: 12),
        TextField(controller: message, minLines: 5, maxLines: 10, decoration: const InputDecoration(labelText: 'Describe the problem')),
        const SizedBox(height: 18),
        FilledButton.icon(onPressed: busy ? null : _submit,
          icon: const Icon(Icons.send_outlined), label: Text(busy ? 'Sending...' : 'Send report')),
      ]),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Admin reports'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
      body: loading ? const Center(child: CircularProgressIndicator()) : error != null
        ? Center(child: Text(error!))
        : reports.isEmpty ? const Center(child: Text('No reports received yet.'))
        : ListView.builder(padding: const EdgeInsets.all(12), itemCount: reports.length, itemBuilder: (context, index) {
          final r = reports[index];
          return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((r['subject'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            Text((r['sender_email'] ?? '').toString(), style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Text((r['message'] ?? '').toString()),
            const SizedBox(height: 10),
            Row(children: [
              Text('Status: ${r['status']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              PopupMenuButton<String>(onSelected: (v) {
                if (v == 'delete') { _deleteReport(r); } else { _status(r, v); }
              }, itemBuilder: (_) => const [
                PopupMenuItem(value: 'new', child: Text('New')),
                PopupMenuItem(value: 'reviewed', child: Text('Reviewed')),
                PopupMenuItem(value: 'resolved', child: Text('Resolved')),
                PopupMenuDivider(),
                PopupMenuItem(value: 'delete', child: Text('Delete report')),
              ]),
            ]),
          ])));
        }),
    );
  }
}


class AdminCategoriesPage extends StatefulWidget {
  const AdminCategoriesPage({super.key});
  @override
  State<AdminCategoriesPage> createState() => _AdminCategoriesPageState();
}

class _AdminCategoriesPageState extends State<AdminCategoriesPage> {
  final DatabaseReference _ref = FirebaseDatabase.instance.ref('categories');
  bool _busy = false;

  Future<void> _createCategory() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Create category'),
      content: TextField(controller: controller, autofocus: true, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Category name')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () { final value = controller.text.trim(); if (value.isNotEmpty) Navigator.pop(ctx, value); }, child: const Text('Create')),
      ],
    ));
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    try {
      final existing = await _ref.get();
      if (existing.value is Map) {
        for (final value in (existing.value as Map).values) {
          if (value is Map && (value['name'] ?? '').toString().trim().toLowerCase() == name.trim().toLowerCase()) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This category already exists.')));
            return;
          }
        }
      }
      await _ref.push().set({'name': name.trim(), 'imageUrl': '', 'createdAt': ServerValue.timestamp});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not create category: $e')));
    }
  }

  Future<void> _chooseImage(String name, String? savedId) async {
    final storage = Supabase.instance.client.storage.from('promptgo-media');
    setState(() => _busy = true);
    try {
      final images = <String>[];
      final visited = <String>{};
      const extensions = ['.jpg', '.jpeg', '.png', '.webp', '.gif'];
      Future<void> scanFolder(String folder) async {
        if (!visited.add(folder)) return;
        final files = await storage.list(folder);
        for (final file in files) {
          final itemPath = folder.isEmpty ? file.name : '$folder/${file.name}';
          final lower = file.name.toLowerCase();
          if (file.id == null) {
            await scanFolder(itemPath);
          } else if (extensions.any((ext) => lower.endsWith(ext))) {
            images.add(itemPath);
          }
        }
      }
      await scanFolder('');
      images.sort((a, b) => b.compareTo(a));
      if (!mounted) return;
      if (images.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No previously uploaded images found.')));
        return;
      }
      final selected = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Choose an uploaded image'),
          content: SizedBox(
            width: double.maxFinite,
            height: 420,
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8,
              ),
              itemCount: images.length,
              itemBuilder: (context, index) {
                final path = images[index];
                final url = storage.getPublicUrl(path);
                return InkWell(
                  onTap: () => Navigator.pop(dialogContext, path),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(url, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(
                        color: Colors.black12,
                        child: Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          ],
        ),
      );
      if (selected == null) return;
      final url = storage.getPublicUrl(selected);
      var id = savedId ?? '';
      if (id.isEmpty) {
        final snapshot = await _ref.get();
        if (snapshot.value is Map) {
          for (final entry in (snapshot.value as Map).entries) {
            if (entry.value is Map && (entry.value['name'] ?? '').toString() == name) {
              id = entry.key.toString();
              break;
            }
          }
        }
      }
      if (id.isEmpty) {
        await _ref.push().set({'name': name, 'imageUrl': url, 'createdAt': ServerValue.timestamp});
      } else {
        await _ref.child(id).update({'name': name, 'imageUrl': url, 'updatedAt': ServerValue.timestamp});
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved existing image for $name.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load uploaded images: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Manage categories')),
    floatingActionButton: FloatingActionButton.extended(onPressed: _busy ? null : _createCategory, icon: const Icon(Icons.add), label: const Text('New category')),
    body: StreamBuilder<DatabaseEvent>(stream: _ref.onValue, builder: (context, snapshot) {
      final saved = <String, Map<String, dynamic>>{};
      final raw = snapshot.data?.snapshot.value;
      if (raw is Map) {
        for (final entry in raw.entries) {
          if (entry.value is! Map) continue;
          final data = Map<String, dynamic>.from(entry.value as Map);
          final name = (data['name'] ?? '').toString().trim();
          if (name.isNotEmpty) saved[name] = {'id': entry.key.toString(), ...data};
        }
      }
      final names = <String>{...promptCategories, ...saved.keys}.toList()..sort();
      return ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 100), children: [
        const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('Choose a photo for each category. Only categories that contain prompts are shown in the User app.', style: TextStyle(height: 1.4))),
        if (snapshot.hasError) Text('Could not load categories: ${snapshot.error}'),
        for (final name in names)
          Card(child: ListTile(
            leading: CircleAvatar(
              radius: 27,
              backgroundImage: ((saved[name]?['imageUrl'] ?? '').toString().startsWith('http')) ? NetworkImage(saved[name]!['imageUrl'].toString()) : null,
              child: ((saved[name]?['imageUrl'] ?? '').toString().isEmpty) ? const Icon(Icons.category_outlined) : null,
            ),
            title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(((saved[name]?['imageUrl'] ?? '').toString().isEmpty) ? 'No category image selected' : 'Category image saved'),
            trailing: IconButton(tooltip: 'Choose category image', onPressed: _busy ? null : () => _chooseImage(name, saved[name]?['id']?.toString()), icon: const Icon(Icons.photo_library_outlined)),
          )),
      ]);
    }),
  );
}

Map<String, Object> currentAdminAttribution() {
  final user = Supabase.instance.client.auth.currentUser;
  final email = user?.email ?? '';
  final meta = user?.userMetadata ?? const <String, dynamic>{};
  final name = (meta['full_name'] ?? meta['name'] ?? email.split('@').first).toString();
  return {'createdByUid': user?.id ?? '', 'createdByEmail': email, 'createdByName': name};
}

Future<void> editPrompt(BuildContext context, DatabaseReference ref, {String? id, Map<dynamic, dynamic>? old}) async {
  final title = TextEditingController(text: (old?['title'] ?? '').toString());
  final content = TextEditingController(text: (old?['content'] ?? '').toString());
  final imageUrl = TextEditingController(text: (old?['imageUrl'] ?? '').toString());
  final categoryOptions = await loadPromptCategoryNames();
  String category = categoryOptions.contains(old?['category']) ? old!['category'].toString() : categoryOptions.first;
  bool trending = old?['isTrending'] == true;
  bool uploadingImage = false;
  final formKey = GlobalKey<FormState>();
  await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialogState) => AlertDialog(
    title: Text(id == null ? 'Create prompt' : 'Edit prompt'),
    content: SizedBox(width: 440, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: title, decoration: const InputDecoration(labelText: 'Title'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter a title' : null),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: category,
        decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
        items: categoryOptions.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
        onChanged: (v) { if (v != null) setDialogState(() => category = v); },
      ),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Mark as Trending'), value: trending, onChanged: (v) => setDialogState(() => trending = v)),
      TextFormField(controller: imageUrl, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Image URL (optional)', prefixIcon: Icon(Icons.link), border: OutlineInputBorder()), validator: (v) { final value = (v ?? '').trim(); if (value.isEmpty) return null; final uri = Uri.tryParse(value); return uri == null || !uri.hasScheme || !(uri.scheme == 'https' || uri.scheme == 'http') || uri.host.isEmpty ? 'Enter a valid image URL' : null; }),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: uploadingImage ? null : () async {
          final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
          if (picked == null) return;
          setDialogState(() => uploadingImage = true);
          try {
            final storagePath = 'prompts/${DateTime.now().millisecondsSinceEpoch}.jpg';
            final storage = Supabase.instance.client.storage.from('promptgo-media');
            await storage.uploadBinary(storagePath, await picked.readAsBytes(), fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
            imageUrl.text = storage.getPublicUrl(storagePath);
            if (dialogContext.mounted) setDialogState(() {});
          } catch (e) {
            if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Image upload failed: $e')));
          } finally {
            if (dialogContext.mounted) setDialogState(() => uploadingImage = false);
          }
        },
        icon: uploadingImage ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.photo_library_outlined),
        label: Text(uploadingImage ? 'Uploading image...' : 'Choose image from gallery (optional)'),
      ),
      if (imageUrl.text.trim().startsWith('http')) ...[
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(imageUrl.text.trim(), height: 130, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
      ],
      const SizedBox(height: 12),
      TextFormField(controller: content, minLines: 4, maxLines: 8, decoration: const InputDecoration(labelText: 'Prompt text'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter prompt text' : null),
    ])))),
    actions: [
      TextButton(onPressed: uploadingImage ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
      FilledButton(onPressed: uploadingImage ? null : () async {
        if (!formKey.currentState!.validate()) return;
        final data = <String, Object>{
          'title': title.text.trim(),
          'category': category,
          'content': content.text.trim(),
          'imageUrl': imageUrl.text.trim(),
          'isTrending': trending,
          'createdAt': old?['createdAt'] ?? ServerValue.timestamp,
          'updatedAt': ServerValue.timestamp,
          if (id == null) ...currentAdminAttribution(),
        };
        try {
          if (id == null) { await ref.push().set(data); } else { await ref.child(id).update(data); }
          if (dialogContext.mounted) Navigator.pop(dialogContext);
        } catch (e) {
          if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Save failed: $e')));
        }
      }, child: const Text('Save')),
    ],
  )));
  title.dispose();
  content.dispose();
  imageUrl.dispose();
}

Future<void> deletePrompt(BuildContext context, DatabaseReference ref, String id, {required bool isOwner}) async {
  if (!isOwner) {
    final snapshot = await ref.child(id).get();
    final data = snapshot.value;
    final ownerUid = data is Map ? (data['createdByUid'] ?? '').toString() : '';
    final currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';
    if (ownerUid.isEmpty || ownerUid != currentUid) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You can delete only prompts created by your account.')));
      return;
    }
  }
  final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
    title: const Text('Delete prompt?'),
    content: const Text('This prompt will be permanently removed.'),
    actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
    ],
  ));
  if (confirmed == true) await ref.child(id).remove();
}



class AdminShortPromptsPage extends StatelessWidget {
 final bool isOwner;
 const AdminShortPromptsPage({super.key, this.isOwner = false});
 Future<void> _edit(BuildContext context, DatabaseReference ref, {String? id, Map<dynamic,dynamic>? old}) async {
  final title=TextEditingController(text:(old?['title']??'').toString());
  final content=TextEditingController(text:(old?['content']??'').toString());
  final image=TextEditingController(text:(old?['imageUrl']??'').toString());
  final key=GlobalKey<FormState>();
  bool uploading=false;
  await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
   title:Text(id==null?'New short prompt':'Edit short prompt'),
   content:SizedBox(width:420,child:SingleChildScrollView(child:Form(key:key,child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextFormField(controller:title,decoration:const InputDecoration(labelText:'Title'),validator:(v)=>v==null||v.trim().isEmpty?'Enter a title':null),
    const SizedBox(height:12),
    TextFormField(controller:content,minLines:3,maxLines:7,decoration:const InputDecoration(labelText:'Short prompt'),validator:(v)=>v==null||v.trim().isEmpty?'Enter the short prompt':null),
    const SizedBox(height:12),
    TextFormField(controller:image,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'Image URL (optional)')),
    const SizedBox(height:8),
    OutlinedButton.icon(
     onPressed:uploading?null:() async {
      final picked=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:82,maxWidth:1400);
      if(picked==null)return;
      setDialog(()=>uploading=true);
      try {
       final storagePath='shortPrompts/${DateTime.now().millisecondsSinceEpoch}.jpg';
       final storage=Supabase.instance.client.storage.from('promptgo-media');
       await storage.uploadBinary(storagePath, await picked.readAsBytes(), fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
       image.text=storage.getPublicUrl(storagePath);
      } catch(e) {
       if(ctx.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Image upload failed: $e')));
      } finally { if(ctx.mounted)setDialog(()=>uploading=false); }
     },
     icon:uploading?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.image_outlined),
     label:Text(uploading?'Uploading image...':'Choose image (optional)'),
    ),
    if(image.text.trim().startsWith('http')) ...[
     const SizedBox(height:8),
     ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.network(image.text.trim(),height:110,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink())),
    ],
   ])))),
   actions:[
    TextButton(onPressed:uploading?null:()=>Navigator.pop(ctx),child:const Text('Cancel')),
    FilledButton(onPressed:uploading?null:() async {
     if(!key.currentState!.validate()) return;
     final data=<String,Object>{'title':title.text.trim(),'content':content.text.trim(),'createdAt':old?['createdAt']??ServerValue.timestamp,'updatedAt':ServerValue.timestamp};
     if(image.text.trim().isNotEmpty)data['imageUrl']=image.text.trim();
     if(id==null)data.addAll(currentAdminAttribution());
     try { if(id==null){await ref.push().set(data);}else{await ref.child(id).update(data);} if(ctx.mounted)Navigator.pop(ctx); }
     catch(e){if(ctx.mounted)ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text('Save failed: $e')));}
    },child:const Text('Save')),
   ],
  )));
  title.dispose();content.dispose();image.dispose();
 }
 Future<void> _delete(BuildContext context,DatabaseReference ref,String id) async {
  if (!isOwner) {
   final snapshot = await ref.child(id).get();
   final data = snapshot.value;
   final ownerUid = data is Map ? (data['createdByUid'] ?? '').toString() : '';
   final currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';
   if (ownerUid.isEmpty || ownerUid != currentUid) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You can delete only short prompts created by your account.')));
    return;
   }
  }
  final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Delete short prompt?'),content:const Text('This short prompt will be removed from the User app.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
  if(yes==true)await ref.child(id).remove();
 }

 @override Widget build(BuildContext context){
  final ref=FirebaseDatabase.instance.ref('shortPrompts');
  return Scaffold(appBar:AppBar(title:const Text('Short Prompts')),floatingActionButton:FloatingActionButton.extended(onPressed:()=>_edit(context,ref),icon:const Icon(Icons.add),label:const Text('New short prompt')),
   body:StreamBuilder<DatabaseEvent>(stream:ref.onValue,builder:(context,snap){
    if(snap.hasError)return Center(child:Text('Database error: ${snap.error}'));
    if(!snap.hasData)return const Center(child:CircularProgressIndicator());
    final raw=snap.data!.snapshot.value;
    if(raw is! Map||raw.isEmpty)return const Center(child:Text('No short prompts yet. Tap New short prompt.'));
    final entries=raw.entries.where((e)=>e.value is Map).toList();
    return ListView.builder(padding:const EdgeInsets.fromLTRB(14,12,14,90),itemCount:entries.length,itemBuilder:(context,i){
     final e=entries[i];final id=e.key.toString();final d=Map<dynamic,dynamic>.from(e.value as Map);
     return Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.short_text_rounded)),title:Text((d['title']??'Untitled').toString(),style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text('${(d['content']??'').toString()}${isOwner && (d['createdByEmail']??'').toString().isNotEmpty ? '\nPosted by: ${d['createdByName'] ?? d['createdByEmail']}' : ''}',maxLines:3,overflow:TextOverflow.ellipsis),
      trailing:(isOwner || (d['createdByUid'] ?? '') == (Supabase.instance.client.auth.currentUser?.id ?? '')) ? PopupMenuButton<String>(onSelected:(v){if(v=='edit')_edit(context,ref,id:id,old:d);if(v=='delete')_delete(context,ref,id);},itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Edit')),PopupMenuItem(value:'delete',child:Text('Delete'))]) : null));
    });
   }));
 }
}

class AdminManagementPage extends StatefulWidget {
  final int initialTab;
  const AdminManagementPage({super.key, this.initialTab = 0});
  @override
  State<AdminManagementPage> createState() => _AdminManagementPageState();
}

class _AdminManagementPageState extends State<AdminManagementPage> with SingleTickerProviderStateMixin {
  late final TabController tabs = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
  @override
  void dispose() { tabs.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('App management'), bottom: TabBar(controller: tabs, tabs: const [Tab(icon: Icon(Icons.person_outline), text: 'Creator'), Tab(icon: Icon(Icons.system_update_alt), text: 'App update')])),
    body: TabBarView(controller: tabs, children: const [CreatorManagementTab(), UpdateManagementTab()]),
  );
}

class CreatorManagementTab extends StatelessWidget {
  const CreatorManagementTab({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DatabaseEvent>(
    stream: FirebaseDatabase.instance.ref('appInfo/creator').onValue,
    builder: (context, snap) {
      final raw = snap.data?.snapshot.value;
      final d = raw is Map ? Map<dynamic,dynamic>.from(raw) : <dynamic,dynamic>{};
      return ListView(padding: const EdgeInsets.all(18), children: [
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
          CircleAvatar(radius: 42, backgroundImage: (d['imageUrl'] ?? '').toString().startsWith('http') ? NetworkImage(d['imageUrl'].toString()) : null, child: (d['imageUrl'] ?? '').toString().isEmpty ? const Icon(Icons.person, size: 42) : null),
          const SizedBox(height: 12),
          Text((d['name'] ?? 'Sayed Safi').toString(), style: const TextStyle(fontSize: 22,fontWeight:FontWeight.w900)),
          const SizedBox(height: 8), Text((d['bio'] ?? 'Add creator description').toString(), textAlign: TextAlign.center),
          const SizedBox(height: 8), Text((d['email'] ?? '').toString()), Text((d['whatsapp'] ?? '').toString()),
        ]))),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: () => editCreatorInfo(context,d), icon: const Icon(Icons.edit_outlined), label: const Text('Edit creator information')),
        const Padding(padding: EdgeInsets.only(top: 14), child: Text('These details appear in the User app About and Creator Info screens.')),
      ]);
    },
  );
}

Future<void> editCreatorInfo(BuildContext context, Map<dynamic,dynamic> old) async {
  final name = TextEditingController(text: (old['name'] ?? 'Sayed Safi').toString());
  final bio = TextEditingController(text: (old['bio'] ?? '').toString());
  final image = TextEditingController(text: (old['imageUrl'] ?? '').toString());
  final email = TextEditingController(text: (old['email'] ?? '').toString());
  final whatsapp = TextEditingController(text: (old['whatsapp'] ?? '').toString());  final extra = TextEditingController(text: (old['extraContact'] ?? '').toString());
  final oldSocialRaw = old['socialLinks'];
  final oldSocial = oldSocialRaw is Map ? Map<dynamic, dynamic>.from(oldSocialRaw) : <dynamic, dynamic>{};
  final socialControllers = <String, TextEditingController>{
    for (final key in creatorSocialPlatforms)
      key: TextEditingController(text: oldSocial[key] is Map ? ((oldSocial[key] as Map)['url'] ?? '').toString() : ''),
  };
  final socialEnabled = <String, bool>{
    for (final key in creatorSocialPlatforms)
      key: oldSocial[key] is Map && (oldSocial[key] as Map)['enabled'] == true,
  };
  bool showEmail = old['showEmail'] != false;
  bool showWhatsApp = old['showWhatsApp'] != false;
  final key = GlobalKey<FormState>();
  bool uploading = false;
  await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
    title: const Text('Creator information'),
    content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(key: key, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Creator name'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter a name' : null),
      TextFormField(controller: bio, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'Description / Bio')),
      TextFormField(controller: image, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Profile image URL (or upload below)')),
      OutlinedButton.icon(
        onPressed: uploading ? null : () async {
          final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1200);
          if (picked == null) return;
          setDialog(() => uploading = true);
          try {
            final storagePath = 'creator/profile_${DateTime.now().millisecondsSinceEpoch}.jpg';
            final storage = Supabase.instance.client.storage.from('promptgo-media');
            await storage.uploadBinary(storagePath, await picked.readAsBytes(), fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
            image.text = storage.getPublicUrl(storagePath);
          } catch (e) {
            if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Image upload failed: $e')));
          } finally {
            if (ctx.mounted) setDialog(() => uploading = false);
          }
        },
        icon: uploading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.photo_library_outlined),
        label: Text(uploading ? 'Uploading image...' : 'Choose and upload profile image'),
      ),
      const Divider(height: 28),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show Email button in User app'), value: showEmail, onChanged: (v) => setDialog(() => showEmail = v)),
      TextFormField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email address')),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show WhatsApp button in User app'), value: showWhatsApp, onChanged: (v) => setDialog(() => showWhatsApp = v)),
      TextFormField(controller: whatsapp, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp number')),
      const Divider(height: 28),
      const Align(alignment: Alignment.centerLeft, child: Text('Social media buttons', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17))),
      const SizedBox(height: 8),
      for (final platform in creatorSocialPlatforms)
        Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Column(children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Show ${platform[0].toUpperCase()}${platform.substring(1)} button'),
            value: socialEnabled[platform] ?? false,
            onChanged: (v) => setDialog(() => socialEnabled[platform] = v),
          ),
          TextFormField(
            controller: socialControllers[platform],
            keyboardType: TextInputType.url,
            decoration: InputDecoration(labelText: '${platform[0].toUpperCase()}${platform.substring(1)} URL (https://...)'),
          ),
        ]))),
      const SizedBox(height: 10),
      TextFormField(controller: extra, decoration: const InputDecoration(labelText: 'Other contact details')),
    ])))),
    actions: [
      TextButton(onPressed: uploading ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
      FilledButton(onPressed: uploading ? null : () async {
        if (!key.currentState!.validate()) return;
        try {
          await FirebaseDatabase.instance.ref('appInfo/creator').set({
            'name': name.text.trim(),
            'bio': bio.text.trim(),
            'imageUrl': image.text.trim(),
            'email': email.text.trim(),
            'whatsapp': whatsapp.text.trim(),
            'showEmail': showEmail,
            'showWhatsApp': showWhatsApp,
            'extraContact': extra.text.trim(),
            'socialLinks': {
              for (final platform in creatorSocialPlatforms)
                platform: {
                  'enabled': socialEnabled[platform] == true,
                  'url': socialControllers[platform]!.text.trim(),
                },
            },
            'updatedAt': ServerValue.timestamp,
          });
          if (ctx.mounted) Navigator.pop(ctx);
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Creator information saved.')));
        } catch (e) {
          if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Save failed: $e')));
        }
      }, child: const Text('Save')),
    ],
  )));
  name.dispose();
  bio.dispose();
  image.dispose();
  email.dispose();
  whatsapp.dispose();
  extra.dispose();
  for (final controller in socialControllers.values) {
    controller.dispose();
  }
}

class UpdateManagementTab extends StatelessWidget {
  const UpdateManagementTab({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DatabaseEvent>(
    stream: FirebaseDatabase.instance.ref('appUpdate').onValue,
    builder:(context,snap){
      final raw=snap.data?.snapshot.value;
      final d=raw is Map?Map<dynamic,dynamic>.from(raw):<dynamic,dynamic>{};
      return ListView(padding:const EdgeInsets.all(18),children:[
        Card(child:ListTile(leading:const Icon(Icons.system_update_alt,size:34),title:Text('Version ${d['version']??'1.0.0'}',style:const TextStyle(fontWeight:FontWeight.w900)),subtitle:Text(d['forceUpdate']==true?'Mandatory update is enabled':'No mandatory update is currently active'))),
        const SizedBox(height:14),
        const Text('Publish a new version of the User app. To make it mandatory, enable the switch and provide a direct HTTPS APK link.',style:TextStyle(height:1.5)),
        const SizedBox(height:14),
        FilledButton.icon(onPressed:()=>editAppUpdate(context,d),icon:const Icon(Icons.publish),label:const Text('Configure / publish update')),
      ]);
    },
  );
}

Future<void> editAppUpdate(BuildContext context, Map<dynamic,dynamic> old) async {
  final version=TextEditingController(text:(old['version']??'1.0.1').toString());
  final apk=TextEditingController(text:(old['apkUrl']??'').toString());
  final notes=TextEditingController(text:(old['releaseNotes']??'').toString());
  bool force=old['forceUpdate']==true;
  final key=GlobalKey<FormState>();
  await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
    title:const Text('User app update'),
    content:SizedBox(width:460,child:SingleChildScrollView(child:Form(key:key,child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextFormField(controller:version,decoration:const InputDecoration(labelText:'New app version (e.g. 1.0.2)'),validator:(v){final parts=(v??'').trim().split('.');return parts.length!=3||parts.any((part)=>part.isEmpty||int.tryParse(part)==null)?'Use format 1.0.2':null;}),
      TextFormField(controller:apk,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'Direct APK HTTPS URL'),validator:(v)=>v==null||!v.trim().startsWith('https://')?'Enter an HTTPS APK URL':null),
      TextFormField(controller:notes,minLines:2,maxLines:4,decoration:const InputDecoration(labelText:'Release notes')),
      SwitchListTile(contentPadding:EdgeInsets.zero,value:force,onChanged:(v)=>setDialog(()=>force=v),title:const Text('Force update (block old versions)')),
    ])))),
    actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
      FilledButton(onPressed:() async {
        if(!key.currentState!.validate()) return;
        try {
          await FirebaseDatabase.instance.ref('appUpdate').set({'version':version.text.trim(),'apkUrl':apk.text.trim(),'releaseNotes':notes.text.trim(),'forceUpdate':force,'updatedAt':ServerValue.timestamp});
          if(ctx.mounted) Navigator.pop(ctx);
          if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Update settings published.')));
        } catch(e) { if(ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text('Publish failed: $e'))); }
      },child:const Text('Publish')),
    ],
  )));
  version.dispose();apk.dispose();notes.dispose();
}


class UsageAnalyticsPage extends StatelessWidget {
  const UsageAnalyticsPage({super.key});

  int _copyCount(dynamic value) {
    if (value is Map) {
      final count = value['count'];
      return count is num ? count.toInt() : int.tryParse('$count') ?? 0;
    }
    return 0;
  }

  int _dailyCount(Map<dynamic, dynamic> daily, DateTime from, DateTime to) {
    var total = 0;
    for (var date = DateTime(from.year, from.month, from.day);
        !date.isAfter(DateTime(to.year, to.month, to.day));
        date = date.add(const Duration(days: 1))) {
      final key = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final value = daily[key];
      total += value is Map ? value.length : 0;
    }
    return total;
  }

  Set<String> _uniqueUsers(Map<dynamic, dynamic> daily, DateTime from, DateTime to) {
    final ids = <String>{};
    for (var date = DateTime(from.year, from.month, from.day);
        !date.isAfter(DateTime(to.year, to.month, to.day));
        date = date.add(const Duration(days: 1))) {
      final key = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final value = daily[key];
      if (value is Map) ids.addAll(value.keys.map((e) => e.toString()));
    }
    return ids;
  }

  int _copyTotal(Map<dynamic, dynamic> daily, DateTime from, DateTime to) {
    var total = 0;
    for (var date = DateTime(from.year, from.month, from.day);
        !date.isAfter(DateTime(to.year, to.month, to.day));
        date = date.add(const Duration(days: 1))) {
      final key = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final value = daily[key];
      total += value is num ? value.toInt() : int.tryParse('$value') ?? 0;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Usage analytics')),
    body: StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref('usage').onValue,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Could not load analytics: ${snapshot.error}')));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final raw = snapshot.data!.snapshot.value;
        final usage = raw is Map ? Map<dynamic, dynamic>.from(raw) : <dynamic, dynamic>{};
        final dailyRaw = usage['dailyActive'];
        final daily = dailyRaw is Map ? Map<dynamic, dynamic>.from(dailyRaw) : <dynamic, dynamic>{};
        final copyRaw = usage['dailyCopyCounts'];
        final dailyCopies = copyRaw is Map ? Map<dynamic, dynamic>.from(copyRaw) : <dynamic, dynamic>{};
        final promptRaw = usage['promptCopies'];
        final prompts = promptRaw is Map ? Map<dynamic, dynamic>.from(promptRaw) : <dynamic, dynamic>{};
        final shortRaw = usage['shortPromptCopies'];
        final shortPrompts = shortRaw is Map ? Map<dynamic, dynamic>.from(shortRaw) : <dynamic, dynamic>{};
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final weekStart = today.subtract(Duration(days: today.weekday - 1));
        final monthStart = DateTime(today.year, today.month, 1);
        final todayUsers = _uniqueUsers(daily, today, today).length;
        final weekUsers = _uniqueUsers(daily, weekStart, today).length;
        final monthUsers = _uniqueUsers(daily, monthStart, today).length;
        final allUsers = _uniqueUsers(daily, DateTime(2000), today).length;
        final todayCopies = _copyTotal(dailyCopies, today, today);
        final weekCopies = _copyTotal(dailyCopies, weekStart, today);
        final monthCopies = _copyTotal(dailyCopies, monthStart, today);
        final allCopies = prompts.values.fold<int>(0, (sum, value) => sum + _copyCount(value)) + shortPrompts.values.fold<int>(0, (sum, value) => sum + _copyCount(value));
        final days = daily.entries.toList()..sort((a, b) => b.key.toString().compareTo(a.key.toString()));
        final promptRows = prompts.entries.toList()..sort((a, b) => _copyCount(b.value).compareTo(_copyCount(a.value)));
        final shortRows = shortPrompts.entries.toList()..sort((a, b) => _copyCount(b.value).compareTo(_copyCount(a.value)));
        Widget metric(String title, int value, IconData icon) => Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 25), const SizedBox(height: 7),
            Text('$value', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ));
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Active users (unique app installations)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, childAspectRatio: 1.65, crossAxisSpacing: 8, mainAxisSpacing: 8, children: [
            metric('Today', todayUsers, Icons.today_outlined),
            metric('This week', weekUsers, Icons.date_range_outlined),
            metric('This month', monthUsers, Icons.calendar_month_outlined),
            metric('All time', allUsers, Icons.people_alt_outlined),
          ]),
          const SizedBox(height: 16),
          const Text('Prompt copy counts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, childAspectRatio: 1.65, crossAxisSpacing: 8, mainAxisSpacing: 8, children: [
            metric('Today', todayCopies, Icons.copy_outlined),
            metric('This week', weekCopies, Icons.date_range_outlined),
            metric('This month', monthCopies, Icons.calendar_month_outlined),
            metric('All time', allCopies, Icons.copy_all_outlined),
          ]),
          const SizedBox(height: 16),
          const Text('Daily active users', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          if (days.isEmpty) const Card(child: ListTile(title: Text('No daily usage data yet.'))),
          for (final entry in days.take(14))
            Card(child: ListTile(leading: const Icon(Icons.calendar_today_outlined), title: Text(entry.key.toString()), trailing: Text('${entry.value is Map ? (entry.value as Map).length : 0} users'))),
          const SizedBox(height: 12),
          const Text('Prompt copies by prompt', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          if (promptRows.isEmpty) const Card(child: ListTile(title: Text('No prompt copies recorded yet.'))),
          for (final entry in promptRows)
            Card(child: ListTile(leading: const Icon(Icons.article_outlined), title: Text(entry.value is Map ? (entry.value['title'] ?? 'Prompt').toString() : 'Prompt'), subtitle: const Text('Full prompt'), trailing: Text('${_copyCount(entry.value)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)))),
          const SizedBox(height: 12),
          const Text('Short prompt copies', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          if (shortRows.isEmpty) const Card(child: ListTile(title: Text('No short prompt copies recorded yet.'))),
          for (final entry in shortRows)
            Card(child: ListTile(leading: const Icon(Icons.short_text_rounded), title: Text(entry.value is Map ? (entry.value['title'] ?? 'Short prompt').toString() : 'Short prompt'), subtitle: const Text('Short prompt'), trailing: Text('${_copyCount(entry.value)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)))),
          const SizedBox(height: 12),
          const Text('User counts are anonymous unique installations. Weekly and monthly figures count each installation once in that period.', style: TextStyle(height: 1.4)),
        ]);
      },
    ),
  );
}

class AdminAccountsPage extends StatefulWidget {
  const AdminAccountsPage({super.key});
  @override
  State<AdminAccountsPage> createState() => _AdminAccountsPageState();
}

class _AdminAccountsPageState extends State<AdminAccountsPage> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> admins = [];

  Future<Map<String, dynamic>> _invoke(String action, [Map<String, dynamic>? body]) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) throw Exception('Please sign in again.');
    final response = await Supabase.instance.client.functions.invoke(
      'promptgo-admin',
      body: {'action': action, ...?body},
      headers: {'Authorization': 'Bearer ${session.accessToken}'},
    );
    if (response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);
      if (response.status >= 400 || data['ok'] == false) throw Exception(data['error'] ?? 'Admin request failed.');
      return data;
    }
    throw Exception('Unexpected server response.');
  }

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final result = await _invoke('list_admins');
      final rows = (result['admins'] as List? ?? []);
      if (mounted) setState(() { admins = rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(); loading = false; });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> _addAdmin() async {
    final email = TextEditingController();
    final password = TextEditingController();
    String? dialogError;
    bool creating = false, hidePassword = true, emailVerified = true;
    String? createdEmail, createdPassword;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        title: const Text('Create admin account'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Create the account here. No invitation email will be sent. Give the new admin these login details securely.'),
          const SizedBox(height: 14),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(labelText: 'Admin email', prefixIcon: Icon(Icons.email_outlined))),
          const SizedBox(height: 12),
          TextField(controller: password, obscureText: hidePassword, decoration: InputDecoration(labelText: 'Temporary password (8+ characters)', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(onPressed: () => setDialogState(() => hidePassword = !hidePassword), icon: Icon(hidePassword ? Icons.visibility : Icons.visibility_off)))),
          const SizedBox(height: 8),
          CheckboxListTile(contentPadding: EdgeInsets.zero, value: emailVerified, onChanged: creating ? null : (v) => setDialogState(() => emailVerified = v == true), title: const Text('Mark email as verified'), subtitle: const Text('If disabled, this account cannot sign in until verified.'), controlAffinity: ListTileControlAffinity.leading),
          if (dialogError != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(dialogError!, style: const TextStyle(color: Colors.red))),
        ])),
        actions: [
          TextButton(onPressed: creating ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: creating ? null : () async {
            setDialogState(() { creating = true; dialogError = null; });
            try {
              await _invoke('create_admin', {'email': email.text.trim(), 'password': password.text, 'email_verified': emailVerified});
              createdEmail = email.text.trim();
              createdPassword = password.text;
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              await _refresh();
            } catch (e) {
              setDialogState(() { dialogError = e.toString(); creating = false; });
            }
          }, child: creating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Create account')),
        ],
      )),
    );
    email.dispose(); password.dispose();
    if (createdEmail != null && mounted) {
      await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Admin account created'),
        content: SelectableText('Email: $createdEmail\nPassword: $createdPassword\n\nCopy these details and give them to the new admin. The password is not saved in the admin list.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton.icon(onPressed: () {
            Clipboard.setData(ClipboardData(text: 'Email: $createdEmail\nPassword: $createdPassword'));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Login details copied.')));
          }, icon: const Icon(Icons.copy), label: const Text('Copy login details')),
        ],
      ));
    }
  }

  Future<void> _setAdminFlag(String email, String action, bool enabled) async {
    try {
      await _invoke(action, {'email': email, 'enabled': enabled});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(action == 'set_admin_active' ? (enabled ? 'Admin activated.' : 'Admin deactivated.') : action == 'set_admin_email_verified' ? (enabled ? 'Email marked verified.' : 'Email verification removed.') : (enabled ? 'Blue tick enabled.' : 'Blue tick removed.'))));
      await _refresh();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update admin: $e')));
    }
  }

  Future<void> _removeAdmin(String email) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Delete admin account?'),
      content: Text('Permanently delete the PromptGo Auth account for $email? This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
      ],
    ));
    if (confirm != true) return;
    try {
      await _invoke('remove_admin', {'email': email});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Admin account deleted.')));
      await _refresh();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete admin: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Manage Admins'), actions: [IconButton(onPressed: loading ? null : _refresh, icon: const Icon(Icons.refresh))]),
    floatingActionButton: FloatingActionButton.extended(onPressed: _addAdmin, icon: const Icon(Icons.person_add_alt_1), label: const Text('Add Admin')),
    body: loading ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(error!, textAlign: TextAlign.center), const SizedBox(height: 12), FilledButton(onPressed: _refresh, child: const Text('Retry'))])))
      : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 100), children: [
        const Card(child: ListTile(leading: Icon(Icons.verified_user_outlined), title: Text('Primary admin'), subtitle: Text('noorrahmansayede07@gmail.com • Full control'))),
        if (admins.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No additional admins yet.', textAlign: TextAlign.center)),
        for (final admin in admins)
          Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ListTile(contentPadding: EdgeInsets.zero, leading: CircleAvatar(backgroundImage: (admin['avatar_url'] ?? '').toString().startsWith('http') ? NetworkImage(admin['avatar_url'].toString()) : null, child: (admin['avatar_url'] ?? '').toString().isEmpty ? Icon(admin['is_active'] == true ? Icons.admin_panel_settings_outlined : Icons.person_off_outlined) : null), title: Row(children: [Expanded(child: Text('${admin['first_name'] ?? ''} ${admin['last_name'] ?? ''}'.trim().isEmpty ? (admin['email'] ?? '').toString() : '${admin['first_name'] ?? ''} ${admin['last_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800))), if (admin['is_verified'] == true) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.verified, color: Color(0xff1687ff), size: 19))]), subtitle: Text('${admin['email'] ?? ''} • Created: ${admin['created_at'] ?? '—'}'), trailing: PopupMenuButton<String>(onSelected: (v) { if (v == 'delete') _removeAdmin((admin['email'] ?? '').toString()); if (v == 'profile') Navigator.push(context, MaterialPageRoute(builder: (_) => AdminProfilePage(isOwner: true, targetUserId: admin['user_id'], initialProfile: admin))); }, itemBuilder: (_) => const [PopupMenuItem(value: 'profile', child: Text('Edit profile')), PopupMenuItem(value: 'delete', child: Text('Delete account'))])),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Admin access'), subtitle: Text(admin['is_active'] == true ? 'Active' : 'Deactivated'), value: admin['is_active'] == true, onChanged: (v) => _setAdminFlag((admin['email'] ?? '').toString(), 'set_admin_active', v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Email verified'), subtitle: Text(admin['email_verified'] == true ? 'Verified' : 'Not verified'), value: admin['email_verified'] == true, onChanged: (v) => _setAdminFlag((admin['email'] ?? '').toString(), 'set_admin_email_verified', v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Blue verified tick'), subtitle: Text(admin['is_verified'] == true ? 'Blue tick visible beside name' : 'No blue tick'), value: admin['is_verified'] == true, onChanged: (v) => _setAdminFlag((admin['email'] ?? '').toString(), 'set_admin_blue_tick', v)),
          ]))),
      ]),
  );
}).hasMatch(lower)) {
            images.add(itemPath);
          }
        }
      }
      await scanFolder('');
      images.sort((a, b) => b.compareTo(a));
      if (!mounted) return;
      if (images.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No previously uploaded images found.')));
        return;
      }
      final selected = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Choose an uploaded image'),
          content: SizedBox(
            width: double.maxFinite,
            height: 420,
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8,
              ),
              itemCount: images.length,
              itemBuilder: (context, index) {
                final path = images[index];
                final url = storage.getPublicUrl(path);
                return InkWell(
                  onTap: () => Navigator.pop(dialogContext, path),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(url, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(
                        color: Colors.black12,
                        child: Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          ],
        ),
      );
      if (selected == null) return;
      final url = storage.getPublicUrl(selected);
      var id = savedId ?? '';
      if (id.isEmpty) {
        final snapshot = await _ref.get();
        if (snapshot.value is Map) {
          for (final entry in (snapshot.value as Map).entries) {
            if (entry.value is Map && (entry.value['name'] ?? '').toString() == name) {
              id = entry.key.toString();
              break;
            }
          }
        }
      }
      if (id.isEmpty) {
        await _ref.push().set({'name': name, 'imageUrl': url, 'createdAt': ServerValue.timestamp});
      } else {
        await _ref.child(id).update({'name': name, 'imageUrl': url, 'updatedAt': ServerValue.timestamp});
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved existing image for $name.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load uploaded images: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Manage categories')),
    floatingActionButton: FloatingActionButton.extended(onPressed: _busy ? null : _createCategory, icon: const Icon(Icons.add), label: const Text('New category')),
    body: StreamBuilder<DatabaseEvent>(stream: _ref.onValue, builder: (context, snapshot) {
      final saved = <String, Map<String, dynamic>>{};
      final raw = snapshot.data?.snapshot.value;
      if (raw is Map) {
        for (final entry in raw.entries) {
          if (entry.value is! Map) continue;
          final data = Map<String, dynamic>.from(entry.value as Map);
          final name = (data['name'] ?? '').toString().trim();
          if (name.isNotEmpty) saved[name] = {'id': entry.key.toString(), ...data};
        }
      }
      final names = <String>{...promptCategories, ...saved.keys}.toList()..sort();
      return ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 100), children: [
        const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('Choose a photo for each category. Only categories that contain prompts are shown in the User app.', style: TextStyle(height: 1.4))),
        if (snapshot.hasError) Text('Could not load categories: ${snapshot.error}'),
        for (final name in names)
          Card(child: ListTile(
            leading: CircleAvatar(
              radius: 27,
              backgroundImage: ((saved[name]?['imageUrl'] ?? '').toString().startsWith('http')) ? NetworkImage(saved[name]!['imageUrl'].toString()) : null,
              child: ((saved[name]?['imageUrl'] ?? '').toString().isEmpty) ? const Icon(Icons.category_outlined) : null,
            ),
            title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(((saved[name]?['imageUrl'] ?? '').toString().isEmpty) ? 'No category image selected' : 'Category image saved'),
            trailing: IconButton(tooltip: 'Choose category image', onPressed: _busy ? null : () => _chooseImage(name, saved[name]?['id']?.toString()), icon: const Icon(Icons.photo_library_outlined)),
          )),
      ]);
    }),
  );
}

Map<String, Object> currentAdminAttribution() {
  final user = Supabase.instance.client.auth.currentUser;
  final email = user?.email ?? '';
  final meta = user?.userMetadata ?? const <String, dynamic>{};
  final name = (meta['full_name'] ?? meta['name'] ?? email.split('@').first).toString();
  return {'createdByUid': user?.id ?? '', 'createdByEmail': email, 'createdByName': name};
}

Future<void> editPrompt(BuildContext context, DatabaseReference ref, {String? id, Map<dynamic, dynamic>? old}) async {
  final title = TextEditingController(text: (old?['title'] ?? '').toString());
  final content = TextEditingController(text: (old?['content'] ?? '').toString());
  final imageUrl = TextEditingController(text: (old?['imageUrl'] ?? '').toString());
  final categoryOptions = await loadPromptCategoryNames();
  String category = categoryOptions.contains(old?['category']) ? old!['category'].toString() : categoryOptions.first;
  bool trending = old?['isTrending'] == true;
  bool uploadingImage = false;
  final formKey = GlobalKey<FormState>();
  await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialogState) => AlertDialog(
    title: Text(id == null ? 'Create prompt' : 'Edit prompt'),
    content: SizedBox(width: 440, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: title, decoration: const InputDecoration(labelText: 'Title'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter a title' : null),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: category,
        decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
        items: categoryOptions.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
        onChanged: (v) { if (v != null) setDialogState(() => category = v); },
      ),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Mark as Trending'), value: trending, onChanged: (v) => setDialogState(() => trending = v)),
      TextFormField(controller: imageUrl, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Image URL (optional)', prefixIcon: Icon(Icons.link), border: OutlineInputBorder()), validator: (v) { final value = (v ?? '').trim(); if (value.isEmpty) return null; final uri = Uri.tryParse(value); return uri == null || !uri.hasScheme || !(uri.scheme == 'https' || uri.scheme == 'http') || uri.host.isEmpty ? 'Enter a valid image URL' : null; }),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: uploadingImage ? null : () async {
          final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
          if (picked == null) return;
          setDialogState(() => uploadingImage = true);
          try {
            final storagePath = 'prompts/${DateTime.now().millisecondsSinceEpoch}.jpg';
            final storage = Supabase.instance.client.storage.from('promptgo-media');
            await storage.uploadBinary(storagePath, await picked.readAsBytes(), fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
            imageUrl.text = storage.getPublicUrl(storagePath);
            if (dialogContext.mounted) setDialogState(() {});
          } catch (e) {
            if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Image upload failed: $e')));
          } finally {
            if (dialogContext.mounted) setDialogState(() => uploadingImage = false);
          }
        },
        icon: uploadingImage ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.photo_library_outlined),
        label: Text(uploadingImage ? 'Uploading image...' : 'Choose image from gallery (optional)'),
      ),
      if (imageUrl.text.trim().startsWith('http')) ...[
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(imageUrl.text.trim(), height: 130, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
      ],
      const SizedBox(height: 12),
      TextFormField(controller: content, minLines: 4, maxLines: 8, decoration: const InputDecoration(labelText: 'Prompt text'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter prompt text' : null),
    ])))),
    actions: [
      TextButton(onPressed: uploadingImage ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
      FilledButton(onPressed: uploadingImage ? null : () async {
        if (!formKey.currentState!.validate()) return;
        final data = <String, Object>{
          'title': title.text.trim(),
          'category': category,
          'content': content.text.trim(),
          'imageUrl': imageUrl.text.trim(),
          'isTrending': trending,
          'createdAt': old?['createdAt'] ?? ServerValue.timestamp,
          'updatedAt': ServerValue.timestamp,
          if (id == null) ...currentAdminAttribution(),
        };
        try {
          if (id == null) { await ref.push().set(data); } else { await ref.child(id).update(data); }
          if (dialogContext.mounted) Navigator.pop(dialogContext);
        } catch (e) {
          if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Save failed: $e')));
        }
      }, child: const Text('Save')),
    ],
  )));
  title.dispose();
  content.dispose();
  imageUrl.dispose();
}

Future<void> deletePrompt(BuildContext context, DatabaseReference ref, String id, {required bool isOwner}) async {
  if (!isOwner) {
    final snapshot = await ref.child(id).get();
    final data = snapshot.value;
    final ownerUid = data is Map ? (data['createdByUid'] ?? '').toString() : '';
    final currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';
    if (ownerUid.isEmpty || ownerUid != currentUid) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You can delete only prompts created by your account.')));
      return;
    }
  }
  final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
    title: const Text('Delete prompt?'),
    content: const Text('This prompt will be permanently removed.'),
    actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
    ],
  ));
  if (confirmed == true) await ref.child(id).remove();
}



class AdminShortPromptsPage extends StatelessWidget {
 final bool isOwner;
 const AdminShortPromptsPage({super.key, this.isOwner = false});
 Future<void> _edit(BuildContext context, DatabaseReference ref, {String? id, Map<dynamic,dynamic>? old}) async {
  final title=TextEditingController(text:(old?['title']??'').toString());
  final content=TextEditingController(text:(old?['content']??'').toString());
  final image=TextEditingController(text:(old?['imageUrl']??'').toString());
  final key=GlobalKey<FormState>();
  bool uploading=false;
  await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
   title:Text(id==null?'New short prompt':'Edit short prompt'),
   content:SizedBox(width:420,child:SingleChildScrollView(child:Form(key:key,child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextFormField(controller:title,decoration:const InputDecoration(labelText:'Title'),validator:(v)=>v==null||v.trim().isEmpty?'Enter a title':null),
    const SizedBox(height:12),
    TextFormField(controller:content,minLines:3,maxLines:7,decoration:const InputDecoration(labelText:'Short prompt'),validator:(v)=>v==null||v.trim().isEmpty?'Enter the short prompt':null),
    const SizedBox(height:12),
    TextFormField(controller:image,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'Image URL (optional)')),
    const SizedBox(height:8),
    OutlinedButton.icon(
     onPressed:uploading?null:() async {
      final picked=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:82,maxWidth:1400);
      if(picked==null)return;
      setDialog(()=>uploading=true);
      try {
       final storagePath='shortPrompts/${DateTime.now().millisecondsSinceEpoch}.jpg';
       final storage=Supabase.instance.client.storage.from('promptgo-media');
       await storage.uploadBinary(storagePath, await picked.readAsBytes(), fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
       image.text=storage.getPublicUrl(storagePath);
      } catch(e) {
       if(ctx.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Image upload failed: $e')));
      } finally { if(ctx.mounted)setDialog(()=>uploading=false); }
     },
     icon:uploading?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.image_outlined),
     label:Text(uploading?'Uploading image...':'Choose image (optional)'),
    ),
    if(image.text.trim().startsWith('http')) ...[
     const SizedBox(height:8),
     ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.network(image.text.trim(),height:110,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink())),
    ],
   ])))),
   actions:[
    TextButton(onPressed:uploading?null:()=>Navigator.pop(ctx),child:const Text('Cancel')),
    FilledButton(onPressed:uploading?null:() async {
     if(!key.currentState!.validate()) return;
     final data=<String,Object>{'title':title.text.trim(),'content':content.text.trim(),'createdAt':old?['createdAt']??ServerValue.timestamp,'updatedAt':ServerValue.timestamp};
     if(image.text.trim().isNotEmpty)data['imageUrl']=image.text.trim();
     if(id==null)data.addAll(currentAdminAttribution());
     try { if(id==null){await ref.push().set(data);}else{await ref.child(id).update(data);} if(ctx.mounted)Navigator.pop(ctx); }
     catch(e){if(ctx.mounted)ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text('Save failed: $e')));}
    },child:const Text('Save')),
   ],
  )));
  title.dispose();content.dispose();image.dispose();
 }
 Future<void> _delete(BuildContext context,DatabaseReference ref,String id) async {
  if (!isOwner) {
   final snapshot = await ref.child(id).get();
   final data = snapshot.value;
   final ownerUid = data is Map ? (data['createdByUid'] ?? '').toString() : '';
   final currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';
   if (ownerUid.isEmpty || ownerUid != currentUid) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You can delete only short prompts created by your account.')));
    return;
   }
  }
  final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Delete short prompt?'),content:const Text('This short prompt will be removed from the User app.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
  if(yes==true)await ref.child(id).remove();
 }

 @override Widget build(BuildContext context){
  final ref=FirebaseDatabase.instance.ref('shortPrompts');
  return Scaffold(appBar:AppBar(title:const Text('Short Prompts')),floatingActionButton:FloatingActionButton.extended(onPressed:()=>_edit(context,ref),icon:const Icon(Icons.add),label:const Text('New short prompt')),
   body:StreamBuilder<DatabaseEvent>(stream:ref.onValue,builder:(context,snap){
    if(snap.hasError)return Center(child:Text('Database error: ${snap.error}'));
    if(!snap.hasData)return const Center(child:CircularProgressIndicator());
    final raw=snap.data!.snapshot.value;
    if(raw is! Map||raw.isEmpty)return const Center(child:Text('No short prompts yet. Tap New short prompt.'));
    final entries=raw.entries.where((e)=>e.value is Map).toList();
    return ListView.builder(padding:const EdgeInsets.fromLTRB(14,12,14,90),itemCount:entries.length,itemBuilder:(context,i){
     final e=entries[i];final id=e.key.toString();final d=Map<dynamic,dynamic>.from(e.value as Map);
     return Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.short_text_rounded)),title:Text((d['title']??'Untitled').toString(),style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text('${(d['content']??'').toString()}${isOwner && (d['createdByEmail']??'').toString().isNotEmpty ? '\nPosted by: ${d['createdByName'] ?? d['createdByEmail']}' : ''}',maxLines:3,overflow:TextOverflow.ellipsis),
      trailing:(isOwner || (d['createdByUid'] ?? '') == (Supabase.instance.client.auth.currentUser?.id ?? '')) ? PopupMenuButton<String>(onSelected:(v){if(v=='edit')_edit(context,ref,id:id,old:d);if(v=='delete')_delete(context,ref,id);},itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Edit')),PopupMenuItem(value:'delete',child:Text('Delete'))]) : null));
    });
   }));
 }
}

class AdminManagementPage extends StatefulWidget {
  final int initialTab;
  const AdminManagementPage({super.key, this.initialTab = 0});
  @override
  State<AdminManagementPage> createState() => _AdminManagementPageState();
}

class _AdminManagementPageState extends State<AdminManagementPage> with SingleTickerProviderStateMixin {
  late final TabController tabs = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
  @override
  void dispose() { tabs.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('App management'), bottom: TabBar(controller: tabs, tabs: const [Tab(icon: Icon(Icons.person_outline), text: 'Creator'), Tab(icon: Icon(Icons.system_update_alt), text: 'App update')])),
    body: TabBarView(controller: tabs, children: const [CreatorManagementTab(), UpdateManagementTab()]),
  );
}

class CreatorManagementTab extends StatelessWidget {
  const CreatorManagementTab({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DatabaseEvent>(
    stream: FirebaseDatabase.instance.ref('appInfo/creator').onValue,
    builder: (context, snap) {
      final raw = snap.data?.snapshot.value;
      final d = raw is Map ? Map<dynamic,dynamic>.from(raw) : <dynamic,dynamic>{};
      return ListView(padding: const EdgeInsets.all(18), children: [
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
          CircleAvatar(radius: 42, backgroundImage: (d['imageUrl'] ?? '').toString().startsWith('http') ? NetworkImage(d['imageUrl'].toString()) : null, child: (d['imageUrl'] ?? '').toString().isEmpty ? const Icon(Icons.person, size: 42) : null),
          const SizedBox(height: 12),
          Text((d['name'] ?? 'Sayed Safi').toString(), style: const TextStyle(fontSize: 22,fontWeight:FontWeight.w900)),
          const SizedBox(height: 8), Text((d['bio'] ?? 'Add creator description').toString(), textAlign: TextAlign.center),
          const SizedBox(height: 8), Text((d['email'] ?? '').toString()), Text((d['whatsapp'] ?? '').toString()),
        ]))),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: () => editCreatorInfo(context,d), icon: const Icon(Icons.edit_outlined), label: const Text('Edit creator information')),
        const Padding(padding: EdgeInsets.only(top: 14), child: Text('These details appear in the User app About and Creator Info screens.')),
      ]);
    },
  );
}

Future<void> editCreatorInfo(BuildContext context, Map<dynamic,dynamic> old) async {
  final name = TextEditingController(text: (old['name'] ?? 'Sayed Safi').toString());
  final bio = TextEditingController(text: (old['bio'] ?? '').toString());
  final image = TextEditingController(text: (old['imageUrl'] ?? '').toString());
  final email = TextEditingController(text: (old['email'] ?? '').toString());
  final whatsapp = TextEditingController(text: (old['whatsapp'] ?? '').toString());  final extra = TextEditingController(text: (old['extraContact'] ?? '').toString());
  final oldSocialRaw = old['socialLinks'];
  final oldSocial = oldSocialRaw is Map ? Map<dynamic, dynamic>.from(oldSocialRaw) : <dynamic, dynamic>{};
  final socialControllers = <String, TextEditingController>{
    for (final key in creatorSocialPlatforms)
      key: TextEditingController(text: oldSocial[key] is Map ? ((oldSocial[key] as Map)['url'] ?? '').toString() : ''),
  };
  final socialEnabled = <String, bool>{
    for (final key in creatorSocialPlatforms)
      key: oldSocial[key] is Map && (oldSocial[key] as Map)['enabled'] == true,
  };
  bool showEmail = old['showEmail'] != false;
  bool showWhatsApp = old['showWhatsApp'] != false;
  final key = GlobalKey<FormState>();
  bool uploading = false;
  await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
    title: const Text('Creator information'),
    content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(key: key, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Creator name'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter a name' : null),
      TextFormField(controller: bio, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'Description / Bio')),
      TextFormField(controller: image, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Profile image URL (or upload below)')),
      OutlinedButton.icon(
        onPressed: uploading ? null : () async {
          final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1200);
          if (picked == null) return;
          setDialog(() => uploading = true);
          try {
            final storagePath = 'creator/profile_${DateTime.now().millisecondsSinceEpoch}.jpg';
            final storage = Supabase.instance.client.storage.from('promptgo-media');
            await storage.uploadBinary(storagePath, await picked.readAsBytes(), fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
            image.text = storage.getPublicUrl(storagePath);
          } catch (e) {
            if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Image upload failed: $e')));
          } finally {
            if (ctx.mounted) setDialog(() => uploading = false);
          }
        },
        icon: uploading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.photo_library_outlined),
        label: Text(uploading ? 'Uploading image...' : 'Choose and upload profile image'),
      ),
      const Divider(height: 28),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show Email button in User app'), value: showEmail, onChanged: (v) => setDialog(() => showEmail = v)),
      TextFormField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email address')),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show WhatsApp button in User app'), value: showWhatsApp, onChanged: (v) => setDialog(() => showWhatsApp = v)),
      TextFormField(controller: whatsapp, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp number')),
      const Divider(height: 28),
      const Align(alignment: Alignment.centerLeft, child: Text('Social media buttons', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17))),
      const SizedBox(height: 8),
      for (final platform in creatorSocialPlatforms)
        Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Column(children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Show ${platform[0].toUpperCase()}${platform.substring(1)} button'),
            value: socialEnabled[platform] ?? false,
            onChanged: (v) => setDialog(() => socialEnabled[platform] = v),
          ),
          TextFormField(
            controller: socialControllers[platform],
            keyboardType: TextInputType.url,
            decoration: InputDecoration(labelText: '${platform[0].toUpperCase()}${platform.substring(1)} URL (https://...)'),
          ),
        ]))),
      const SizedBox(height: 10),
      TextFormField(controller: extra, decoration: const InputDecoration(labelText: 'Other contact details')),
    ])))),
    actions: [
      TextButton(onPressed: uploading ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
      FilledButton(onPressed: uploading ? null : () async {
        if (!key.currentState!.validate()) return;
        try {
          await FirebaseDatabase.instance.ref('appInfo/creator').set({
            'name': name.text.trim(),
            'bio': bio.text.trim(),
            'imageUrl': image.text.trim(),
            'email': email.text.trim(),
            'whatsapp': whatsapp.text.trim(),
            'showEmail': showEmail,
            'showWhatsApp': showWhatsApp,
            'extraContact': extra.text.trim(),
            'socialLinks': {
              for (final platform in creatorSocialPlatforms)
                platform: {
                  'enabled': socialEnabled[platform] == true,
                  'url': socialControllers[platform]!.text.trim(),
                },
            },
            'updatedAt': ServerValue.timestamp,
          });
          if (ctx.mounted) Navigator.pop(ctx);
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Creator information saved.')));
        } catch (e) {
          if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Save failed: $e')));
        }
      }, child: const Text('Save')),
    ],
  )));
  name.dispose();
  bio.dispose();
  image.dispose();
  email.dispose();
  whatsapp.dispose();
  extra.dispose();
  for (final controller in socialControllers.values) {
    controller.dispose();
  }
}

class UpdateManagementTab extends StatelessWidget {
  const UpdateManagementTab({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DatabaseEvent>(
    stream: FirebaseDatabase.instance.ref('appUpdate').onValue,
    builder:(context,snap){
      final raw=snap.data?.snapshot.value;
      final d=raw is Map?Map<dynamic,dynamic>.from(raw):<dynamic,dynamic>{};
      return ListView(padding:const EdgeInsets.all(18),children:[
        Card(child:ListTile(leading:const Icon(Icons.system_update_alt,size:34),title:Text('Version ${d['version']??'1.0.0'}',style:const TextStyle(fontWeight:FontWeight.w900)),subtitle:Text(d['forceUpdate']==true?'Mandatory update is enabled':'No mandatory update is currently active'))),
        const SizedBox(height:14),
        const Text('Publish a new version of the User app. To make it mandatory, enable the switch and provide a direct HTTPS APK link.',style:TextStyle(height:1.5)),
        const SizedBox(height:14),
        FilledButton.icon(onPressed:()=>editAppUpdate(context,d),icon:const Icon(Icons.publish),label:const Text('Configure / publish update')),
      ]);
    },
  );
}

Future<void> editAppUpdate(BuildContext context, Map<dynamic,dynamic> old) async {
  final version=TextEditingController(text:(old['version']??'1.0.1').toString());
  final apk=TextEditingController(text:(old['apkUrl']??'').toString());
  final notes=TextEditingController(text:(old['releaseNotes']??'').toString());
  bool force=old['forceUpdate']==true;
  final key=GlobalKey<FormState>();
  await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
    title:const Text('User app update'),
    content:SizedBox(width:460,child:SingleChildScrollView(child:Form(key:key,child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextFormField(controller:version,decoration:const InputDecoration(labelText:'New app version (e.g. 1.0.2)'),validator:(v){final parts=(v??'').trim().split('.');return parts.length!=3||parts.any((part)=>part.isEmpty||int.tryParse(part)==null)?'Use format 1.0.2':null;}),
      TextFormField(controller:apk,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'Direct APK HTTPS URL'),validator:(v)=>v==null||!v.trim().startsWith('https://')?'Enter an HTTPS APK URL':null),
      TextFormField(controller:notes,minLines:2,maxLines:4,decoration:const InputDecoration(labelText:'Release notes')),
      SwitchListTile(contentPadding:EdgeInsets.zero,value:force,onChanged:(v)=>setDialog(()=>force=v),title:const Text('Force update (block old versions)')),
    ])))),
    actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
      FilledButton(onPressed:() async {
        if(!key.currentState!.validate()) return;
        try {
          await FirebaseDatabase.instance.ref('appUpdate').set({'version':version.text.trim(),'apkUrl':apk.text.trim(),'releaseNotes':notes.text.trim(),'forceUpdate':force,'updatedAt':ServerValue.timestamp});
          if(ctx.mounted) Navigator.pop(ctx);
          if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Update settings published.')));
        } catch(e) { if(ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text('Publish failed: $e'))); }
      },child:const Text('Publish')),
    ],
  )));
  version.dispose();apk.dispose();notes.dispose();
}


class UsageAnalyticsPage extends StatelessWidget {
  const UsageAnalyticsPage({super.key});

  int _copyCount(dynamic value) {
    if (value is Map) {
      final count = value['count'];
      return count is num ? count.toInt() : int.tryParse('$count') ?? 0;
    }
    return 0;
  }

  int _dailyCount(Map<dynamic, dynamic> daily, DateTime from, DateTime to) {
    var total = 0;
    for (var date = DateTime(from.year, from.month, from.day);
        !date.isAfter(DateTime(to.year, to.month, to.day));
        date = date.add(const Duration(days: 1))) {
      final key = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final value = daily[key];
      total += value is Map ? value.length : 0;
    }
    return total;
  }

  Set<String> _uniqueUsers(Map<dynamic, dynamic> daily, DateTime from, DateTime to) {
    final ids = <String>{};
    for (var date = DateTime(from.year, from.month, from.day);
        !date.isAfter(DateTime(to.year, to.month, to.day));
        date = date.add(const Duration(days: 1))) {
      final key = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final value = daily[key];
      if (value is Map) ids.addAll(value.keys.map((e) => e.toString()));
    }
    return ids;
  }

  int _copyTotal(Map<dynamic, dynamic> daily, DateTime from, DateTime to) {
    var total = 0;
    for (var date = DateTime(from.year, from.month, from.day);
        !date.isAfter(DateTime(to.year, to.month, to.day));
        date = date.add(const Duration(days: 1))) {
      final key = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final value = daily[key];
      total += value is num ? value.toInt() : int.tryParse('$value') ?? 0;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Usage analytics')),
    body: StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref('usage').onValue,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Could not load analytics: ${snapshot.error}')));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final raw = snapshot.data!.snapshot.value;
        final usage = raw is Map ? Map<dynamic, dynamic>.from(raw) : <dynamic, dynamic>{};
        final dailyRaw = usage['dailyActive'];
        final daily = dailyRaw is Map ? Map<dynamic, dynamic>.from(dailyRaw) : <dynamic, dynamic>{};
        final copyRaw = usage['dailyCopyCounts'];
        final dailyCopies = copyRaw is Map ? Map<dynamic, dynamic>.from(copyRaw) : <dynamic, dynamic>{};
        final promptRaw = usage['promptCopies'];
        final prompts = promptRaw is Map ? Map<dynamic, dynamic>.from(promptRaw) : <dynamic, dynamic>{};
        final shortRaw = usage['shortPromptCopies'];
        final shortPrompts = shortRaw is Map ? Map<dynamic, dynamic>.from(shortRaw) : <dynamic, dynamic>{};
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final weekStart = today.subtract(Duration(days: today.weekday - 1));
        final monthStart = DateTime(today.year, today.month, 1);
        final todayUsers = _uniqueUsers(daily, today, today).length;
        final weekUsers = _uniqueUsers(daily, weekStart, today).length;
        final monthUsers = _uniqueUsers(daily, monthStart, today).length;
        final allUsers = _uniqueUsers(daily, DateTime(2000), today).length;
        final todayCopies = _copyTotal(dailyCopies, today, today);
        final weekCopies = _copyTotal(dailyCopies, weekStart, today);
        final monthCopies = _copyTotal(dailyCopies, monthStart, today);
        final allCopies = prompts.values.fold<int>(0, (sum, value) => sum + _copyCount(value)) + shortPrompts.values.fold<int>(0, (sum, value) => sum + _copyCount(value));
        final days = daily.entries.toList()..sort((a, b) => b.key.toString().compareTo(a.key.toString()));
        final promptRows = prompts.entries.toList()..sort((a, b) => _copyCount(b.value).compareTo(_copyCount(a.value)));
        final shortRows = shortPrompts.entries.toList()..sort((a, b) => _copyCount(b.value).compareTo(_copyCount(a.value)));
        Widget metric(String title, int value, IconData icon) => Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 25), const SizedBox(height: 7),
            Text('$value', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ));
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Active users (unique app installations)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, childAspectRatio: 1.65, crossAxisSpacing: 8, mainAxisSpacing: 8, children: [
            metric('Today', todayUsers, Icons.today_outlined),
            metric('This week', weekUsers, Icons.date_range_outlined),
            metric('This month', monthUsers, Icons.calendar_month_outlined),
            metric('All time', allUsers, Icons.people_alt_outlined),
          ]),
          const SizedBox(height: 16),
          const Text('Prompt copy counts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, childAspectRatio: 1.65, crossAxisSpacing: 8, mainAxisSpacing: 8, children: [
            metric('Today', todayCopies, Icons.copy_outlined),
            metric('This week', weekCopies, Icons.date_range_outlined),
            metric('This month', monthCopies, Icons.calendar_month_outlined),
            metric('All time', allCopies, Icons.copy_all_outlined),
          ]),
          const SizedBox(height: 16),
          const Text('Daily active users', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          if (days.isEmpty) const Card(child: ListTile(title: Text('No daily usage data yet.'))),
          for (final entry in days.take(14))
            Card(child: ListTile(leading: const Icon(Icons.calendar_today_outlined), title: Text(entry.key.toString()), trailing: Text('${entry.value is Map ? (entry.value as Map).length : 0} users'))),
          const SizedBox(height: 12),
          const Text('Prompt copies by prompt', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          if (promptRows.isEmpty) const Card(child: ListTile(title: Text('No prompt copies recorded yet.'))),
          for (final entry in promptRows)
            Card(child: ListTile(leading: const Icon(Icons.article_outlined), title: Text(entry.value is Map ? (entry.value['title'] ?? 'Prompt').toString() : 'Prompt'), subtitle: const Text('Full prompt'), trailing: Text('${_copyCount(entry.value)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)))),
          const SizedBox(height: 12),
          const Text('Short prompt copies', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          if (shortRows.isEmpty) const Card(child: ListTile(title: Text('No short prompt copies recorded yet.'))),
          for (final entry in shortRows)
            Card(child: ListTile(leading: const Icon(Icons.short_text_rounded), title: Text(entry.value is Map ? (entry.value['title'] ?? 'Short prompt').toString() : 'Short prompt'), subtitle: const Text('Short prompt'), trailing: Text('${_copyCount(entry.value)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)))),
          const SizedBox(height: 12),
          const Text('User counts are anonymous unique installations. Weekly and monthly figures count each installation once in that period.', style: TextStyle(height: 1.4)),
        ]);
      },
    ),
  );
}

class AdminAccountsPage extends StatefulWidget {
  const AdminAccountsPage({super.key});
  @override
  State<AdminAccountsPage> createState() => _AdminAccountsPageState();
}

class _AdminAccountsPageState extends State<AdminAccountsPage> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> admins = [];

  Future<Map<String, dynamic>> _invoke(String action, [Map<String, dynamic>? body]) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) throw Exception('Please sign in again.');
    final response = await Supabase.instance.client.functions.invoke(
      'promptgo-admin',
      body: {'action': action, ...?body},
      headers: {'Authorization': 'Bearer ${session.accessToken}'},
    );
    if (response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);
      if (response.status >= 400 || data['ok'] == false) throw Exception(data['error'] ?? 'Admin request failed.');
      return data;
    }
    throw Exception('Unexpected server response.');
  }

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final result = await _invoke('list_admins');
      final rows = (result['admins'] as List? ?? []);
      if (mounted) setState(() { admins = rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(); loading = false; });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> _addAdmin() async {
    final email = TextEditingController();
    final password = TextEditingController();
    String? dialogError;
    bool creating = false, hidePassword = true, emailVerified = true;
    String? createdEmail, createdPassword;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        title: const Text('Create admin account'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Create the account here. No invitation email will be sent. Give the new admin these login details securely.'),
          const SizedBox(height: 14),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(labelText: 'Admin email', prefixIcon: Icon(Icons.email_outlined))),
          const SizedBox(height: 12),
          TextField(controller: password, obscureText: hidePassword, decoration: InputDecoration(labelText: 'Temporary password (8+ characters)', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(onPressed: () => setDialogState(() => hidePassword = !hidePassword), icon: Icon(hidePassword ? Icons.visibility : Icons.visibility_off)))),
          const SizedBox(height: 8),
          CheckboxListTile(contentPadding: EdgeInsets.zero, value: emailVerified, onChanged: creating ? null : (v) => setDialogState(() => emailVerified = v == true), title: const Text('Mark email as verified'), subtitle: const Text('If disabled, this account cannot sign in until verified.'), controlAffinity: ListTileControlAffinity.leading),
          if (dialogError != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(dialogError!, style: const TextStyle(color: Colors.red))),
        ])),
        actions: [
          TextButton(onPressed: creating ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: creating ? null : () async {
            setDialogState(() { creating = true; dialogError = null; });
            try {
              await _invoke('create_admin', {'email': email.text.trim(), 'password': password.text, 'email_verified': emailVerified});
              createdEmail = email.text.trim();
              createdPassword = password.text;
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              await _refresh();
            } catch (e) {
              setDialogState(() { dialogError = e.toString(); creating = false; });
            }
          }, child: creating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Create account')),
        ],
      )),
    );
    email.dispose(); password.dispose();
    if (createdEmail != null && mounted) {
      await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Admin account created'),
        content: SelectableText('Email: $createdEmail\nPassword: $createdPassword\n\nCopy these details and give them to the new admin. The password is not saved in the admin list.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton.icon(onPressed: () {
            Clipboard.setData(ClipboardData(text: 'Email: $createdEmail\nPassword: $createdPassword'));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Login details copied.')));
          }, icon: const Icon(Icons.copy), label: const Text('Copy login details')),
        ],
      ));
    }
  }

  Future<void> _setAdminFlag(String email, String action, bool enabled) async {
    try {
      await _invoke(action, {'email': email, 'enabled': enabled});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(action == 'set_admin_active' ? (enabled ? 'Admin activated.' : 'Admin deactivated.') : action == 'set_admin_email_verified' ? (enabled ? 'Email marked verified.' : 'Email verification removed.') : (enabled ? 'Blue tick enabled.' : 'Blue tick removed.'))));
      await _refresh();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update admin: $e')));
    }
  }

  Future<void> _removeAdmin(String email) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Delete admin account?'),
      content: Text('Permanently delete the PromptGo Auth account for $email? This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
      ],
    ));
    if (confirm != true) return;
    try {
      await _invoke('remove_admin', {'email': email});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Admin account deleted.')));
      await _refresh();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete admin: $e')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Manage Admins'), actions: [IconButton(onPressed: loading ? null : _refresh, icon: const Icon(Icons.refresh))]),
    floatingActionButton: FloatingActionButton.extended(onPressed: _addAdmin, icon: const Icon(Icons.person_add_alt_1), label: const Text('Add Admin')),
    body: loading ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(error!, textAlign: TextAlign.center), const SizedBox(height: 12), FilledButton(onPressed: _refresh, child: const Text('Retry'))])))
      : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 100), children: [
        const Card(child: ListTile(leading: Icon(Icons.verified_user_outlined), title: Text('Primary admin'), subtitle: Text('noorrahmansayede07@gmail.com • Full control'))),
        if (admins.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No additional admins yet.', textAlign: TextAlign.center)),
        for (final admin in admins)
          Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ListTile(contentPadding: EdgeInsets.zero, leading: CircleAvatar(backgroundImage: (admin['avatar_url'] ?? '').toString().startsWith('http') ? NetworkImage(admin['avatar_url'].toString()) : null, child: (admin['avatar_url'] ?? '').toString().isEmpty ? Icon(admin['is_active'] == true ? Icons.admin_panel_settings_outlined : Icons.person_off_outlined) : null), title: Row(children: [Expanded(child: Text('${admin['first_name'] ?? ''} ${admin['last_name'] ?? ''}'.trim().isEmpty ? (admin['email'] ?? '').toString() : '${admin['first_name'] ?? ''} ${admin['last_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800))), if (admin['is_verified'] == true) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.verified, color: Color(0xff1687ff), size: 19))]), subtitle: Text('${admin['email'] ?? ''} • Created: ${admin['created_at'] ?? '—'}'), trailing: PopupMenuButton<String>(onSelected: (v) { if (v == 'delete') _removeAdmin((admin['email'] ?? '').toString()); if (v == 'profile') Navigator.push(context, MaterialPageRoute(builder: (_) => AdminProfilePage(isOwner: true, targetUserId: admin['user_id'], initialProfile: admin))); }, itemBuilder: (_) => const [PopupMenuItem(value: 'profile', child: Text('Edit profile')), PopupMenuItem(value: 'delete', child: Text('Delete account'))])),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Admin access'), subtitle: Text(admin['is_active'] == true ? 'Active' : 'Deactivated'), value: admin['is_active'] == true, onChanged: (v) => _setAdminFlag((admin['email'] ?? '').toString(), 'set_admin_active', v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Email verified'), subtitle: Text(admin['email_verified'] == true ? 'Verified' : 'Not verified'), value: admin['email_verified'] == true, onChanged: (v) => _setAdminFlag((admin['email'] ?? '').toString(), 'set_admin_email_verified', v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Blue verified tick'), subtitle: Text(admin['is_verified'] == true ? 'Blue tick visible beside name' : 'No blue tick'), value: admin['is_verified'] == true, onChanged: (v) => _setAdminFlag((admin['email'] ?? '').toString(), 'set_admin_blue_tick', v)),
          ]))),
      ]),
  );
}