import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:simple_icons/simple_icons.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';



class PromptGoAds {
  PromptGoAds._();
  static final PromptGoAds instance = PromptGoAds._();
  static const bool enabled = true;
  static const String _rewardedId = 'ca-app-pub-4662993198213260/8861411846';
  static const String _interstitialId = 'ca-app-pub-4662993198213260/4898116103';
  static const String _appOpenId = 'ca-app-pub-4662993198213260/4661758447';
  RewardedAd? _rewarded;
  InterstitialAd? _interstitial;
  AppOpenAd? _appOpen;
  Future<void>? _rewardedLoading;
  int _clickCount = 0;
  bool _fullScreenAdShowing = false;
  bool _initialized = false;
  bool _appOpenLoading = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await MobileAds.instance.initialize();
      unawaited(_loadRewarded());
      _loadInterstitial();
      _loadAppOpen();
    } catch (e) {
      debugPrint('AdMob initialization failed: $e');
      _initialized = false;
    }
  }

  Future<void> _loadRewarded() {
    if (_rewarded != null) return Future<void>.value();
    if (_rewardedLoading != null) return _rewardedLoading!;
    final done = Completer<void>();
    _rewardedLoading = done.future;
    RewardedAd.load(
      adUnitId: _rewardedId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) { _rewarded = ad; _rewardedLoading = null; done.complete(); },
        onAdFailedToLoad: (error) { debugPrint('Rewarded load failed: $error'); _rewardedLoading = null; done.complete(); },
      ),
    );
    return done.future;
  }

  Future<bool> showRewarded() async {
    // Rewarded ads initialize only when the user explicitly requests a copy.
    if (!_initialized) await initialize();
    if (_rewarded == null) {
      await _loadRewarded().timeout(const Duration(seconds: 12), onTimeout: () {});
    }
    final ad = _rewarded;
    if (ad == null) return false;
    _rewarded = null;
    var earned = false;
    _fullScreenAdShowing = true;
    final done = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) { ad.dispose(); _fullScreenAdShowing = false; unawaited(_loadRewarded()); if (!done.isCompleted) done.complete(earned); },
      onAdFailedToShowFullScreenContent: (ad, error) { debugPrint('Rewarded show failed: $error'); ad.dispose(); _fullScreenAdShowing = false; unawaited(_loadRewarded()); if (!done.isCompleted) done.complete(false); },
    );
    ad.show(onUserEarnedReward: (_, reward) { earned = true; });
    return done.future;
  }

  void _loadInterstitial() {
    if (_interstitial != null) return;
    InterstitialAd.load(
      adUnitId: _interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (error) => debugPrint('Interstitial load failed: $error'),
      ),
    );
  }

  Future<void> showInterstitialForAi() async {
    if (!_initialized) await initialize();
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    _fullScreenAdShowing = true;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _fullScreenAdShowing = false;
        _loadInterstitial();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('AI interstitial show failed: $error');
        ad.dispose();
        _fullScreenAdShowing = false;
        _loadInterstitial();
        if (!done.isCompleted) done.complete();
      },
    );
    ad.show();
    await done.future;
  }

  void _loadAppOpen() {
    if (_appOpen != null || _appOpenLoading) return;
    _appOpenLoading = true;
    AppOpenAd.load(
      adUnitId: _appOpenId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpenLoading = false;
          _appOpen = ad;
        },
        onAdFailedToLoad: (error) {
          _appOpenLoading = false;
          debugPrint('App open load failed: $error');
        },
      ),
    );
  }

  void showAppOpenIfAvailable() {
    if (!_initialized || _fullScreenAdShowing) return;
    final ad = _appOpen;
    if (ad == null) {
      _loadAppOpen();
      return;
    }
    _appOpen = null;
    _fullScreenAdShowing = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _fullScreenAdShowing = false;
        _loadAppOpen();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('App open show failed: $error');
        ad.dispose();
        _fullScreenAdShowing = false;
        _loadAppOpen();
      },
    );
    ad.show();
  }

  Future<void> onUserClick() async {
    // Start AdMob lazily after the app is already open; never initialize ads
    // during the cold-start / splash sequence.
    if (!_initialized) {
      unawaited(initialize());
      return;
    }
    _clickCount++;
    if (_clickCount < 3) return;
    _clickCount = 0;

    // Navigation/button clicks may occasionally show an interstitial.
    // Rewarded ads are reserved exclusively for the explicit Copy action.
    if (!math.Random().nextBool()) return;

    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    _fullScreenAdShowing = true;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _fullScreenAdShowing = false;
        _loadInterstitial();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Interstitial show failed: $error');
        ad.dispose();
        _fullScreenAdShowing = false;
        _loadInterstitial();
        if (!done.isCompleted) done.complete();
      },
    );
    ad.show();
    await done.future;
  }

  void dispose() {
    _rewarded?.dispose();
    _interstitial?.dispose();
    _appOpen?.dispose();
  }
}

Future<SharedPreferences?> _safePromptGoPreferences() async {
  try {
    return await SharedPreferences.getInstance();
  } catch (e, stack) {
    debugPrint('PromptGo local preferences unavailable: $e');
    debugPrintStack(stackTrace: stack);
    return null;
  }
}

Future<void> _recordDailyActiveUser() async {
  try {
    final prefs = await _safePromptGoPreferences();
    if (prefs == null) return;
    var installationId = prefs.getString('promptgo_installation_id');
    if (installationId == null || installationId.isEmpty) {
      final random = math.Random.secure();
      installationId = List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      await prefs.setString('promptgo_installation_id', installationId);
    }
    final now = DateTime.now();
    final day = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (prefs.getString('promptgo_last_active_day') == day) return;
    await FirebaseDatabase.instance
        .ref('usage/dailyActive/$day/$installationId')
        .set(ServerValue.timestamp);
    await prefs.setString('promptgo_last_active_day', day);
  } catch (e) {
    debugPrint('PromptGo daily analytics failed: $e');
  }
}

Future<void> _recordPromptCopy(String promptId, String title, {bool isShort = false}) async {
  if (promptId.isEmpty) return;
  try {
    final path = isShort ? 'usage/shortPromptCopies/$promptId' : 'usage/promptCopies/$promptId';
    await FirebaseDatabase.instance.ref(path).runTransaction((currentData) {
      final data = currentData is Map
          ? Map<dynamic, dynamic>.from(currentData)
          : <dynamic, dynamic>{};
      final oldCount = data['count'];
      final count = oldCount is num ? oldCount.toInt() : int.tryParse('$oldCount') ?? 0;
      return Transaction.success({'count': count + 1, 'title': title});
    });
    final now = DateTime.now();
    final day = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await FirebaseDatabase.instance.ref('usage/dailyCopyCounts/$day').runTransaction((currentData) {
      final count = currentData is num ? currentData.toInt() : int.tryParse('$currentData') ?? 0;
      return Transaction.success(count + 1);
    });
  } catch (e) {
    debugPrint('PromptGo copy analytics failed: $e');
  }
}

Widget _imageWithBlurBackground(String imageUrl, {BoxFit foregroundFit = BoxFit.contain}) {
  return ClipRect(child: Stack(fit: StackFit.expand, children: [
    ImageFiltered(
      imageFilter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Transform.scale(
        scale: 1.18,
        child: Image.network(imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      ),
    ),
    Container(color: Colors.black.withValues(alpha: 0.12)),
    Image.network(imageUrl, fit: foregroundFit, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined))),
  ]));
}

final ValueNotifier<ThemeMode> promptGoThemeMode = ValueNotifier<ThemeMode>(ThemeMode.system);
final ValueNotifier<Color> promptGoAccent = ValueNotifier<Color>(const Color(0xff6750a4));

final ValueNotifier<String> promptGoLanguage = ValueNotifier<String>('English');

Widget promptGoLogo(BuildContext context, {double size = 48}) => Image.asset(
  Theme.of(context).brightness == Brightness.dark ? 'assets/sp1.png' : 'assets/sp.png',
  width: size, height: size, fit: BoxFit.contain,
);
const promptGoLanguages = <String>['Pashto','Persian','Dari','Urdu','Arabic','English','German','French','Spanish','Turkish','Chinese','Hindi','Bengali'];
bool get promptGoIsRtl => const ['Pashto','Persian','Dari','Urdu','Arabic'].contains(promptGoLanguage.value);
int comparePromptGoVersions(String a, String b) {
  final aa = a.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final bb = b.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  for (var i = 0; i < 3; i++) { final x = i < aa.length ? aa[i] : 0; final y = i < bb.length ? bb[i] : 0; if (x != y) return x.compareTo(y); }
  return 0;
}
String pg(String key) {
  const values = <String, Map<String, String>>{
    'Pashto': {'Settings':'تنظیمات','Theme and app preferences':'د اپلیکیشن بڼه او تنظیمات','Appearance':'بڼه','Favorites':'خوښې شوې','Rate app':'اپلیکیشن ته درجه ورکړئ','Share app':'اپلیکیشن شریک کړئ','About':'د اپلیکیشن په اړه','Creator info':'د جوړوونکي معلومات','Exit':'وتل','Language':'ژبه','Choose language':'ژبه وټاکئ','Choose appearance':'د اپلیکیشن بڼه وټاکئ','Automatic':'اتومات','Light':'روښانه','Dark':'تیاره','App guide':'د اپلیکیشن لارښود','Copy prompt':'پرامپټ کاپي کړئ'},
    'Persian': {'Settings':'تنظیمات','Theme and app preferences':'ظاهر و تنظیمات برنامه','Appearance':'ظاهر','Favorites':'علاقه‌مندی‌ها','Rate app':'امتیاز به برنامه','Share app':'اشتراک‌گذاری برنامه','About':'درباره برنامه','Creator info':'اطلاعات سازنده','Exit':'خروج','Language':'زبان','Choose language':'انتخاب زبان','Choose appearance':'انتخاب ظاهر','Automatic':'خودکار','Light':'روشن','Dark':'تیره','App guide':'راهنمای برنامه','Copy prompt':'کپی پرامپت'},
    'Dari': {'Settings':'تنظیمات','Theme and app preferences':'ظاهر و تنظیمات برنامه','Appearance':'ظاهر','Favorites':'علاقه‌مندی‌ها','Rate app':'امتیاز به برنامه','Share app':'شریک‌سازی برنامه','About':'درباره برنامه','Creator info':'معلومات سازنده','Exit':'خروج','Language':'زبان','Choose language':'انتخاب زبان','Choose appearance':'انتخاب ظاهر','Automatic':'خودکار','Light':'روشن','Dark':'تیره','App guide':'راهنمای برنامه','Copy prompt':'کاپی پرامپت'},
    'Urdu': {'Settings':'ترتیبات','Theme and app preferences':'ایپ کی شکل اور ترتیبات','Appearance':'ظاہری شکل','Favorites':'پسندیدہ','Rate app':'ایپ کو ریٹ کریں','Share app':'ایپ شیئر کریں','About':'ایپ کے بارے میں','Creator info':'تخلیق کار کی معلومات','Exit':'باہر نکلیں','Language':'زبان','Choose language':'زبان منتخب کریں','Choose appearance':'ظاہری شکل منتخب کریں','Automatic':'خودکار','Light':'روشن','Dark':'گہرا','App guide':'ایپ گائیڈ','Copy prompt':'پرامپٹ کاپی کریں'},
    'Arabic': {'Settings':'الإعدادات','Theme and app preferences':'المظهر وتفضيلات التطبيق','Appearance':'المظهر','Favorites':'المفضلة','Rate app':'قيّم التطبيق','Share app':'مشاركة التطبيق','About':'حول التطبيق','Creator info':'معلومات المنشئ','Exit':'خروج','Language':'اللغة','Choose language':'اختر اللغة','Choose appearance':'اختر المظهر','Automatic':'تلقائي','Light':'فاتح','Dark':'داكن','App guide':'دليل التطبيق','Copy prompt':'نسخ النص'},
    'English': {'Settings':'Settings','Theme and app preferences':'Theme and app preferences','Appearance':'Appearance','Favorites':'Favorites','Rate app':'Rate app','Share app':'Share app','About':'About','Creator info':'Creator info','Exit':'Exit','Language':'Language','Choose language':'Choose language','Choose appearance':'Choose appearance','Automatic':'Automatic','Light':'Light','Dark':'Dark','App guide':'How to use PromptGo','Copy prompt':'Copy prompt'},
    'German': {'Settings':'Einstellungen','Theme and app preferences':'Design und App-Einstellungen','Appearance':'Darstellung','Favorites':'Favoriten','Rate app':'App bewerten','Share app':'App teilen','About':'Über','Creator info':'Informationen zum Ersteller','Exit':'Beenden','Language':'Sprache','Choose language':'Sprache wählen','Choose appearance':'Darstellung wählen','Automatic':'Automatisch','Light':'Hell','Dark':'Dunkel','App guide':'App-Anleitung','Copy prompt':'Prompt kopieren'},
    'French': {'Settings':'Paramètres','Theme and app preferences':'Thème et préférences','Appearance':'Apparence','Favorites':'Favoris','Rate app':'Noter l’application','Share app':'Partager l’application','About':'À propos','Creator info':'Informations du créateur','Exit':'Quitter','Language':'Langue','Choose language':'Choisir la langue','Choose appearance':'Choisir l’apparence','Automatic':'Automatique','Light':'Clair','Dark':'Sombre','App guide':'Guide de l’application','Copy prompt':'Copier le prompt'},
    'Spanish': {'Settings':'Ajustes','Theme and app preferences':'Tema y preferencias','Appearance':'Apariencia','Favorites':'Favoritos','Rate app':'Calificar la app','Share app':'Compartir app','About':'Acerca de','Creator info':'Información del creador','Exit':'Salir','Language':'Idioma','Choose language':'Elegir idioma','Choose appearance':'Elegir apariencia','Automatic':'Automático','Light':'Claro','Dark':'Oscuro','App guide':'Guía de la app','Copy prompt':'Copiar prompt'},
    'Turkish': {'Settings':'Ayarlar','Theme and app preferences':'Tema ve uygulama tercihleri','Appearance':'Görünüm','Favorites':'Favoriler','Rate app':'Uygulamayı değerlendir','Share app':'Uygulamayı paylaş','About':'Hakkında','Creator info':'Oluşturucu bilgisi','Exit':'Çıkış','Language':'Dil','Choose language':'Dil seçin','Choose appearance':'Görünüm seçin','Automatic':'Otomatik','Light':'Açık','Dark':'Koyu','App guide':'Uygulama rehberi','Copy prompt':'Promptu kopyala'},
    'Chinese': {'Settings':'设置','Theme and app preferences':'主题和应用偏好','Appearance':'外观','Favorites':'收藏','Rate app':'评价应用','Share app':'分享应用','About':'关于','Creator info':'创作者信息','Exit':'退出','Language':'语言','Choose language':'选择语言','Choose appearance':'选择外观','Automatic':'自动','Light':'浅色','Dark':'深色','App guide':'使用指南','Copy prompt':'复制提示词'},
    'Hindi': {'Settings':'सेटिंग्स','Theme and app preferences':'थीम और ऐप प्राथमिकताएँ','Appearance':'दिखावट','Favorites':'पसंदीदा','Rate app':'ऐप को रेट करें','Share app':'ऐप साझा करें','About':'ऐप के बारे में','Creator info':'निर्माता की जानकारी','Exit':'बाहर निकलें','Language':'भाषा','Choose language':'भाषा चुनें','Choose appearance':'दिखावट चुनें','Automatic':'स्वचालित','Light':'हल्का','Dark':'गहरा','App guide':'ऐप उपयोग गाइड','Copy prompt':'प्रॉम्प्ट कॉपी करें'},
    'Bengali': {'Settings':'সেটিংস','Theme and app preferences':'থিম ও অ্যাপ পছন্দ','Appearance':'চেহারা','Favorites':'পছন্দের','Rate app':'অ্যাপ রেট করুন','Share app':'অ্যাপ শেয়ার করুন','About':'অ্যাপ সম্পর্কে','Creator info':'নির্মাতার তথ্য','Exit':'বের হন','Language':'ভাষা','Choose language':'ভাষা নির্বাচন করুন','Choose appearance':'চেহারা নির্বাচন করুন','Automatic':'স্বয়ংক্রিয়','Light':'হালকা','Dark':'গাঢ়','App guide':'অ্যাপ ব্যবহারের নির্দেশিকা','Copy prompt':'প্রম্পট কপি করুন'},
  };
  return values[promptGoLanguage.value]?[key] ?? values['English']![key] ?? key;
}

String pgGuide() {
  const guide = <String,String>{
    'Pashto':'۱. په کورپاڼه کې د پرامپټونو کارتونه وګورئ.\n\n۲. د لټون او کټګوریو له لارې پرامپټ ومومئ.\n\n۳. پر کارت کلیک وکړئ، انځور او متن وګورئ.\n\n۴. د متن له بشپړېدو وروسته د Copy تڼۍ ووهئ.\n\n۵. کاپي شوی متن په خپلې خوښې AI وسیلې کې وکاروئ.\n\n۶. د زړه نښه ووهئ څو پرامپټ خوښ شوو کې خوندي شي.\n\n۷. په تنظیماتو کې ژبه، رنګ او بڼه بدله کړئ.\n\nPromptGo د کار لپاره انټرنېټ ته اړتیا لري.',
    'Persian':'۱. کارت‌های پرامپت را در صفحه اصلی مرور کنید.\n\n۲. با جستجو یا دسته‌بندی‌ها پرامپت پیدا کنید.\n\n۳. روی کارت بزنید تا تصویر و متن باز شود.\n\n۴. پس از آماده‌شدن متن، دکمه کپی را بزنید.\n\n۵. متن را در ابزار هوش مصنوعی دلخواه خود استفاده کنید.\n\n۶. با نماد قلب، پرامپت را ذخیره کنید.\n\n۷. زبان و ظاهر را از تنظیمات تغییر دهید.\n\nPromptGo برای کار به اینترنت نیاز دارد.',
    'Dari':'۱. کارت‌های پرامپت را در صفحه اصلی ببینید.\n\n۲. با جستجو یا دسته‌بندی‌ها پرامپت پیدا کنید.\n\n۳. روی کارت بزنید تا تصویر و متن باز شود.\n\n۴. پس از آماده‌شدن متن، دکمه کاپی را بزنید.\n\n۵. متن را در ابزار هوش مصنوعی دلخواه استفاده کنید.\n\n۶. با نشان قلب، پرامپت را ذخیره کنید.\n\n۷. زبان و ظاهر را از تنظیمات تغییر دهید.\n\nPromptGo برای کار به اینترنت نیاز دارد.',
    'Urdu':'۱. ہوم اسکرین پر پرامپٹ کارڈز دیکھیں۔\n\n۲. تلاش یا کیٹیگریز سے پرامپٹ تلاش کریں۔\n\n۳. تصویر اور متن کھولنے کے لیے کارڈ پر ٹیپ کریں۔\n\n۴. متن تیار ہونے کے بعد کاپی بٹن دبائیں۔\n\n۵. متن اپنی پسندیدہ AI ایپ میں استعمال کریں۔\n\n۶. دل کے نشان سے پرامپٹ محفوظ کریں۔\n\n۷. سیٹنگز میں زبان اور تھیم تبدیل کریں۔\n\nPromptGo کے لیے انٹرنیٹ ضروری ہے۔',
    'Arabic':'١. تصفح بطاقات المطالبات في الصفحة الرئيسية.\n\n٢. استخدم البحث أو الفئات للعثور على مطالبة.\n\n٣. اضغط على البطاقة لعرض الصورة والنص.\n\n٤. بعد اكتمال النص اضغط زر النسخ.\n\n٥. استخدم النص في تطبيق الذكاء الاصطناعي المفضل لديك.\n\n٦. احفظ المطالبات باستخدام رمز القلب.\n\n٧. غيّر اللغة والمظهر من الإعدادات.\n\nيتطلب PromptGo اتصالاً بالإنترنت.',
    'English':'1. Browse prompt cards on the Home screen.\n\n2. Use search or categories to find prompts.\n\n3. Tap a card to view its image and text.\n\n4. When the text is ready, tap Copy.\n\n5. Paste it into your preferred AI tool.\n\n6. Save prompts with the heart icon.\n\n7. Change language and appearance in Settings.\n\nPromptGo requires an internet connection.',
    'German':'1. Durchsuche die Prompt-Karten auf der Startseite.\n\n2. Nutze Suche oder Kategorien.\n\n3. Tippe auf eine Karte, um Bild und Text zu öffnen.\n\n4. Tippe nach der Textanzeige auf Kopieren.\n\n5. Verwende den Text in deinem KI-Tool.\n\n6. Speichere Prompts mit dem Herzsymbol.\n\n7. Ändere Sprache und Darstellung in den Einstellungen.\n\nPromptGo benötigt eine Internetverbindung.',
    'French':'1. Parcourez les cartes de prompts sur l’accueil.\n\n2. Utilisez la recherche ou les catégories.\n\n3. Touchez une carte pour voir son image et son texte.\n\n4. Lorsque le texte est prêt, touchez Copier.\n\n5. Collez-le dans votre outil IA préféré.\n\n6. Enregistrez les prompts avec le cœur.\n\n7. Changez la langue et l’apparence dans les paramètres.\n\nPromptGo nécessite Internet.',
    'Spanish':'1. Explora las tarjetas de prompts en Inicio.\n\n2. Usa la búsqueda o las categorías.\n\n3. Toca una tarjeta para ver su imagen y texto.\n\n4. Cuando el texto esté listo, toca Copiar.\n\n5. Pégalo en tu herramienta de IA favorita.\n\n6. Guarda prompts con el icono del corazón.\n\n7. Cambia idioma y apariencia en Ajustes.\n\nPromptGo necesita conexión a Internet.',
    'Turkish':'1. Ana ekrandaki prompt kartlarına göz atın.\n\n2. Arama veya kategorileri kullanın.\n\n3. Görsel ve metni açmak için karta dokunun.\n\n4. Metin hazır olduğunda Kopyala’ya dokunun.\n\n5. Metni tercih ettiğiniz yapay zekâ aracında kullanın.\n\n6. Kalp simgesiyle promptları kaydedin.\n\n7. Ayarlardan dili ve görünümü değiştirin.\n\nPromptGo internet bağlantısı gerektirir.',
    'Chinese':'1. 浏览主页上的提示词卡片。\n\n2. 使用搜索或分类查找提示词。\n\n3. 点击卡片查看图片和文本。\n\n4. 文本准备好后点击复制。\n\n5. 将文本粘贴到常用的 AI 工具中。\n\n6. 点击心形图标收藏提示词。\n\n7. 在设置中更改语言和外观。\n\nPromptGo 需要互联网连接。',
    'Hindi':'1. होम स्क्रीन पर प्रॉम्प्ट कार्ड देखें।\n\n2. खोज या श्रेणियों से प्रॉम्प्ट ढूँढें।\n\n3. चित्र और टेक्स्ट देखने के लिए कार्ड टैप करें।\n\n4. टेक्स्ट तैयार होने पर कॉपी दबाएँ।\n\n5. इसे अपने पसंदीदा AI टूल में पेस्ट करें।\n\n6. दिल के आइकन से प्रॉम्प्ट सेव करें।\n\n7. सेटिंग्स में भाषा और रूप बदलें।\n\nPromptGo के लिए इंटरनेट आवश्यक है।',
    'Bengali':'১. হোম স্ক্রিনে প্রম্পট কার্ড দেখুন।\n\n২. অনুসন্ধান বা বিভাগ ব্যবহার করে প্রম্পট খুঁজুন।\n\n৩. ছবি ও লেখা দেখতে কার্ডে চাপ দিন।\n\n৪. লেখা প্রস্তুত হলে কপি চাপুন।\n\n৫. আপনার পছন্দের AI টুলে লেখাটি ব্যবহার করুন।\n\n৬. হার্ট আইকনে প্রম্পট সংরক্ষণ করুন।\n\n৭. সেটিংসে ভাষা ও চেহারা পরিবর্তন করুন।\n\nPromptGo ব্যবহার করতে ইন্টারনেট প্রয়োজন।',
  };
  return guide[promptGoLanguage.value] ?? guide['English']!;
}

String pgContact(String key) {
  const labels = <String,Map<String,String>>{
    'Pashto': {'Email':'برېښنالیک','WhatsApp':'واټس‌اپ','Other contact':'نورې اړیکې','Privacy Policy':'د محرمیت تګلاره'},
    'Persian': {'Email':'ایمیل','WhatsApp':'واتساپ','Other contact':'راه ارتباطی دیگر','Privacy Policy':'سیاست حفظ حریم خصوصی'},
    'Dari': {'Email':'ایمیل','WhatsApp':'واتساپ','Other contact':'راه تماس دیگر','Privacy Policy':'پالیسی محرمیت'},
    'Urdu': {'Email':'ای میل','WhatsApp':'واٹس ایپ','Other contact':'دیگر رابطہ','Privacy Policy':'رازداری کی پالیسی'},
    'Arabic': {'Email':'البريد الإلكتروني','WhatsApp':'واتساب','Other contact':'وسيلة اتصال أخرى','Privacy Policy':'سياسة الخصوصية'},
    'English': {'Email':'Email','WhatsApp':'WhatsApp','Other contact':'Other contact','Privacy Policy':'Privacy Policy'},
    'German': {'Email':'E-Mail','WhatsApp':'WhatsApp','Other contact':'Weitere Kontaktmöglichkeit','Privacy Policy':'Datenschutzrichtlinie'},
    'French': {'Email':'E-mail','WhatsApp':'WhatsApp','Other contact':'Autre contact','Privacy Policy':'Politique de confidentialité'},
    'Spanish': {'Email':'Correo electrónico','WhatsApp':'WhatsApp','Other contact':'Otro contacto','Privacy Policy':'Política de privacidad'},
    'Turkish': {'Email':'E-posta','WhatsApp':'WhatsApp','Other contact':'Diğer iletişim','Privacy Policy':'Gizlilik politikası'},
    'Chinese': {'Email':'电子邮件','WhatsApp':'WhatsApp','Other contact':'其他联系方式','Privacy Policy':'隐私政策'},
    'Hindi': {'Email':'ईमेल','WhatsApp':'व्हाट्सऐप','Other contact':'अन्य संपर्क','Privacy Policy':'गोपनीयता नीति'},
    'Bengali': {'Email':'ইমেইল','WhatsApp':'হোয়াটসঅ্যাপ','Other contact':'অন্যান্য যোগাযোগ','Privacy Policy':'গোপনীয়তা নীতি'},
  };
  return labels[promptGoLanguage.value]?[key] ?? key;
}

IconData promptGoSocialIcon(String key) {
  switch (key.toLowerCase()) {
    case 'facebook': return Icons.facebook;
    case 'instagram': return Icons.camera_alt_outlined;
    case 'telegram': return Icons.send_rounded;
    case 'tiktok': return Icons.music_note_rounded;
    case 'youtube': return Icons.play_circle_outline_rounded;
    case 'x': return Icons.alternate_email_rounded;
    case 'linkedin': return Icons.work_outline_rounded;
    case 'website': return Icons.language_rounded;
    default: return Icons.link_rounded;
  }
}

String promptGoSocialLabel(String key) => switch (key.toLowerCase()) {
  'facebook' => 'Facebook', 'instagram' => 'Instagram', 'telegram' => 'Telegram',
  'tiktok' => 'TikTok', 'youtube' => 'YouTube', 'x' => 'X',
  'linkedin' => 'LinkedIn', 'website' => 'Website', _ => key,
};

String pgPrivacySummary() {
  const summaries = <String,String>{
    'Pashto':'PromptGo د پرامپټونو، جوړونکي معلوماتو او اپډېټ لپاره له Firebase سره نښلي. اپ یوازې آنلاین کار کوي او د نوو پوسټونو خبرتیاوې اختیاري دي.',
    'Persian':'PromptGo برای نمایش پرامپت‌ها، اطلاعات سازنده و به‌روزرسانی‌ها به Firebase متصل می‌شود. برنامه فقط آنلاین کار می‌کند و اعلان‌های پست‌های جدید اختیاری است.',
    'Dari':'PromptGo برای نمایش پرامپت‌ها، معلومات سازنده و به‌روزرسانی‌ها از Firebase Realtime Database استفاده می‌کند. برنامه تنها آنلاین کار می‌کند.',
    'Urdu':'PromptGo پرامپٹس، تخلیق کار کی معلومات اور اپ ڈیٹس دکھانے کے لیے Firebase سے جڑتا ہے۔ ایپ صرف آن لائن کام کرتی ہے اور نئی پوسٹس کی اطلاعات اختیاری ہیں۔',
    'Arabic':'يتصل PromptGo بخدمة Firebase لعرض المطالبات ومعلومات المنشئ والتحديثات. يعمل التطبيق عبر الإنترنت فقط، وإشعارات المنشورات الجديدة اختيارية.',
    'English':'PromptGo uses Firebase Realtime Database to display prompts, creator information and app updates. The app works online only.',
    'German':'PromptGo verbindet sich mit Firebase, um Prompts, Erstellerinformationen und Updates anzuzeigen. Die App funktioniert nur online; Benachrichtigungen sind optional.',
    'French':'PromptGo se connecte à Firebase pour afficher les prompts, les informations du créateur et les mises à jour. L’application fonctionne uniquement en ligne ; les notifications sont facultatives.',
    'Spanish':'PromptGo se conecta a Firebase para mostrar prompts, información del creador y actualizaciones. La aplicación funciona solo en línea y las notificaciones son opcionales.',
    'Turkish':'PromptGo; promptları, oluşturucu bilgilerini ve güncellemeleri göstermek için Firebase’e bağlanır. Uygulama yalnızca çevrimiçi çalışır; bildirimler isteğe bağlıdır.',
    'Chinese':'PromptGo 连接 Firebase 以显示提示词、创作者信息和应用更新。应用仅支持在线使用，新帖通知为可选功能。',
    'Hindi':'PromptGo प्रॉम्प्ट, निर्माता की जानकारी और अपडेट दिखाने के लिए Firebase से जुड़ता है। ऐप केवल ऑनलाइन काम करता है और नई पोस्ट की सूचनाएँ वैकल्पिक हैं।',
    'Bengali':'PromptGo প্রম্পট, নির্মাতার তথ্য ও অ্যাপ আপডেট দেখাতে Firebase-এর সঙ্গে সংযুক্ত হয়। অ্যাপটি শুধু অনলাইনে কাজ করে এবং নতুন পোস্টের নোটিফিকেশন ঐচ্ছিক।',
  };
  return summaries[promptGoLanguage.value] ?? summaries['English']!;
}


const firebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyBbLn0_NN2gghyaZpy2FPBCjUYz8LGUkgc',
  appId: '1:915531372851:android:7198fe96a0cf0c7bce4646',
  messagingSenderId: '915531372851',
  projectId: 'romptgo',
  databaseURL: 'https://romptgo-default-rtdb.firebaseio.com',
);

const AndroidNotificationChannel _promptGoNotificationChannel = AndroidNotificationChannel(
  'promptgo_new_posts',
  'New PromptGo posts',
  description: 'Notifications when new prompts are published.',
  importance: Importance.max,
);

final FlutterLocalNotificationsPlugin _promptGoLocalNotifications =
    FlutterLocalNotificationsPlugin();
bool _promptGoNotificationsInitialized = false;

Future<void> _showPromptGoNotification(String title, String body) async {
  try {
    await _promptGoLocalNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'promptgo_new_posts',
          'New PromptGo posts',
          channelDescription: 'Notifications when new prompts are published.',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
    );
  } catch (e) {
    debugPrint('PromptGo foreground notification failed: $e');
  }
}

Future<void> _initializePromptGoNotifications() async {
  if (_promptGoNotificationsInitialized) return;
  _promptGoNotificationsInitialized = true;
  try {
    await _promptGoLocalNotifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    final androidNotifications = _promptGoLocalNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidNotifications?.createNotificationChannel(
      _promptGoNotificationChannel,
    );

    final permission = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (permission.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('PromptGo notification permission was denied by the user.');
      return;
    }

    await FirebaseMessaging.instance.subscribeToTopic('promptgo_new_posts');
    FirebaseMessaging.onMessage.listen((message) {
      final notification = message.notification;
      if (notification == null) return;
      unawaited(_showPromptGoNotification(
        notification.title ?? 'New PromptGo post',
        notification.body ?? 'A new prompt has been published.',
      ));
    });
  } catch (e) {
    _promptGoNotificationsInitialized = false;
    debugPrint('PromptGo notification initialization failed: $e');
  }
}
const promptCategories = <String>[
  'All', 'Short Prompts', 'New', 'Trending', 'Video Prompt', 'Kids', 'DP Maker',
  'Game', 'Cinematic', 'Anime & Cartoon',
  'Drawing and sketch', 'Photo Editing', 'Logo Design', 'Products',
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PromptGoBootstrap());
}

// Firebase initialization runs in the background so a slow Firebase startup
// cannot prevent Flutter from displaying the app UI.
Future<void>? promptGoFirebaseReady;

Future<void> _initializePromptGoFirebase() async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: firebaseOptions);
  }
}

class PromptGoBootstrap extends StatefulWidget {
  const PromptGoBootstrap({super.key});

  @override
  State<PromptGoBootstrap> createState() => _PromptGoBootstrapState();
}

class _PromptGoBootstrapState extends State<PromptGoBootstrap> {
  bool _loading = true;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      // Start Firebase without blocking the first screen. OnlineGate waits
      // for this future before making any Realtime Database request.
      promptGoFirebaseReady ??= _initializePromptGoFirebase();
      unawaited(promptGoFirebaseReady!.then((_) async {
        await _initializePromptGoNotifications();
      }).catchError((Object error) {
        debugPrint('PromptGo notifications could not start: $error');
      }));

      SharedPreferences? prefs;
      try {
        prefs = await SharedPreferences.getInstance();
      } catch (e, stack) {
        debugPrint('PromptGo preferences initialization failed: $e');
        debugPrintStack(stackTrace: stack);
      }

      final savedTheme = prefs?.getString('promptgo_theme') ?? 'dark';
      promptGoLanguage.value = prefs?.getString('promptgo_language') ?? 'English';
      promptGoThemeMode.value = savedTheme == 'dark'
          ? ThemeMode.dark
          : savedTheme == 'light'
              ? ThemeMode.light
              : ThemeMode.system;
      final savedAccent = prefs?.getInt('promptgo_accent');
      if (savedAccent != null) promptGoAccent.value = Color(savedAccent);

      if (!mounted) return;
      setState(() {
        _ready = true;
        _loading = false;
      });
      // AdMob is intentionally initialized lazily on the first ad interaction,
      // not during app startup, to protect Android 8.x cold start.
    } catch (e, stack) {
      debugPrint('PromptGo startup failed: $e');
      debugPrintStack(stackTrace: stack);
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return const PromptGoUser();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xfff2f1fb),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome_rounded,
                            size: 52, color: Color(0xff6750a4)),
                        const SizedBox(height: 16),
                        const Text(
                          'PromptGo',
                          style: TextStyle(
                              fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        if (_loading) ...[
                          const CircularProgressIndicator(),
                          const SizedBox(height: 12),
                          const Text('Starting app…'),
                        ] else ...[
                          const Text(
                            'The app could not connect to its startup services. Check your internet connection and try again.',
                            textAlign: TextAlign.center,
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            SelectableText(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.red),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: _initialize,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Try again'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


ThemeData promptGoTheme({required bool dark, required Color seed}) {
  final base = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    secondary: const Color(0xff8b5cf6),
    tertiary: const Color(0xff42d9ff),
    surface: dark ? const Color(0xff121528) : const Color(0xfffbfaff),
  );
  final glass = dark ? const Color(0xff191d34).withValues(alpha: .94) : Colors.white.withValues(alpha: .90);
  final edge = dark ? const Color(0xff8b78ff).withValues(alpha: .24) : const Color(0xff8068df).withValues(alpha: .16);
  final radius = BorderRadius.circular(22);
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: dark ? const Color(0xff080a16) : const Color(0xfff4f3fb),
    cardColor: glass,
    cardTheme: CardThemeData(
      color: glass,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: edge, width: 1),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xff080a16) : Colors.transparent,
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
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        side: BorderSide(color: base.primary.withValues(alpha: .45)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: base.primary,
      foregroundColor: base.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: edge),
      backgroundColor: glass,
      selectedColor: base.primaryContainer,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: base.tertiary),
    dividerTheme: DividerThemeData(color: edge, thickness: 1),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PromptGoPageTransitionsBuilder(),
      TargetPlatform.iOS: PromptGoPageTransitionsBuilder(),
      TargetPlatform.windows: PromptGoPageTransitionsBuilder(),
      TargetPlatform.linux: PromptGoPageTransitionsBuilder(),
      TargetPlatform.macOS: PromptGoPageTransitionsBuilder(),
    }),
  );
}

class PromptGoPageTransitionsBuilder extends PageTransitionsBuilder {
  const PromptGoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.035, 0.018),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1).animate(curved),
          child: child,
        ),
      ),
    );
  }
}

class PromptGoUser extends StatelessWidget {
  const PromptGoUser({super.key});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: Listenable.merge([promptGoThemeMode, promptGoLanguage, promptGoAccent]), builder: (context, _) => MaterialApp(
    title: 'PromptGo',
    debugShowCheckedModeBanner: false,
    themeMode: promptGoThemeMode.value,
    theme: promptGoTheme(dark: false, seed: promptGoAccent.value),
    darkTheme: promptGoTheme(dark: true, seed: promptGoAccent.value),
    builder: (context, child) => Directionality(textDirection: promptGoIsRtl ? TextDirection.rtl : TextDirection.ltr, child: child ?? const SizedBox.shrink()),
    home: const PromptGoSplash(),
  ));
}

class PromptGoOnboarding extends StatefulWidget {
  const PromptGoOnboarding({super.key});
  @override
  State<PromptGoOnboarding> createState() => _PromptGoOnboardingState();
}

class _PromptGoOnboardingState extends State<PromptGoOnboarding> with SingleTickerProviderStateMixin {
  final PageController _pages = PageController();
  int _index = 0;
  late final AnimationController _flight = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  List<Map<String, dynamic>> get _slides => [
    {
      'icon': Icons.auto_awesome_rounded,
      'title': promptGoLanguage.value == 'Pashto' ? 'خپل خلاقیت راویښ کړئ' : 'Unlock your creativity',
      'body': promptGoLanguage.value == 'Pashto' ? 'زرګونه چمتو AI پرامپټونه ومومئ او نوې نظریې جوړې کړئ.' : 'Discover ready-to-use AI prompts and turn fresh ideas into amazing creations.',
    },
    {
      'icon': Icons.category_rounded,
      'title': promptGoLanguage.value == 'Pashto' ? 'هر څه په کټګوریو کې' : 'Explore by categories',
      'body': promptGoLanguage.value == 'Pashto' ? 'د عکسونو، ویډیو، انیمې، لوګو او نورو لپاره خپل مناسب پرامپټ ژر پیدا کړئ.' : 'Find the right prompt for photos, videos, anime, logos, and much more.',
    },
    {
      'icon': Icons.content_copy_rounded,
      'title': promptGoLanguage.value == 'Pashto' ? 'کاپي او جوړول پیل کړئ' : 'Copy and create',
      'body': promptGoLanguage.value == 'Pashto' ? 'پرامپټ کاپي کړئ او په ChatGPT یا Gemini کې یې وکاروئ.' : 'Copy a prompt and use it with ChatGPT or Gemini to bring your ideas to life.',
    },
    {
      'icon': Icons.bookmark_add_rounded,
      'title': promptGoLanguage.value == 'Pashto' ? 'خپل خوښ پرامپټونه وساتئ' : 'Save your favorites',
      'body': promptGoLanguage.value == 'Pashto' ? 'غوره پرامپټونه په خوښ شویو کې خوندي کړئ او هر وخت یې بېرته پیدا کړئ. خپل پرامپټونه له ملګرو سره د عکس او لینک په ګډون شریک کړئ.' : 'Save your favorite prompts to find them anytime, and share prompts with friends along with their image and app link.',
    },
  ];

  Future<void> _finish() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('promptgo_onboarding_seen', true);
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const OnlineGate()));
  }

  @override
  void dispose() {
    _pages.dispose();
    _flight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final slides = _slides;
    final slide = slides[_index];
    final isPashto = promptGoLanguage.value == 'Pashto';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
          child: Column(
            children: [
              Row(
                children: [
                  promptGoLogo(context, size: 38),
                  const SizedBox(width: 9),
                  const Text('PromptGo', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  const Spacer(),
                  TextButton(
                    onPressed: _finish,
                    child: Text(isPashto ? 'تېرېدل' : 'Skip', style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: slides.length,
                  onPageChanged: (value) => setState(() => _index = value),
                  itemBuilder: (context, i) {
                    final item = slides[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: MediaQuery.of(context).size.height * .39,
                            child: Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.hardEdge,
                              children: [
                                AnimatedBuilder(
                                  animation: _flight,
                                  builder: (context, child) {
                                    final t = _flight.value;
                                    final opacity = t < .12 ? t / .12 : (t > .82 ? (1 - t) / .18 : 1.0);
                                    return Positioned(
                                      left: 18 + (MediaQuery.of(context).size.width - 100) * t,
                                      top: MediaQuery.of(context).size.height * .25 * (1 - t) + 18,
                                      child: Opacity(
                                        opacity: opacity.clamp(0.0, 1.0),
                                        child: Transform.rotate(
                                          angle: -.48,
                                          child: Icon(Icons.send_rounded, size: 34, color: theme.colorScheme.primary.withValues(alpha: .78)),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                Icon(item['icon'] as IconData, size: 104, color: theme.colorScheme.primary),
                              ],
                            ),
                          ),
                          const SizedBox(height: 38),
                          Text(item['title'] as String, textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, height: 1.2, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 14),
                          Text(item['body'] as String, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.65, color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(slides.length, (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: _index == i ? 25 : 8,
                  height: 8,
                  decoration: BoxDecoration(color: _index == i ? theme.colorScheme.primary : theme.colorScheme.outlineVariant, borderRadius: BorderRadius.circular(20)),
                )),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: _index == slides.length - 1
                    ? TweenAnimationBuilder<double>(
                        key: const ValueKey('onboarding_continue_entrance'),
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 750),
                        curve: Curves.easeOutBack,
                        builder: (context, value, child) => Opacity(
                          opacity: value.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, 22 * (1 - value)),
                            child: Transform.scale(scale: .88 + (.12 * value), child: child),
                          ),
                        ),
                        child: FilledButton(
                          onPressed: _finish,
                          style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text('Continue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                              const SizedBox(width: 9),
                              const Icon(Icons.arrow_forward_rounded, size: 19),
                            ],
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PromptGoSplash extends StatefulWidget {
  const PromptGoSplash({super.key});
  @override
  State<PromptGoSplash> createState() => _PromptGoSplashState();
}
class _PromptGoSplashState extends State<PromptGoSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();
  late final Animation<double> _scale = CurvedAnimation(parent: _controller, curve: Curves.elasticOut);
  late final Animation<double> _fade = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1900), () async {
      if (!mounted) return;
      var seen = false;
      try {
        final prefs = await SharedPreferences.getInstance();
        seen = prefs.getBool('promptgo_onboarding_seen') ?? false;
      } catch (_) {}
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => seen ? const OnlineGate() : const PromptGoOnboarding()),
      );
    });
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(body: Center(child: AnimatedBuilder(animation: _controller, builder: (context, _) => FadeTransition(opacity: _fade, child: ScaleTransition(scale: _scale, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(shape: BoxShape.circle, color: Theme.of(context).colorScheme.primaryContainer, boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.primary.withValues(alpha: .25), blurRadius: 35, spreadRadius: 5)]), child: promptGoLogo(context, size: 138)),
      const SizedBox(height: 22),
      const Text('PromptGo', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: .5)),
      const SizedBox(height: 7),
      Text('IDEAS INTO ACTION', style: TextStyle(letterSpacing: 3, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      const SizedBox(height: 30), SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5)),
    ]))))));
  }
}

class _PromptGoShimmer extends StatefulWidget {
  final Widget child;
  const _PromptGoShimmer({required this.child});

  @override
  State<_PromptGoShimmer> createState() => _PromptGoShimmerState();
}

class _PromptGoShimmerState extends State<_PromptGoShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1350))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xff292b38) : const Color(0xffe7e8ef);
    final highlight = dark ? const Color(0xff414456) : const Color(0xfffafaff);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final shift = -1.5 + (_controller.value * 3);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(shift, 0),
            end: Alignment(shift + 1.2, 0),
            colors: [base, highlight, base],
            stops: const [0.25, 0.5, 0.75],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

class _PromptGoSkeletonBlock extends StatelessWidget {
  final double width;
  final double height;
  final double radius;
  const _PromptGoSkeletonBlock({this.width = double.infinity, required this.height, this.radius = 14});

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xff292b38) : const Color(0xffe7e8ef), borderRadius: BorderRadius.circular(radius)),
  );
}

class _PromptGoHomeSkeleton extends StatelessWidget {
  const _PromptGoHomeSkeleton();

  @override
  Widget build(BuildContext context) => _PromptGoShimmer(
    child: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 10), child: _PromptGoSkeletonBlock(height: 166, radius: 24)),
        const Padding(padding: EdgeInsets.fromLTRB(18, 12, 18, 12), child: _PromptGoSkeletonBlock(width: 170, height: 18, radius: 7)),
        SizedBox(height: 105, child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 5,
          separatorBuilder: (_, __) => const SizedBox(width: 13),
          itemBuilder: (_, __) => const Column(children: [
            _PromptGoSkeletonBlock(width: 62, height: 62, radius: 31),
            SizedBox(height: 8),
            _PromptGoSkeletonBlock(width: 58, height: 9, radius: 5),
          ]),
        )),
        const Padding(padding: EdgeInsets.fromLTRB(18, 8, 18, 12), child: _PromptGoSkeletonBlock(width: 130, height: 18, radius: 7)),
        for (var i = 0; i < 4; i++)
          Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: Row(children: [
            const _PromptGoSkeletonBlock(width: 104, height: 112, radius: 17),
            const SizedBox(width: 13),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _PromptGoSkeletonBlock(width: i.isEven ? 150 : 115, height: 13, radius: 6),
              const SizedBox(height: 12),
              const _PromptGoSkeletonBlock(height: 10, radius: 5),
              const SizedBox(height: 7),
              const _PromptGoSkeletonBlock(width: 180, height: 10, radius: 5),
              const SizedBox(height: 14),
              const _PromptGoSkeletonBlock(width: 82, height: 25, radius: 9),
            ])),
          ])),
      ]),
    ),
  );
}

class PromptLibrary extends StatefulWidget {
  const PromptLibrary({super.key});
  @override
  State<PromptLibrary> createState() => _PromptLibraryState();
}
class _PromptLibraryState extends State<PromptLibrary> with WidgetsBindingObserver {
  final searchController = TextEditingController();
  final PageController _latestPageController = PageController(viewportFraction: 0.92);
  Timer? _latestSlideTimer;
  List<Map<String, dynamic>> _latestSliderPosts = [];
  final Set<String> favoriteIds = <String>{};
  StreamSubscription<DatabaseEvent>? _updateSubscription;
  bool _updateScreenShown = false;
  String selectedCategory = 'All';
  bool showFavoritesOnly = false;
  int _itemsToShow = 10;
  bool _appWasBackgrounded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(PromptGoAds.instance.initialize());
    _loadFavorites();
    _updateSubscription = FirebaseDatabase.instance.ref('appUpdate').onValue.listen((event) async {
      if (_updateScreenShown || !mounted || event.snapshot.value is! Map) return;
      final raw = Map<dynamic,dynamic>.from(event.snapshot.value as Map);
      if (raw['forceUpdate'] != true) return;
      try {
        final info = await PackageInfo.fromPlatform();
        final latest = (raw['version'] ?? '1.0.0').toString();
        if (mounted && comparePromptGoVersions(info.version, latest) < 0 && !_updateScreenShown) {
          _updateScreenShown = true;
          final update = raw.map((k,v) => MapEntry(k.toString(),v));
          Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => ForceUpdatePage(update: update)), (route) => false);
        }
      } catch (_) {}
    });
    _latestSlideTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_latestPageController.hasClients || _latestSliderPosts.length < 2) return;
      final current = (_latestPageController.page ?? 0).round();
      _latestPageController.animateToPage((current + 1) % _latestSliderPosts.length, duration: const Duration(milliseconds: 550), curve: Curves.easeInOut);
    });
  }
  Future<void> _loadFavorites() async {
    final prefs = await _safePromptGoPreferences();
    if (!mounted || prefs == null) return;
    final saved = prefs.getStringList('promptgo_favorites') ?? <String>[];
    if (!mounted) return;
    setState(() => favoriteIds.addAll(saved));
  }
  Future<void> _toggleFavorite(String id) async {
    if (!mounted) return;
    setState(() { if (!favoriteIds.add(id)) favoriteIds.remove(id); });
    final prefs = await _safePromptGoPreferences();
    if (prefs == null || !mounted) return;
    try {
      await prefs.setStringList('promptgo_favorites', favoriteIds.toList());
    } catch (e) {
      debugPrint('PromptGo could not save favorites: $e');
    }
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _appWasBackgrounded = true;
    } else if (state == AppLifecycleState.resumed && _appWasBackgrounded) {
      _appWasBackgrounded = false;
      PromptGoAds.instance.showAppOpenIfAvailable();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _latestSlideTimer?.cancel();
    _updateSubscription?.cancel();
    _latestPageController.dispose();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseDatabase.instance.ref('prompts');
    return WillPopScope(onWillPop: () async {
      final leave = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Exit PromptGo?'), content: const Text('Do you want to close the app?'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Exit'))]));
      if (leave == true) SystemNavigator.pop();
      return false;
    }, child: Scaffold(
      drawer: _buildDrawer(context),
      appBar: AppBar(
        toolbarHeight: 66,
        titleSpacing: 18,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [const Text('PromptGo', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, letterSpacing: -.4)), Text('AI PROMPT STUDIO', style: TextStyle(fontSize: 8, letterSpacing: 1.5, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.tertiary))]),
        actions: [IconButton(tooltip: 'Saved prompts', onPressed: () => setState(() { showFavoritesOnly = !showFavoritesOnly; }), icon: Icon(showFavoritesOnly ? Icons.favorite_rounded : Icons.favorite_border_rounded)), const SizedBox(width: 5)],
      ),
      body: StreamBuilder<DatabaseEvent>(
        stream: ref.onValue,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load prompts: ${snapshot.error}')));
          if (!snapshot.hasData) return const _PromptGoHomeSkeleton();
          final raw = snapshot.data!.snapshot.value;
          final List<Map<String, dynamic>> prompts = [];
          if (raw is Map) {
            for (final entry in raw.entries) {
              if (entry.value is! Map) continue;
              final data = Map<dynamic, dynamic>.from(entry.value as Map);
              prompts.add({
                'id': entry.key.toString(),
                'title': (data['title'] ?? 'Untitled').toString(),
                'category': (data['category'] ?? 'Video Prompt').toString(),
                'content': (data['content'] ?? '').toString(),
                'imageUrl': (data['imageUrl'] ?? '').toString(),
                'createdAt': data['createdAt'],
                'isTrending': data['isTrending'] == true,
              });
            }
          }
          prompts.sort((a, b) => (b['createdAt'] is num ? b['createdAt'] as num : 0).compareTo(a['createdAt'] is num ? a['createdAt'] as num : 0));
          _latestSliderPosts = prompts.take(10).toList();
          final query = searchController.text.trim().toLowerCase();
          final visible = prompts.where((p) {
            final created = p['createdAt'] is num ? (p['createdAt'] as num).toInt() : 0;
            final isNew = created > 0 && DateTime.now().millisecondsSinceEpoch - created <= const Duration(days: 7).inMilliseconds;
            final categoryMatch = switch (selectedCategory) {
              'All' => true,
              'New' => isNew,
              'Trending' => p['isTrending'] == true,
              _ => p['category'] == selectedCategory,
            };
            final favoriteMatch = !showFavoritesOnly || favoriteIds.contains(p['id']);
            final searchMatch = query.isEmpty || p.values.any((v) => v.toString().toLowerCase().contains(query));
            return categoryMatch && favoriteMatch && searchMatch;
          }).toList();

          final shownCount = visible.length < _itemsToShow ? visible.length : _itemsToShow;
          return SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _buildLatestPostsSlider(context),
            Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), child: TextField(
              controller: searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search your next idea...', prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: searchController.text.isEmpty ? null : IconButton(onPressed: () { searchController.clear(); setState(() {}); }, icon: const Icon(Icons.close)),
                filled: true, fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: .72),
                contentPadding: const EdgeInsets.symmetric(vertical: 17),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: .18))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: .18))),
              ),
            )),
            StreamBuilder<DatabaseEvent>(
              stream: FirebaseDatabase.instance.ref('categories').onValue,
              builder: (context, categorySnapshot) {
                final images = <String, String>{};
                final rawCategories = categorySnapshot.data?.snapshot.value;
                if (rawCategories is Map) {
                  for (final entry in rawCategories.entries) {
                    if (entry.value is! Map) continue;
                    final data = Map<dynamic, dynamic>.from(entry.value as Map);
                    final name = (data['name'] ?? '').toString().trim();
                    final image = (data['imageUrl'] ?? '').toString().trim();
                    if (name.isNotEmpty && image.isNotEmpty) images[name] = image;
                  }
                }
                final now = DateTime.now().millisecondsSinceEpoch;
                final categoryCounts = <String, int>{
                  'All': prompts.length,
                  'New': prompts.where((p) {
                    final created = p['createdAt'] is num ? (p['createdAt'] as num).toInt() : 0;
                    return created > 0 && now - created <= const Duration(days: 7).inMilliseconds;
                  }).length,
                  'Trending': prompts.where((p) => p['isTrending'] == true).length,
                };
                for (final prompt in prompts) {
                  final categoryName = (prompt['category'] ?? '').toString().trim();
                  if (categoryName.isNotEmpty) {
                    categoryCounts[categoryName] = (categoryCounts[categoryName] ?? 0) + 1;
                  }
                }
                final categoryOrder = <String, int>{};
                if (rawCategories is Map) {
                  for (final entry in rawCategories.entries) {
                    if (entry.value is! Map) continue;
                    final data = Map<dynamic, dynamic>.from(entry.value as Map);
                    final name = (data['name'] ?? '').toString().trim();
                    final order = data['order'];
                    if (name.isNotEmpty && order is num) categoryOrder[name] = order.toInt();
                  }
                }
                final active = prompts.map((p) => (p['category'] ?? '').toString().trim()).where((v) => v.isNotEmpty).toSet().toList()
                  ..sort((a, b) {
                    final byOrder = (categoryOrder[a] ?? 1000000).compareTo(categoryOrder[b] ?? 1000000);
                    return byOrder != 0 ? byOrder : a.toLowerCase().compareTo(b.toLowerCase());
                  });
                final allCategories = <String>['All', 'New', 'Trending', ...active];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                      child: Row(
                        children: [
                          const Expanded(child: Text('Explore categories', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Theme.of(context).colorScheme.surface,
                              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                              builder: (sheetContext) => SafeArea(
                                child: SizedBox(
                                  height: MediaQuery.of(sheetContext).size.height * .78,
                                  child: Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
                                        child: Row(
                                          children: [
                                            const Expanded(child: Text('All categories', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
                                            IconButton(onPressed: () => Navigator.pop(sheetContext), icon: const Icon(Icons.close_rounded)),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: GridView.builder(
                                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                                          itemCount: allCategories.length,
                                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisExtent: 108, crossAxisSpacing: 4, mainAxisSpacing: 8),
                                          itemBuilder: (gridContext, index) {
                                            final category = allCategories[index];
                                            return Center(
                                              child: _buildCategoryCircle(
                                                gridContext,
                                                category,
                                                images[category] ?? '',
                                                selectedCategory == category,
                                                () async {
                                                  Navigator.pop(sheetContext);
                                                  if (category != 'All' && category != 'New' && category != 'Trending') {
                                                    await PromptGoAds.instance.onUserClick();
                                                  }
                                                  if (mounted) setState(() => selectedCategory = category);
                                                },
                                                count: categoryCounts[category] ?? 0,
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                              child: Text('VIEW ALL', style: TextStyle(fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.tertiary)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 102, child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  children: [
                    _buildCategoryCircle(context, 'All', '', selectedCategory == 'All', () => setState(() => selectedCategory = 'All'), count: categoryCounts['All'] ?? 0),
                    _buildCategoryCircle(context, 'New', '', selectedCategory == 'New', () => setState(() => selectedCategory = 'New'), count: categoryCounts['New'] ?? 0),
                    _buildCategoryCircle(context, 'Trending', '', selectedCategory == 'Trending', () => setState(() => selectedCategory = 'Trending'), count: categoryCounts['Trending'] ?? 0),
                    for (final category in active)
                      _buildCategoryCircle(context, category, images[category] ?? '', selectedCategory == category, () async {
                        await PromptGoAds.instance.onUserClick();
                        if (context.mounted) setState(() => selectedCategory = category);
                      }, count: categoryCounts[category] ?? 0),
                  ],
                )),
                  ],
                );
              },
            ),
            _buildAdvertisementSection(context),
            const SizedBox(height: 10),
            visible.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(showFavoritesOnly ? Icons.favorite_border : Icons.search_off, size: 54, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(height: 12),
                  Text(showFavoritesOnly ? 'No favorites yet' : 'No prompts found', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                ]))
              : GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  itemCount: shownCount,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.76),
                  itemBuilder: (context, index) {
                    final p = visible[index];
                    final id = p['id'] as String;
                    final favorite = favoriteIds.contains(id);
                    final imageUrl = (p['imageUrl'] ?? '').toString();
                    return TweenAnimationBuilder<double>(
                      key: ValueKey('prompt_card_$id'),
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: Duration(milliseconds: 420 + (index % 6) * 45),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, child) => Opacity(
                        opacity: value,
                        child: Transform.translate(
                          offset: Offset(0, 22 * (1 - value)),
                          child: Transform.scale(
                            scale: 0.96 + (0.04 * value),
                            child: child,
                          ),
                        ),
                      ),
                      child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () async { await PromptGoAds.instance.onUserClick(); if (context.mounted) _showDetails(context, p); },
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: .13)),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? .18 : .05), blurRadius: 16, offset: const Offset(0, 7))],
                        ),
                        child: Stack(fit: StackFit.expand, children: [
                          if (imageUrl.isNotEmpty)
                            Image.network(imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: const Icon(Icons.image_outlined, size: 42)))
                          else
                            Container(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: const Icon(Icons.auto_awesome_rounded, size: 42)),
                          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0x22000000), Color(0xdd000000)], stops: [0, .48, 1]))),
                          Positioned(left: 10, top: 10, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: .92), borderRadius: BorderRadius.circular(30)), child: Text((p['category'] ?? 'AI PROMPT').toString().toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: .6)))),
                          Positioned(right: 8, top: 7, child: Material(color: Colors.black45, shape: const CircleBorder(), child: IconButton(constraints: const BoxConstraints.tightFor(width: 34, height: 34), padding: EdgeInsets.zero, iconSize: 17, onPressed: () async { await PromptGoAds.instance.onUserClick(); if (context.mounted) _toggleFavorite(id); }, icon: Icon(favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: favorite ? const Color(0xffff5478) : Colors.white)))),
                          Positioned(left: 12, right: 12, bottom: 13, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(p['title'] as String, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white, height: 1.15)),
                            const SizedBox(height: 9),
                            Row(children: [const Icon(Icons.auto_awesome_rounded, size: 13, color: Color(0xff65e3ff)), const SizedBox(width: 5), const Text('VIEW PROMPT', style: TextStyle(fontSize: 9, color: Colors.white70, fontWeight: FontWeight.w900, letterSpacing: 1)), const Spacer(), const Icon(Icons.arrow_outward_rounded, size: 15, color: Colors.white)]),
                          ])),
                        ]),
                      ),
                      ),
                    );
                  },
                ),
            if (visible.length > _itemsToShow) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 28), child: FilledButton.icon(onPressed: () async { await PromptGoAds.instance.onUserClick(); if (mounted) setState(() => _itemsToShow += 10); }, icon: const Icon(Icons.expand_more_rounded), label: const Text('Load 10 more prompts'))),
          ]));
        },
      ),
    ));
  }


  String _formatCategoryCount(int count) {
    if (count < 1000) return count.toString();
    final value = count / 1000;
    return '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)}k';
  }

  Widget _buildCategoryCircle(BuildContext context, String name, String imageUrl, bool selected, VoidCallback onTap, {int count = 0}) {
    final color = Theme.of(context).colorScheme.primary;
    final specialColors = name == 'All'
        ? const [Color(0xFF08C8F8), Color(0xFF8A00F5)]
        : name == 'New'
            ? const [Color(0xFF48F05B), Color(0xFF00AFCB)]
            : name == 'Trending'
                ? const [Color(0xFFFFB800), Color(0xFFFF00A8)]
                : null;
    final icon = name == 'All' ? Icons.grid_view_rounded : name == 'New' ? Icons.fiber_new_rounded : name == 'Trending' ? Icons.local_fire_department_rounded : Icons.auto_awesome_rounded;
    return TweenAnimationBuilder<double>(
      key: ValueKey('category-$name'),
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (context, animation, child) => Opacity(
        opacity: animation,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - animation)),
          child: child,
        ),
      ),
      child: Padding(
      padding: const EdgeInsets.only(right: 9),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 94,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: specialColors != null
                ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: specialColors)
                : selected ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, Theme.of(context).colorScheme.tertiary]) : null,
            color: selected || specialColors != null ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
            border: Border.all(
              color: specialColors != null
                  ? specialColors.first.withValues(alpha: .75)
                  : selected ? Colors.transparent : Theme.of(context).colorScheme.outline.withValues(alpha: .14),
              width: specialColors != null ? 1.3 : 1,
            ),
            boxShadow: specialColors != null
                ? [BoxShadow(color: specialColors.last.withValues(alpha: .30), blurRadius: 13, spreadRadius: 1, offset: const Offset(0, 5))]
                : [],
          ),
          child: Stack(fit: StackFit.expand, children: [
            if (specialColors != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.white.withValues(alpha: .20), Colors.transparent, Colors.black.withValues(alpha: .08)],
                    stops: const [0, .48, 1],
                  ),
                ),
              ),
            if (imageUrl.startsWith('http')) ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network(imageUrl, fit: BoxFit.cover)),
            if (imageUrl.startsWith('http')) DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: Colors.black.withValues(alpha: selected ? .25 : .48))),
            Padding(padding: const EdgeInsets.all(9), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Icon(icon, size: 20, color: imageUrl.startsWith('http') || selected || specialColors != null ? Colors.white : color),
              Text('$name (${_formatCategoryCount(count)})', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: imageUrl.startsWith('http') || selected || specialColors != null ? Colors.white : Theme.of(context).colorScheme.onSurface, fontSize: 11, fontWeight: FontWeight.w900)),
            ])),
          ]),
        ),
      ),
      ),
    );
  }

  Widget _buildAdvertisementSection(BuildContext context) {
    return StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref('appAds').onValue,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.hasError) return const SizedBox.shrink();
        final raw = snapshot.data!.snapshot.value;
        if (raw is! Map) return const SizedBox.shrink();
        final now = DateTime.now().millisecondsSinceEpoch;
        final active = <Map<String,dynamic>>[];
        for (final entry in raw.entries) {
          if (entry.value is! Map) continue;
          final data = Map<dynamic,dynamic>.from(entry.value as Map);
          final start = data['startAt'] is num ? (data['startAt'] as num).toInt() : 0;
          final end = data['endAt'] is num ? (data['endAt'] as num).toInt() : 0;
          if (data['enabled'] == true && start <= now && now < end && (data['imageUrl'] ?? '').toString().isNotEmpty) {
            active.add({'id': entry.key.toString(), 'title': (data['title'] ?? '').toString(), 'imageUrl': data['imageUrl'].toString(), 'description': (data['description'] ?? '').toString(), 'buttonText': (data['buttonText'] ?? 'Open').toString(), 'buttonUrl': (data['buttonUrl'] ?? '').toString(), 'createdAt': data['createdAt'] is num ? data['createdAt'] as num : 0});
          }
        }
        if (active.isEmpty) return const SizedBox.shrink();
        active.sort((a,b) => (b['createdAt'] as num).compareTo(a['createdAt'] as num));
        final ad = active.first;
        return Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 14), child: Card(clipBehavior: Clip.antiAlias, elevation: 2, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(12, 7, 12, 6), child: Row(children: [
            const Icon(Icons.campaign_outlined, size: 15), const SizedBox(width: 6),
            const Text('Sponsored', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .7)),
            const Spacer(),
            if ((ad['title'] as String).isNotEmpty) Flexible(child: Text(ad['title'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11))),
          ])),
          SizedBox(height: 100, width: double.infinity, child: InkWell(onTap: () {
            final uri = Uri.tryParse(ad['buttonUrl'] as String);
            if (uri != null && ['http','https'].contains(uri.scheme)) launchUrl(uri, mode: LaunchMode.externalApplication);
          }, child: Image.network(ad['imageUrl'] as String, width: double.infinity, height: 100, fit: BoxFit.cover, errorBuilder: (_,__,___) => const Center(child: Icon(Icons.broken_image_outlined))))),
          if ((ad['description'] as String).isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(12, 7, 12, 0), child: Text(ad['description'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
          Padding(padding: const EdgeInsets.fromLTRB(12, 7, 12, 10), child: Align(alignment: Alignment.centerRight, child: FilledButton.tonalIcon(onPressed: () {
            final uri = Uri.tryParse(ad['buttonUrl'] as String);
            if (uri != null && ['http','https'].contains(uri.scheme)) launchUrl(uri, mode: LaunchMode.externalApplication);
          }, icon: const Icon(Icons.open_in_new, size: 16), label: Text(ad['buttonText'] as String)))),
        ])));
      },
    );
  }

  Widget _buildLatestPostsSlider(BuildContext context) {
    final posts = _latestSliderPosts;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 10), child: Row(children: [
        const Expanded(child: Text('Featured inspiration', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -.3))),
        Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: .14), borderRadius: BorderRadius.circular(30)), child: Text('LATEST 10', style: TextStyle(fontSize: 9, letterSpacing: .8, fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.primary))),
      ])),
      SizedBox(height: 205, child: posts.isEmpty
        ? Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Container(width: double.infinity, decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)), alignment: Alignment.center, child: const Text('New prompts will appear here')))
        : PageView.builder(
            controller: _latestPageController,
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final p = posts[index];
              final url = (p['imageUrl'] ?? '').toString();
              return Padding(padding: const EdgeInsets.only(right: 10), child: ClipRRect(borderRadius: BorderRadius.circular(22), child: Stack(fit: StackFit.expand, children: [
                if (url.isNotEmpty) Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Theme.of(context).colorScheme.primaryContainer, child: const Icon(Icons.broken_image_outlined))) else Container(color: Theme.of(context).colorScheme.primaryContainer),
                DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .02), Colors.black.withValues(alpha: .18), Colors.black.withValues(alpha: .88)]))),

                Positioned(left: 16, right: 16, bottom: 14, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: const Color(0xff8b5cf6).withValues(alpha: .82), borderRadius: BorderRadius.circular(30)), child: Text((p['category'] ?? '').toString().toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.0))),
                  const SizedBox(height: 4),
                  Text((p['title'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                ])),
              ])));
            },
          )),
    ]);
  }

  Widget _tag(BuildContext context, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onPrimaryContainer)),
  );

  void _viewPromptImage(BuildContext context, String imageUrl) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => PromptImageViewer(imageUrl: imageUrl)));
  }

  void _showDetails(BuildContext context, Map<String, dynamic> p) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => PromptDetailPage(prompt: p)));
  }

  Widget _buildDrawer(BuildContext context) => Drawer(width: 250, child: SafeArea(child: ListView(padding: EdgeInsets.zero, children: [
    ClipRRect(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(25)), child: SizedBox(height: 178, child: Stack(fit: StackFit.expand, children: [
      Image.network('https://www.inbiz.intesasanpaolo.com/content/dam/inbiz/immagini/homepage/emozionali/temporanei/hero-banner_inbiz_awards7.jpg', fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: const Color(0xff10152f))),
      Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x22000000), Color(0xdd080b20)]))),
      Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), borderRadius: BorderRadius.circular(16)), child: promptGoLogo(context, size: 42)), const SizedBox(height: 12), const Text('PromptGo', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)), const Text('Your AI prompt studio', style: TextStyle(color: Colors.white70, fontSize: 11))])),
    ]))),
    ListTile(leading: const Icon(Icons.short_text_rounded), title: const Text('Short Prompts'), subtitle: const Text('Quick prompts with one-tap copy'), onTap: () async { await PromptGoAds.instance.onUserClick(); if (!context.mounted) return; Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const ShortPromptsPage())); }),
    ListTile(leading: const Icon(Icons.settings_outlined), title: Text(pg('Settings')), subtitle: Text(pg('Theme and app preferences')), onTap: () async { await PromptGoAds.instance.onUserClick(); if (!context.mounted) return; Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())); }),
    ListTile(leading: const Icon(Icons.palette_outlined), title: Text(pg('Appearance')), subtitle: Text(pg('Light') + ' • ' + pg('Dark') + ' • ' + pg('Automatic')), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())); }),
    ListTile(leading: const Icon(Icons.favorite_outline), title: Text(pg('Favorites')), onTap: () async { await PromptGoAds.instance.onUserClick(); if (!context.mounted) return; Navigator.pop(context); setState(() => showFavoritesOnly = !showFavoritesOnly); }),
    const Divider(),
    ListTile(leading: const Icon(Icons.person_outline), title: Text(pg('Creator info')), onTap: () async { await PromptGoAds.instance.onUserClick(); if (!context.mounted) return; Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatorInfoPage())); }),
    ListTile(leading: const Icon(Icons.star_outline), title: const Text('Rate on Google Play'), subtitle: const Text('Rate PromptGo on the Play Store'), onTap: () async { await PromptGoAds.instance.onUserClick(); if (!context.mounted) return; Navigator.pop(context); await launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=com.promptgo.safi'), mode: LaunchMode.externalApplication); }),
    ListTile(leading: const Icon(Icons.share_outlined), title: Text(pg('Share app')), onTap: () async { await PromptGoAds.instance.onUserClick(); if (!context.mounted) return; Navigator.pop(context); Share.share('Try PromptGo — an AI prompt library for creative ideas.'); }),
    ListTile(leading: const Icon(Icons.info_outline), title: Text(pg('About')), onTap: () async { await PromptGoAds.instance.onUserClick(); if (!context.mounted) return; Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPromptGoPage())); }),
    ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Privacy Policy'), onTap: () async { await PromptGoAds.instance.onUserClick(); if (!context.mounted) return; Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyPage())); }),
    const Divider(),
    ListTile(leading: const Icon(Icons.exit_to_app), title: Text(pg('Exit')), onTap: () async { Navigator.pop(context); final leave = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Exit PromptGo?'), content: const Text('Do you want to close the app?'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Exit'))])); if (leave == true) SystemNavigator.pop(); }),
  ])));

  void _showSettings(BuildContext context) => showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (ctx) => SafeArea(child: ListView(shrinkWrap: true, children: [
    ListTile(title: Text(pg('Settings'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
    ListTile(leading: const Icon(Icons.language), title: Text(pg('Language')), subtitle: Text(promptGoLanguage.value), onTap: () { Navigator.pop(ctx); _showLanguagePicker(context); }),
    ListTile(leading: const Icon(Icons.brightness_6_outlined), title: Text(pg('Appearance')), subtitle: Text(pg('Choose appearance')), onTap: () { Navigator.pop(ctx); _showThemePicker(context); }),
    ListTile(leading: const Icon(Icons.info_outline), title: Text(pg('About')), subtitle: const Text('PromptGo • Version 1.0.0'), onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPromptGoPage())); }),
  ])));

  void _showLanguagePicker(BuildContext context) => showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (ctx) => SafeArea(child: ListView(shrinkWrap: true, children: [ListTile(title: Text(pg('Choose language'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))), for (final language in promptGoLanguages) RadioListTile<String>(value: language, groupValue: promptGoLanguage.value, title: Text(language), onChanged: (value) async { if (value != null) { promptGoLanguage.value = value; final prefs = await SharedPreferences.getInstance(); await prefs.setString('promptgo_language', value); if (ctx.mounted) Navigator.pop(ctx); } })])));

  void _showThemePicker(BuildContext context) => showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
    Padding(padding: const EdgeInsets.all(16), child: Text(pg('Choose appearance'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
    for (final item in <MapEntry<ThemeMode, String>>[MapEntry(ThemeMode.system, pg('Automatic')), MapEntry(ThemeMode.light, pg('Light')), MapEntry(ThemeMode.dark, pg('Dark'))])
      RadioListTile<ThemeMode>(value: item.key, groupValue: promptGoThemeMode.value, title: Text(item.value), onChanged: (value) { if (value != null) { promptGoThemeMode.value = value; SharedPreferences.getInstance().then((prefs) => prefs.setString('promptgo_theme', value.name)); Navigator.pop(ctx); } }),
    const SizedBox(height: 12),
  ])));
}


class AboutPromptGoPage extends StatelessWidget {
  const AboutPromptGoPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(pg('About'))), body: ListView(padding: const EdgeInsets.all(20), children: [
    Center(child: promptGoLogo(context, size: 76)),
    const SizedBox(height: 10),
    const Center(child: Text('PromptGo', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900))),
    const SizedBox(height: 20),
    Text(pg('App guide'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
    const SizedBox(height: 12),
    Text(pgGuide()),
    const SizedBox(height: 18),
    StreamBuilder<DatabaseEvent>(stream: FirebaseDatabase.instance.ref('appInfo/creator').onValue, builder: (context, snap) {
      final raw = snap.data?.snapshot.value;
      if (raw is! Map) return const SizedBox.shrink();
      final d = Map<dynamic,dynamic>.from(raw);
      final name = (d['name'] ?? '').toString();
      if (name.isEmpty) return const SizedBox.shrink();
      return Card(child: ListTile(leading: const Icon(Icons.person_outline), title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text((d['bio'] ?? '').toString(), maxLines: 3, overflow: TextOverflow.ellipsis)));
    }),
    const SizedBox(height: 12),
    Text(pgContact('Privacy Policy'), style: const TextStyle(fontWeight: FontWeight.w800)),
    Text(pgPrivacySummary()),
    const SizedBox(height: 14), const Text('Version 1.0.0 • Ideas into action', style: TextStyle(fontWeight: FontWeight.w700)),
  ]));
}
class CreatorInfoPage extends StatelessWidget {
  const CreatorInfoPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(pg('Creator info'))), body: StreamBuilder<DatabaseEvent>(
    stream: FirebaseDatabase.instance.ref('appInfo/creator').onValue,
    builder: (context, snap) {
      final raw = snap.data?.snapshot.value;
      final d = raw is Map ? Map<dynamic,dynamic>.from(raw) : <dynamic,dynamic>{};
      final name = (d['name'] ?? 'Sayed Safi').toString();
      final bio = (d['bio'] ?? 'PromptGo creator').toString();
      final image = (d['imageUrl'] ?? '').toString();
      final email = (d['email'] ?? 'noorrahmansayede07@gmail.com').toString();
      final whatsapp = (d['whatsapp'] ?? '+93744864493').toString();
      final extra = (d['extraContact'] ?? '').toString();
      final socialRaw = d['socialLinks'];
      final socials = socialRaw is Map ? Map<dynamic, dynamic>.from(socialRaw) : <dynamic, dynamic>{};
      return ListView(padding: const EdgeInsets.all(22), children: [
        Center(child: ClipRRect(borderRadius: BorderRadius.circular(100), child: image.isNotEmpty ? Image.network(image, width: 150, height: 150, fit: BoxFit.cover, errorBuilder: (_,__,___) => Image.asset('assets/admin.JPG',width:150,height:150,fit:BoxFit.cover)) : Image.asset('assets/admin.JPG', width: 150, height: 150, fit: BoxFit.cover))),
        const SizedBox(height: 18),
        Center(child: Text(name, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900))),
        const SizedBox(height: 14), Text(bio),
        const SizedBox(height: 24),
        if (email.isNotEmpty && d['showEmail'] != false) Card(child: ListTile(leading: const Icon(Icons.email_outlined), title: Text(pgContact('Email')), subtitle: Text(email), onTap: () => launchUrl(Uri.parse('mailto:$email')))),
        if (whatsapp.isNotEmpty && d['showWhatsApp'] != false) Card(child: ListTile(leading: const Icon(Icons.chat_outlined), title: Text(pgContact('WhatsApp')), subtitle: Text(whatsapp), onTap: () => launchUrl(Uri.parse('https://wa.me/${whatsapp.replaceAll(RegExp(r'[^0-9]'), '')}'), mode: LaunchMode.externalApplication))),
        ...socials.entries.where((entry) => entry.value is Map && (entry.value as Map)['enabled'] == true).map((entry) {
          final data = Map<dynamic, dynamic>.from(entry.value as Map);
          final url = (data['url'] ?? '').toString().trim();
          final uri = Uri.tryParse(url);
          if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http') || uri.host.isEmpty) return const SizedBox.shrink();
          final key = entry.key.toString();
          return Card(child: ListTile(leading: Icon(promptGoSocialIcon(key)), title: Text(promptGoSocialLabel(key)), subtitle: Text(url), onTap: () => launchUrl(uri, mode: LaunchMode.externalApplication)));
        }),
        if (extra.isNotEmpty) Card(child: ListTile(leading: const Icon(Icons.contact_phone_outlined), title: Text(pgContact('Other contact')), subtitle: Text(extra))),
      ]);
    },
  ));
}


class ShortPromptsPage extends StatelessWidget {
 const ShortPromptsPage({super.key});
 @override Widget build(BuildContext context){
  final ref=FirebaseDatabase.instance.ref('shortPrompts');
  return Scaffold(appBar:AppBar(title:const Text('Short Prompts')),body:StreamBuilder<DatabaseEvent>(stream:ref.onValue,builder:(context,snap){
   if(snap.hasError)return Center(child:Text('Could not load short prompts: ${snap.error}'));
   if(!snap.hasData)return const _PromptGoShimmer(child: ListView(padding: EdgeInsets.all(14), children: [for (var i = 0; i < 5; i++) Padding(padding: EdgeInsets.only(bottom: 12), child: Row(children: [ _PromptGoSkeletonBlock(width: 92, height: 92, radius: 16), SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [ _PromptGoSkeletonBlock(width: 150, height: 14, radius: 6), SizedBox(height: 10), _PromptGoSkeletonBlock(height: 10, radius: 5), SizedBox(height: 7), _PromptGoSkeletonBlock(width: 180, height: 10, radius: 5) ])) ]))]));
   final raw=snap.data!.snapshot.value;
   if(raw is! Map||raw.isEmpty)return const Center(child:Text('No short prompts available yet.'));
   final entries=raw.entries.where((e)=>e.value is Map).toList();
   entries.sort((a,b){final aa=(a.value as Map)['createdAt'];final bb=(b.value as Map)['createdAt'];return (bb is num?bb:0).compareTo(aa is num?aa:0);});
   return ListView.separated(padding:const EdgeInsets.all(14),itemCount:entries.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(context,i){
    final d=Map<dynamic,dynamic>.from(entries[i].value as Map);final title=(d['title']??'Untitled').toString();final content=(d['content']??'').toString();final imageUrl=(d['imageUrl']??'').toString();
    return Card(clipBehavior:Clip.antiAlias,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     if(imageUrl.startsWith('http')) ...[
      GestureDetector(onTap:()async{await PromptGoAds.instance.onUserClick();if(context.mounted)Navigator.push(context,MaterialPageRoute(builder:(_)=>PromptImageViewer(imageUrl:imageUrl)));},child:ClipRRect(borderRadius:BorderRadius.circular(12),child:SizedBox(height:185,width:double.infinity,child:_imageWithBlurBackground(imageUrl,foregroundFit:BoxFit.contain)))),
      const SizedBox(height:12),
     ],
     Row(children:[Icon(Icons.bolt_rounded,color:Theme.of(context).colorScheme.primary),const SizedBox(width:8),Expanded(child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)))]),
     const SizedBox(height:10),SelectableText(content,style:const TextStyle(height:1.5,fontSize:14)),const SizedBox(height:12),
     Align(alignment:Alignment.centerRight,child:FilledButton.tonalIcon(onPressed:content.isEmpty?null:()async{final earned=await PromptGoAds.instance.showRewarded();if(!earned){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Test ad is not available right now. Check your internet connection and try again.')));return;}await Clipboard.setData(ClipboardData(text:content));await _recordPromptCopy(entries[i].key.toString(),title,isShort:true);if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Short prompt copied')));},icon:const Icon(Icons.copy_rounded,size:18),label:const Text('Copy prompt'))),
    ])));
   });
  }));
 }
}

class PromptImageViewer extends StatefulWidget {
  final String imageUrl;
  const PromptImageViewer({super.key, required this.imageUrl});
  @override
  State<PromptImageViewer> createState() => _PromptImageViewerState();
}

class _PromptImageViewerState extends State<PromptImageViewer> {
  bool _saving = false;

  Future<void> _downloadImage() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final response = await http.get(Uri.parse(widget.imageUrl)).timeout(const Duration(seconds: 45));
      if (response.statusCode < 200 || response.statusCode >= 300 || response.bodyBytes.isEmpty) {
        throw Exception('Image download failed');
      }
      await Gal.putImageBytes(
        response.bodyBytes,
        name: 'PromptGo_${DateTime.now().millisecondsSinceEpoch}',
        album: 'PromptGo',
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Image saved to gallery')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save image: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: const Text('View image'),
      elevation: 0,
      actions: [
        IconButton(
          tooltip: 'Download image',
          onPressed: _saving ? null : _downloadImage,
          icon: _saving
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.download_rounded),
        ),
      ],
    ),
    body: Center(child: InteractiveViewer(minScale: 0.5, maxScale: 5, child: Image.network(widget.imageUrl, fit: BoxFit.contain, width: double.infinity, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white, size: 56)))),
  );
}


class PromptDetailPage extends StatefulWidget {
  final Map<String, dynamic> prompt;
  const PromptDetailPage({super.key, required this.prompt});
  @override
  State<PromptDetailPage> createState() => _PromptDetailPageState();
}
class _PromptDetailPageState extends State<PromptDetailPage> {
  Timer? _typingTimer;
  String _typedText = '';
  bool _typingComplete = false;
  @override
  void initState() { super.initState(); _startTyping(); }
  void _startTyping() {
    final fullText = (widget.prompt['content'] ?? '').toString();
    if (fullText.isEmpty) { _typingComplete = true; return; }
    _typingTimer = Timer.periodic(const Duration(milliseconds: 2), (timer) {
      if (!mounted) { timer.cancel(); return; }
      final nextLength = (_typedText.length + 1).clamp(0, fullText.length).toInt();
      setState(() { _typedText = fullText.substring(0, nextLength); if (nextLength >= fullText.length) { _typingComplete = true; timer.cancel(); } });
    });
  }
  @override
  void dispose() { _typingTimer?.cancel(); super.dispose(); }
  Future<void> _sharePrompt() async {
    final title = (widget.prompt['title'] ?? 'Untitled').toString().trim();
    final promptText = (widget.prompt['content'] ?? '').toString().trim();
    final imageUrl = (widget.prompt['imageUrl'] ?? '').toString().trim();
    const appLink = 'https://play.google.com/store/apps/details?id=com.promptgo.safi';
    final shareText = 'PromptGo — AI Prompt Studio\n\n$title\n\n$promptText\n\nGet PromptGo:\n$appLink';

    try {
      if (imageUrl.startsWith('http')) {
        final response = await http.get(Uri.parse(imageUrl)).timeout(const Duration(seconds: 25));
        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            response.bodyBytes.isNotEmpty) {
          final uri = Uri.tryParse(imageUrl);
          var extension = uri?.pathSegments.isNotEmpty == true
              ? uri!.pathSegments.last.split('.').last.toLowerCase()
              : 'jpg';
          if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
            extension = 'jpg';
          }
          final file = File(
            '${Directory.systemTemp.path}/promptgo_share_${DateTime.now().millisecondsSinceEpoch}.$extension',
          );
          await file.writeAsBytes(response.bodyBytes, flush: true);
          await Share.shareXFiles(
            [XFile(file.path)],
            text: shareText,
            subject: 'PromptGo • $title',
          );
          return;
        }
      }
      await Share.share(shareText, subject: 'PromptGo • $title');
    } catch (e) {
      debugPrint('PromptGo prompt sharing failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not attach the image. Sharing the prompt text instead.')),
      );
      await Share.share(shareText, subject: 'PromptGo • $title');
    }
  }

  Future<void> _useAiApp(String url) async {
    if (!_typingComplete || (widget.prompt['content'] ?? '').toString().isEmpty) return;
    await PromptGoAds.instance.showInterstitialForAi();
    if (!mounted) return;
    final fullText = (widget.prompt['content'] ?? '').toString();
    await Clipboard.setData(ClipboardData(text: fullText));
    await _recordPromptCopy((widget.prompt['id'] ?? '').toString(), (widget.prompt['title'] ?? 'Untitled').toString());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Prompt copied. Paste it into the AI app.')));
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = (widget.prompt['imageUrl'] ?? '').toString();
    final fullText = (widget.prompt['content'] ?? '').toString();
    return Scaffold(
      appBar: AppBar(title: const Text('Prompt studio'), actions: [IconButton(tooltip: 'Share prompt with image', onPressed: _sharePrompt, icon: const Icon(Icons.share_outlined))]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        if (imageUrl.isNotEmpty) GestureDetector(onTap: () async { await PromptGoAds.instance.onUserClick(); if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => PromptImageViewer(imageUrl: imageUrl))); }, child: ClipRRect(borderRadius: BorderRadius.circular(24), child: Container(height: math.min(MediaQuery.of(context).size.height * 0.48, 340), width: double.infinity, color: Theme.of(context).colorScheme.surfaceContainerHighest, alignment: Alignment.center, child: _imageWithBlurBackground(imageUrl, foregroundFit: BoxFit.contain)))),
        const SizedBox(height: 18),
        Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(gradient: LinearGradient(colors: [Theme.of(context).colorScheme.primary.withValues(alpha: .15), Theme.of(context).colorScheme.tertiary.withValues(alpha: .08)]), borderRadius: BorderRadius.circular(22), border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: .16))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(30)), child: Text((widget.prompt['category'] ?? 'AI PROMPT').toString().toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9, letterSpacing: .8, fontWeight: FontWeight.w900))),
          const SizedBox(height: 12), Text((widget.prompt['title'] ?? '').toString(), style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, height: 1.12)),
          const SizedBox(height: 7), Text('Ready-to-use creative prompt', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
        ])),
        const SizedBox(height: 18),
        Row(children: [const Expanded(child: Text('Your prompt', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))), Icon(Icons.auto_awesome_rounded, color: Theme.of(context).colorScheme.tertiary)]),
        const SizedBox(height: 10),
        Container(width: double.infinity, padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(22), border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: .12))), child: SelectableText(_typedText, style: const TextStyle(fontSize: 15, height: 1.75))),
        const SizedBox(height: 10),
      if (!_typingComplete) Row(children: [const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: 9), Text('Preparing prompt...', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))]),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(flex: 5, child: SizedBox(height: 52, child: FilledButton.icon(onPressed: _typingComplete && fullText.isNotEmpty ? () async { final earned = await PromptGoAds.instance.showRewarded(); if (!earned) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Test ad is not available right now. Check your internet connection and try again.'))); return; } await Clipboard.setData(ClipboardData(text: fullText)); await _recordPromptCopy((widget.prompt['id'] ?? '').toString(), (widget.prompt['title'] ?? 'Untitled').toString()); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Prompt copied successfully'))); } : null, icon: const Icon(Icons.copy_rounded, size: 18), label: const Text('Copy')))),
        const SizedBox(width: 7),
        Expanded(flex: 4, child: SizedBox(height: 52, child: OutlinedButton.icon(onPressed: _typingComplete && fullText.isNotEmpty ? () => _useAiApp('https://gemini.google.com/app') : null, icon: const Icon(SimpleIcons.googlegemini, size: 19, color: Color(0xFF8E75B2)), label: const Text('Gemini', style: TextStyle(fontSize: 11))))),
        const SizedBox(width: 7),
        Expanded(flex: 4, child: SizedBox(height: 52, child: OutlinedButton.icon(onPressed: _typingComplete && fullText.isNotEmpty ? () => _useAiApp('https://chatgpt.com/') : null, icon: const Icon(Icons.smart_toy_outlined, size: 19, color: Color(0xFF10A37F)), label: const Text('ChatGPT', style: TextStyle(fontSize: 11))))),
      ]),
    ]));
  }
}


class OnlineGate extends StatefulWidget {
  const OnlineGate({super.key});
  @override
  State<OnlineGate> createState() => _OnlineGateState();
}

class _OnlineGateState extends State<OnlineGate> {
  late Future<bool> _connectionCheck;
  Future<Map<String, dynamic>?>? _updateCheck;

  @override
  void initState() {
    super.initState();
    _connectionCheck = _checkConnection();
  }

  Future<bool> _checkConnection() async {
    try {
      // Wait for background Firebase initialization before using the database.
      await (promptGoFirebaseReady ??= _initializePromptGoFirebase())
          .timeout(const Duration(seconds: 20));
      final connected = await FirebaseDatabase.instance.ref('.info/connected').onValue
          .firstWhere((event) => event.snapshot.value == true)
          .timeout(const Duration(seconds: 20));
      if (connected.snapshot.value == true) {
        await _recordDailyActiveUser();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('PromptGo Firebase connection check failed: $e');
      // Allow the Retry button to attempt Firebase initialization again.
      promptGoFirebaseReady = null;
      return false;
    }
  }

  Future<Map<String, dynamic>?> _requiredUpdate() async {
    try {
      final snapshot = await FirebaseDatabase.instance.ref('appUpdate').get().timeout(const Duration(seconds: 10));
      if (snapshot.value is! Map) return null;
      final data = Map<dynamic, dynamic>.from(snapshot.value as Map);
      if (data['forceUpdate'] != true) return null;
      final packageInfo = await PackageInfo.fromPlatform();
      final latestVersion = (data['version'] ?? '1.0.0').toString();
      if (comparePromptGoVersions(packageInfo.version, latestVersion) >= 0) return null;
      return data.map((key, value) => MapEntry(key.toString(), value));
    } catch (_) {
      return null;
    }
  }

  void _retry() {
    setState(() {
      _updateCheck = null;
      _connectionCheck = _checkConnection();
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return FutureBuilder<bool>(
      future: _connectionCheck,
      builder: (context, connection) {
        if (connection.connectionState != ConnectionState.done) {
          return const Scaffold(body: _PromptGoHomeSkeleton());
        }
        if (connection.data != true) {
          return Scaffold(
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(dark ? 'assets/nol.png' : 'assets/nod.png', height: 210, fit: BoxFit.contain),
                    const SizedBox(height: 18),
                    const Text('Internet connection required', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900), textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    const Text('PromptGo works online only. Connect to the internet, then tap Retry.', textAlign: TextAlign.center),
                    const SizedBox(height: 22),
                    FilledButton.icon(onPressed: _retry, icon: const Icon(Icons.refresh), label: const Text('Retry connection')),
                  ],
                ),
              ),
            ),
          );
        }
        _updateCheck ??= _requiredUpdate();
        return FutureBuilder<Map<String, dynamic>?>(
          future: _updateCheck,
          builder: (context, update) {
            if (update.connectionState != ConnectionState.done) {
              return const Scaffold(body: _PromptGoHomeSkeleton());
            }
            final requiredUpdate = update.data;
            if (requiredUpdate != null) return ForceUpdatePage(update: requiredUpdate);
            return const PromptLibrary();
          },
        );
      },
    );
  }
}

class ForceUpdatePage extends StatelessWidget {
  final Map<String, dynamic> update;

  const ForceUpdatePage({super.key, required this.update});

  @override
  Widget build(BuildContext context) {
    final url = (update['apkUrl'] ?? '').toString();
    final version = (update['version'] ?? '').toString();
    final releaseNotes = (update['releaseNotes'] ?? '').toString();

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(Theme.of(context).brightness == Brightness.dark ? 'assets/upl.png' : 'assets/upd.png', height: 190, fit: BoxFit.contain),
                const SizedBox(height: 18),
                const Text(
                  'Update required',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                Text(
                  'Version $version is required to continue.',
                  textAlign: TextAlign.center,
                ),
                if (releaseNotes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(releaseNotes, textAlign: TextAlign.center),
                  ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: url.startsWith('https://')
                        ? () => launchUrl(
                              Uri.parse(url),
                              mode: LaunchMode.externalApplication,
                            )
                        : null,
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Download update'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final accentOptions = <MapEntry<String, Color>>[
      const MapEntry('Purple', Color(0xff6750a4)), const MapEntry('Blue', Color(0xff1565c0)),
      const MapEntry('Teal', Color(0xff00897b)), const MapEntry('Orange', Color(0xffef6c00)),
    ];
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    Widget heading(String title, IconData icon) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Row(children: [Icon(icon, size: 19, color: accent), const SizedBox(width: 9), Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900))]),
    );
    return Scaffold(
      appBar: AppBar(title: Text(pg('Settings'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        Container(height: 164, decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: [BoxShadow(color: accent.withValues(alpha: .22), blurRadius: 22, offset: const Offset(0, 10))],
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xff171b3b), Color(0xff45318b), Color(0xff087f9d)]),
        ), child: Stack(children: [
          Positioned(right: -12, top: -25, child: Icon(Icons.auto_awesome_rounded, size: 150, color: Colors.white.withValues(alpha: .08))),
          Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.tune_rounded, color: Colors.white, size: 27)),
            const SizedBox(height: 13), const Text('Make it yours', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 3), const Text('Customize your PromptGo experience', style: TextStyle(color: Colors.white70, fontSize: 12)),
          ])),
        ])),
        heading(pg('Language'), Icons.language_rounded),
        Card(elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: .55))),
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: Row(children: [
            Container(width: 42, height: 42, decoration: BoxDecoration(color: accent.withValues(alpha: .10), borderRadius: BorderRadius.circular(13)), child: Icon(Icons.translate_rounded, color: accent)),
            const SizedBox(width: 13), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pg('Choose language'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              DropdownButtonHideUnderline(child: DropdownButton<String>(value: promptGoLanguages.contains(promptGoLanguage.value) ? promptGoLanguage.value : promptGoLanguages.first, isExpanded: true,
                items: promptGoLanguages.map((v) => DropdownMenuItem(value: v, child: Text(v, style: const TextStyle(fontSize: 14)))).toList(),
                onChanged: (v) async { if (v == null) return; promptGoLanguage.value = v; final p = await _safePromptGoPreferences(); if (p != null) await p.setString('promptgo_language', v); },
              )),
            ])),
          ]))),
        heading(pg('Appearance'), Icons.dark_mode_rounded),
        Card(elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: .55))),
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: Row(children: [
            Container(width: 42, height: 42, decoration: BoxDecoration(color: accent.withValues(alpha: .10), borderRadius: BorderRadius.circular(13)), child: Icon(Icons.brightness_6_rounded, color: accent)),
            const SizedBox(width: 13), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pg('Choose appearance'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              DropdownButtonHideUnderline(child: DropdownButton<ThemeMode>(value: promptGoThemeMode.value, isExpanded: true,
                items: [DropdownMenuItem(value: ThemeMode.system, child: Text(pg('Automatic'))), DropdownMenuItem(value: ThemeMode.light, child: Text(pg('Light'))), DropdownMenuItem(value: ThemeMode.dark, child: Text(pg('Dark')))],
                onChanged: (v) async { if (v == null) return; promptGoThemeMode.value = v; final p = await _safePromptGoPreferences(); if (p != null) await p.setString('promptgo_theme', v.name); },
              )),
            ])),
          ]))),
        heading('Accent color', Icons.palette_rounded),
        Card(elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: .55))),
          child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Choose your favorite color', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)), const SizedBox(height: 15),
            Wrap(spacing: 10, runSpacing: 10, children: accentOptions.map((entry) {
              final selected = promptGoAccent.value.value == entry.value.value;
              return InkWell(borderRadius: BorderRadius.circular(15), onTap: () async {
                promptGoAccent.value = entry.value; final p = await _safePromptGoPreferences(); if (p != null) await p.setInt('promptgo_accent', entry.value.value);
              }, child: AnimatedContainer(duration: const Duration(milliseconds: 180), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: entry.value.withValues(alpha: selected ? .16 : .07), borderRadius: BorderRadius.circular(15), border: Border.all(color: selected ? entry.value : theme.colorScheme.outlineVariant, width: selected ? 2 : 1)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [CircleAvatar(radius: 9, backgroundColor: entry.value), const SizedBox(width: 8), Text(entry.key, style: TextStyle(fontWeight: selected ? FontWeight.w900 : FontWeight.w600)), if (selected) ...[const SizedBox(width: 6), Icon(Icons.check_circle_rounded, size: 16, color: entry.value)]]),
              ));
            }).toList()),
          ]))),
        heading('More', Icons.more_horiz_rounded),
        Card(elevation: 0, clipBehavior: Clip.antiAlias, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: .55))),
          child: Column(children: [
            ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: Container(width: 42, height: 42, decoration: BoxDecoration(color: accent.withValues(alpha: .10), borderRadius: BorderRadius.circular(13)), child: Icon(Icons.privacy_tip_outlined, color: accent)),
              title: Text(pgContact('Privacy Policy'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)), subtitle: const Text('How your information is handled', style: TextStyle(fontSize: 11)),
              trailing: const Icon(Icons.chevron_right_rounded), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()))),
            Divider(height: 1, indent: 70, color: theme.colorScheme.outlineVariant.withValues(alpha: .55)),
            ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: Container(width: 42, height: 42, decoration: BoxDecoration(color: accent.withValues(alpha: .10), borderRadius: BorderRadius.circular(13)), child: Icon(Icons.info_outline_rounded, color: accent)),
              title: Text(pg('About'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)), subtitle: const Text('Learn more about PromptGo', style: TextStyle(fontSize: 11)),
              trailing: const Icon(Icons.chevron_right_rounded), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPromptGoPage()))),
          ])),
        const SizedBox(height: 20),
        Center(child: Text('PROMPTGO  •  IDEAS INTO ACTION', style: TextStyle(fontSize: 9, letterSpacing: 1.4, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurfaceVariant))),
      ]),
    );
  }
}

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  Widget _section(String heading, String body) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(heading, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
      const SizedBox(height: 6),
      Text(body, style: const TextStyle(height: 1.55)),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy Policy')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('PromptGo Privacy Policy', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      const Text('Effective date: November 4, 2026'),
      _section('1. About PromptGo', 'PromptGo is an online AI prompt library. You can browse prompt posts, save favorites on your device, receive optional new-post notifications, and view creator information. PromptGo does not require you to create an account.'),
      _section('2. Information and data', 'Favorites, selected language, theme, and accent-color preferences are stored locally on your device. When notifications are enabled, Push notification services may process device registration data so that new-post notifications can be delivered. Firebase services may also process technical connection, delivery, and diagnostic information needed to operate the database and notifications. PromptGo does not ask for your precise location, contacts, photos, or microphone access for ordinary browsing.'),
      _section('3. How data is used', 'Data is used to display prompt content and creator details from Firebase Realtime Database, check whether an app update is required, remember your local preferences, deliver notifications if you allow them, and request and display Google AdMob advertisements. PromptGo displays advertisements provided by Google AdMob, including interstitial and rewarded ads. Google may process device identifiers, IP address, ad interactions, and related technical information to deliver, measure, and protect advertising.'),
      _section('4. Service providers and sharing', 'PromptGo uses Firebase Realtime Database and Google Mobile Ads (AdMob) to display advertising. Google may use information collected by its advertising services in accordance with Google\'s advertising and privacy policies. Advertising personalization and consent choices may depend on your region and device settings. These services are provided by Google and process information under Google and Firebase terms and privacy documentation. PromptGo does not sell personal information. If you tap an email, WhatsApp, website, or social-media link, your device opens that third-party service; that service then handles your information under its own privacy policy. Prompt images may be hosted on external websites and are retrieved from those hosts when displayed.'),
      _section('5. Retention and deletion', 'Favorites and preferences remain on your device until you clear the app data or uninstall PromptGo. Notification delivery data is handled by Firebase according to its service operation and retention rules. PromptGo does not maintain a user account in the app. For questions or requests concerning information handled by the developer, contact the email address below.'),
      _section('6. Security', 'PromptGo uses HTTPS connections for supported online services. No internet transmission or storage system can be guaranteed to be completely secure, but access to the app database and administrative tools is restricted by the project security configuration.'),
      _section('7. Children', 'PromptGo is a general-purpose prompt library and is not designed to knowingly collect personal information from children under 13. If you believe a child has provided personal information to the developer, contact us so the matter can be reviewed.'),
      _section('8. Your choices', 'You can change notification permissions in Android settings, clear locally stored app data, or uninstall the app. You can choose whether to open any creator or social-media contact link.'),
      _section('9. Changes to this policy', 'This policy may be updated if PromptGo features, data practices, or legal requirements change. The latest effective date will be shown in this policy.'),
      _section('10. Contact', 'Developer: Sayed Safi\nEmail: noorrahmansayede07@gmail.com'),
      const SizedBox(height: 20),
      const Text('Google Privacy Policy: https://policies.google.com/privacy'),
      const Text('Firebase Privacy and Security: https://firebase.google.com/support/privacy'),
    ]),
  );
}
