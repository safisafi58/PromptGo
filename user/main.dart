import 'dart:async';
import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:supabase_flutter/supabase_flutter.dart';



class PromptGoAds with WidgetsBindingObserver {
  PromptGoAds._();
  static final PromptGoAds instance = PromptGoAds._();

  static const String bannerId = 'ca-app-pub-4662993198213260/1557636894';
  static const String interstitialId = 'ca-app-pub-4662993198213260/4898116103';
  static const String rewardedId = 'ca-app-pub-4662993198213260/8861411846';
  static const String appOpenId = 'ca-app-pub-4662993198213260/2734987196';

  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  AppOpenAd? _appOpen;
  DateTime? _appOpenLoadedAt;
  DateTime? _lastInterstitialAt;
  bool _initialized = false;
  bool _consentFinished = false;
  final Completer<bool> _ready = Completer<bool>();
  Future<bool> get ready => _ready.future;
  bool _showingAppOpen = false;
  bool _wasBackgrounded = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    if (!Platform.isAndroid) {
      _ready.complete(false);
      return;
    }
    try {
      await MobileAds.instance.initialize();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          ConsentForm.loadAndShowConsentFormIfRequired((error) {
            if (error != null) debugPrint('PromptGo consent form: $error');
            _finishConsent();
          });
        },
        (error) {
          debugPrint('PromptGo consent update failed: $error');
          _finishConsent();
        },
      );
    } catch (e) {
      debugPrint('PromptGo AdMob initialization failed: $e');
      _finishConsent();
    }
  }

  Future<void> _finishConsent() async {
    if (_consentFinished) return;
    _consentFinished = true;
    var allowed = false;
    try {
      allowed = await ConsentInformation.instance.canRequestAds();
    } catch (e) {
      debugPrint('PromptGo consent status unavailable: $e');
    }
    if (allowed) {
      WidgetsBinding.instance.addObserver(this);
      _loadInterstitial();
      _loadRewarded();
      _loadAppOpen();
    }
    if (!_ready.isCompleted) _ready.complete(allowed);
  }

  void _loadInterstitial() {
    if (!Platform.isAndroid) return;
    InterstitialAd.load(
      adUnitId: interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (error) {
          _interstitial = null;
          debugPrint('PromptGo interstitial failed: $error');
        },
      ),
    );
  }

  void showInterstitialIfReady() {
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    final now = DateTime.now();
    if (_lastInterstitialAt != null &&
        now.difference(_lastInterstitialAt!) < const Duration(seconds: 90)) {
      return;
    }
    _interstitial = null;
    _lastInterstitialAt = now;
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }

  void _loadRewarded() {
    if (!Platform.isAndroid) return;
    RewardedAd.load(
      adUnitId: rewardedId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewarded = ad,
        onAdFailedToLoad: (error) {
          _rewarded = null;
          debugPrint('PromptGo rewarded failed: $error');
        },
      ),
    );
  }

  void showRewarded({required void Function(RewardItem reward) onEarned}) {
    final ad = _rewarded;
    if (ad == null) {
      _loadRewarded();
      return;
    }
    _rewarded = null;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadRewarded();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _loadRewarded();
      },
    );
    ad.show(onUserEarnedReward: (_, reward) {
      onEarned(reward);
    });
  }

  void _loadAppOpen() {
    if (!Platform.isAndroid) return;
    AppOpenAd.load(
      adUnitId: appOpenId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpen = ad;
          _appOpenLoadedAt = DateTime.now();
        },
        onAdFailedToLoad: (error) {
          _appOpen = null;
          _appOpenLoadedAt = null;
          debugPrint('PromptGo app-open failed: $error');
        },
      ),
    );
  }

  void _showAppOpenIfReady() {
    if (!_wasBackgrounded || _showingAppOpen) return;
    final ad = _appOpen;
    final loadedAt = _appOpenLoadedAt;
    if (ad == null || loadedAt == null ||
        DateTime.now().difference(loadedAt) > const Duration(hours: 4)) {
      _appOpen = null;
      _appOpenLoadedAt = null;
      _loadAppOpen();
      return;
    }
    _wasBackgrounded = false;
    _appOpen = null;
    _appOpenLoadedAt = null;
    _showingAppOpen = true;
    ad.fullScreenContentCallback = FullScreenContentCallback<AppOpenAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _showingAppOpen = false;
        _loadAppOpen();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _showingAppOpen = false;
        _loadAppOpen();
      },
    );
    ad.show();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _wasBackgrounded = true;
    } else if (state == AppLifecycleState.resumed) {
      _showAppOpenIfReady();
    }
  }
}

class PromptGoBannerAd extends StatefulWidget {
  const PromptGoBannerAd({super.key});
  @override
  State<PromptGoBannerAd> createState() => _PromptGoBannerAdState();
}

class _PromptGoBannerAdState extends State<PromptGoBannerAd> {
  BannerAd? _banner;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    PromptGoAds.instance.ready.then((allowed) {
      if (allowed && mounted) _loadBanner();
    });
  }

  void _loadBanner() {
    final ad = BannerAd(
      adUnitId: PromptGoAds.bannerId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _banner = ad as BannerAd;
            _loaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          debugPrint('PromptGo banner failed: $error');
        },
      ),
    );
    ad.load();
  }

  @override
  void dispose() {
    _banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _banner;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: SizedBox(
          width: ad.size.width.toDouble(),
          height: ad.size.height.toDouble(),
          child: AdWidget(ad: ad),
        ),
      ),
    );
  }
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
    'Pashto':'PromptGo د پرامپټونو، جوړونکي معلوماتو او اپډېټ لپاره له Supabase سره نښلي. اپ یوازې آنلاین کار کوي او د نوو پوسټونو خبرتیاوې اختیاري دي.',
    'Persian':'PromptGo برای نمایش پرامپت‌ها، اطلاعات سازنده و به‌روزرسانی‌ها به Firebase متصل می‌شود. برنامه فقط آنلاین کار می‌کند و اعلان‌های پست‌های جدید اختیاری است.',
    'Dari':'PromptGo برای نمایش پرامپت‌ها، معلومات سازنده و به‌روزرسانی‌ها به Firebase وصل می‌شود. برنامه تنها آنلاین کار می‌کند و اطلاعیه‌های پست تازه اختیاری است.',
    'Urdu':'PromptGo پرامپٹس، تخلیق کار کی معلومات اور اپ ڈیٹس دکھانے کے لیے Firebase سے جڑتا ہے۔ ایپ صرف آن لائن کام کرتی ہے اور نئی پوسٹس کی اطلاعات اختیاری ہیں۔',
    'Arabic':'يتصل PromptGo بخدمة Firebase لعرض المطالبات ومعلومات المنشئ والتحديثات. يعمل التطبيق عبر الإنترنت فقط، وإشعارات المنشورات الجديدة اختيارية.',
    'English':'PromptGo connects to Firebase to display prompts, creator information and app updates. The app works online only, and new-post notifications are optional.',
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


const supabaseUrl = 'https://evaammherpizsntcbzbf.supabase.co';
const supabasePublishableKey = 'sb_publishable_ZYPPNKKdKoi2-_gMiIl-cw_nJ87SQCZ';


class DataSnapshot { final dynamic value; const DataSnapshot(this.value); }
class DatabaseEvent { final DataSnapshot snapshot; const DatabaseEvent(this.snapshot); }
class _PromptGoServerValue {
  const _PromptGoServerValue();
  static const timestamp = '__PROMPTGO_SERVER_TIMESTAMP__';
}
typedef ServerValue = _PromptGoServerValue;

class PromptGoDatabase {
  PromptGoDatabase._();
  static final instance = PromptGoDatabase._();
  DatabaseReference ref(String path) => DatabaseReference(path);
}
class DatabaseReference {
  final String path;
  final String? rowId;
  final bool isPush;
  DatabaseReference(this.path, {this.rowId, this.isPush = false});
  DatabaseReference child(String id) => DatabaseReference(path, rowId: id);
  DatabaseReference push() => DatabaseReference(path, isPush: true);
  dynamic get _client => Supabase.instance.client;
  String get _table => switch (path) {
    'prompts' => 'prompts', 'shortPrompts' => 'short_prompts', 'appAds' => 'app_ads',
    'appInfo/creator' => 'app_config', 'appUpdate' => 'app_update',
    _ => throw StateError('Unknown PromptGo data path: $path'),
  };
  List<String> get _primaryKey => switch (_table) {
    'app_config' => ['config_key'], 'app_update' => ['singleton'], _ => ['id'],
  };
  Stream<DatabaseEvent> get onValue => _client.from(_table).stream(primaryKey: _primaryKey).map((rows) {
    final filtered = rows.where((row) {
      if (path == 'appInfo/creator') return row['config_key'] == 'creator';
      if (rowId != null) return row['id']?.toString() == rowId;
      return true;
    }).toList();
    dynamic value;
    if (path == 'appInfo/creator') value = filtered.isEmpty ? null : filtered.first['config_value'];
    else if (path == 'appUpdate' || rowId != null) value = filtered.isEmpty ? null : _toLegacy(filtered.first);
    else value = <String, dynamic>{for (final row in filtered) (row['id'] ?? row['singleton'] ?? row['config_key']).toString(): _toLegacy(row)};
    return DatabaseEvent(DataSnapshot(value));
  });
  Map<String, dynamic> _toLegacy(Map<String, dynamic> row) {
    final out = Map<String, dynamic>.from(row);
    const reverse = {'image_url':'imageUrl','is_trending':'isTrending','source_type':'sourceType','telegram_url':'telegramUrl','created_at':'createdAt','updated_at':'updatedAt','start_at':'startAt','end_at':'endAt','button_text':'buttonText','button_url':'buttonUrl','apk_url':'apkUrl','release_notes':'releaseNotes','force_update':'forceUpdate'};
    for (final e in reverse.entries) { if (row.containsKey(e.key)) { var v=row[e.key]; if (['created_at','updated_at','start_at','end_at'].contains(e.key) && v != null) v=DateTime.tryParse(v.toString())?.millisecondsSinceEpoch ?? v; out[e.value]=v; } }
    return out;
  }
  Map<String,dynamic> _toDatabase(Map<dynamic,dynamic> input) {
    const aliases={'imageUrl':'image_url','isTrending':'is_trending','sourceType':'source_type','telegramUrl':'telegram_url','createdAt':'created_at','updatedAt':'updated_at','startAt':'start_at','endAt':'end_at','buttonText':'button_text','buttonUrl':'button_url','apkUrl':'apk_url','releaseNotes':'release_notes','forceUpdate':'force_update'};
    final out=<String,dynamic>{};
    for(final e in input.entries){final k=e.key.toString();var v=e.value;if(v==_PromptGoServerValue.timestamp)v=DateTime.now().toUtc().toIso8601String();if(['createdAt','updatedAt','startAt','endAt'].contains(k)&&v is num)v=DateTime.fromMillisecondsSinceEpoch(v.toInt(),isUtc:true).toIso8601String();out[aliases[k]??k]=v;}
    return out;
  }
  Future<void> set(dynamic value) async {
    if(path=='appInfo/creator'){await _client.from('app_config').upsert({'config_key':'creator','config_value':value,'updated_at':DateTime.now().toUtc().toIso8601String()});return;}
    if(path=='appUpdate'){await _client.from('app_update').upsert({'singleton':true,..._toDatabase(Map<dynamic,dynamic>.from(value as Map))});return;}
    final data=_toDatabase(Map<dynamic,dynamic>.from(value as Map));
    if(isPush) await _client.from(_table).insert(data);
    else if(rowId!=null) await _client.from(_table).update(data).eq('id',rowId!);
    else await _client.from(_table).upsert(data);
  }
  Future<void> update(Map<dynamic,dynamic> value) async {
    if(path=='appInfo/creator'){await _client.from('app_config').upsert({'config_key':'creator','config_value':value,'updated_at':DateTime.now().toUtc().toIso8601String()});return;}
    if(path=='appUpdate'){await _client.from('app_update').upsert({'singleton':true,..._toDatabase(value)});return;}
    if(rowId==null) throw StateError('Record id required for $path');
    await _client.from(_table).update(_toDatabase(value)).eq('id',rowId!);
  }
  Future<void> remove() async { if(rowId==null) throw StateError('Record id required'); await _client.from(_table).delete().eq('id',rowId!); }
  Future<DataSnapshot> get() async {
    final rows=await _client.from(_table).select();
    final filtered=(rows as List).where((r){if(path=='appInfo/creator')return r['config_key']=='creator';if(rowId!=null)return r['id']?.toString()==rowId;return true;}).toList();
    if(path=='appInfo/creator')return DataSnapshot(filtered.isEmpty?null:filtered.first['config_value']);
    if(path=='appUpdate'||rowId!=null)return DataSnapshot(filtered.isEmpty?null:_toLegacy(Map<String,dynamic>.from(filtered.first)));
    return DataSnapshot({for(final r in filtered)(r['id']??r['singleton']??r['config_key']).toString():_toLegacy(Map<String,dynamic>.from(r))});
  }
}
Future<String> uploadPromptGoImage(String localPath,String folder) async {
  final file=File(localPath); final ext=localPath.contains('.')?localPath.split('.').last.toLowerCase():'jpg';
  final safe=RegExp(r'^[a-z0-9]{2,5} = <String>[
  'All', 'Short Prompts', 'New', 'Trending', 'Video Prompt', 'Kids', 'DP Maker',
  'Game', 'Cinematic', 'Anime & Cartoon',
  'Drawing and sketch', 'Photo Editing', 'Logo Design', 'Products',
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  unawaited(PromptGoAds.instance.initialize());
  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('promptgo_theme') ?? 'system';
  promptGoLanguage.value = prefs.getString('promptgo_language') ?? 'English';
  promptGoThemeMode.value = savedTheme == 'dark' ? ThemeMode.dark : savedTheme == 'light' ? ThemeMode.light : ThemeMode.system;
  final savedAccent = prefs.getInt('promptgo_accent');
  if (savedAccent != null) promptGoAccent.value = Color(savedAccent);
  runApp(const PromptGoUser());
}


ThemeData promptGoTheme({required bool dark, required Color seed}) {
  final base = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    tertiary: const Color(0xff00d4ff),
    surface: dark ? const Color(0xff15182b) : const Color(0xfffbfaff),
  );
  final glass = dark ? const Color(0xff252943).withValues(alpha: .76) : Colors.white.withValues(alpha: .82);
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
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: edge, width: 1),
      ),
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
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: ZoomPageTransitionsBuilder(),
      TargetPlatform.linux: ZoomPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    }),
  );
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
    Future.delayed(const Duration(milliseconds: 1900), () {
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const OnlineGate()));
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

class PromptLibrary extends StatefulWidget {
  const PromptLibrary({super.key});
  @override
  State<PromptLibrary> createState() => _PromptLibraryState();
}
class _PromptLibraryState extends State<PromptLibrary> {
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

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _updateSubscription = PromptGoDatabase.instance.ref('appUpdate').onValue.listen((event) async {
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
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => favoriteIds.addAll(prefs.getStringList('promptgo_favorites') ?? []));
  }
  Future<void> _toggleFavorite(String id) async {
    setState(() { if (!favoriteIds.add(id)) favoriteIds.remove(id); });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('promptgo_favorites', favoriteIds.toList());
  }
  @override
  void dispose() {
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
        title: const Text('PromptGo', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          IconButton(tooltip: 'Favorites', onPressed: () => setState(() => showFavoritesOnly = !showFavoritesOnly), icon: Icon(showFavoritesOnly ? Icons.favorite : Icons.favorite_border)),
        ],
      ),
      body: StreamBuilder<DatabaseEvent>(
        stream: ref.onValue,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load prompts: ${snapshot.error}')));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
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
            Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: TextField(
              controller: searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search prompts...', prefixIcon: const Icon(Icons.search),
                suffixIcon: searchController.text.isEmpty ? null : IconButton(onPressed: () { searchController.clear(); setState(() {}); }, icon: const Icon(Icons.close)),
                filled: true, fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            )),
            SizedBox(height: 46, child: ListView.separated(
              scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: promptCategories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = promptCategories[index];
                return ChoiceChip(label: Text(category), selected: selectedCategory == category, onSelected: (_) {
                  if (category == 'Short Prompts') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const ShortPromptsPage()));
                  } else {
                    setState(() => selectedCategory = category);
                    PromptGoAds.instance.showInterstitialIfReady();
                  }
                });
              },
            )),
            _buildAdvertisementSection(context),
            const PromptGoBannerAd(),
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
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.82),
                  itemBuilder: (context, index) {
                    final p = visible[index];
                    final id = p['id'] as String;
                    final favorite = favoriteIds.contains(id);
                    final imageUrl = (p['imageUrl'] ?? '').toString();
                    return Card(clipBehavior: Clip.antiAlias, child: InkWell(onTap: () => _showDetails(context, p), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Stack(fit: StackFit.expand, children: [
                        if (imageUrl.isNotEmpty) Container(color: Theme.of(context).colorScheme.surfaceContainerHighest, alignment: Alignment.center, child: Image.network(imageUrl, width: double.infinity, height: double.infinity, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined))) else Container(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: const Icon(Icons.image_outlined, size: 42)),
                        Positioned(right: 4, top: 4, child: CircleAvatar(backgroundColor: Colors.black45, radius: 17, child: IconButton(padding: EdgeInsets.zero, iconSize: 18, onPressed: () => _toggleFavorite(id), icon: Icon(favorite ? Icons.favorite : Icons.favorite_border, color: Colors.white)))),
                      ])),
                      Padding(padding: const EdgeInsets.fromLTRB(10, 9, 10, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p['title'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)), const SizedBox(height: 5), Text(p['category'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.primary))])),
                    ]))); 
                  },
                ),
            if (visible.length > _itemsToShow) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 28), child: FilledButton.icon(onPressed: () => setState(() => _itemsToShow += 10), icon: const Icon(Icons.expand_more_rounded), label: const Text('Load 10 more prompts'))),
          ]));
        },
      ),
    ));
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
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: Row(children: [
        const Expanded(child: Text('Latest posts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
        Text('Latest 10', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ])),
      SizedBox(height: 184, child: posts.isEmpty
        ? Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Container(width: double.infinity, decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)), alignment: Alignment.center, child: const Text('New prompts will appear here')))
        : PageView.builder(
            controller: _latestPageController,
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final p = posts[index];
              final url = (p['imageUrl'] ?? '').toString();
              return Padding(padding: const EdgeInsets.only(right: 10), child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Stack(fit: StackFit.expand, children: [
                if (url.isNotEmpty) Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Theme.of(context).colorScheme.primaryContainer)) else Container(color: Theme.of(context).colorScheme.primaryContainer),
                DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: 0.02), Colors.black.withValues(alpha: 0.78)]))),
                Positioned(left: 16, right: 16, bottom: 14, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((p['category'] ?? '').toString().toUpperCase(), style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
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

  Widget _buildDrawer(BuildContext context) => Drawer(child: SafeArea(child: ListView(padding: EdgeInsets.zero, children: [
    UserAccountsDrawerHeader(margin: EdgeInsets.zero, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, image: const DecorationImage(image: AssetImage('assets/caver.JPG'), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Colors.black38, BlendMode.darken))), accountName: const Text('PromptGo', style: TextStyle(fontWeight: FontWeight.w900)), accountEmail: const Text('AI Prompt Library'), currentAccountPicture: Padding(padding: const EdgeInsets.all(5), child: promptGoLogo(context, size: 52))),
    ListTile(leading: const Icon(Icons.short_text_rounded), title: const Text('Short Prompts'), subtitle: const Text('Quick prompts with one-tap copy'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const ShortPromptsPage())); }),
    ListTile(leading: const Icon(Icons.settings_outlined), title: Text(pg('Settings')), subtitle: Text(pg('Theme and app preferences')), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())); }),
    ListTile(leading: const Icon(Icons.palette_outlined), title: Text(pg('Appearance')), subtitle: Text(pg('Light') + ' • ' + pg('Dark') + ' • ' + pg('Automatic')), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())); }),
    ListTile(leading: const Icon(Icons.favorite_outline), title: Text(pg('Favorites')), onTap: () { Navigator.pop(context); setState(() => showFavoritesOnly = !showFavoritesOnly); }),
    const Divider(),
    ListTile(leading: const Icon(Icons.person_outline), title: Text(pg('Creator info')), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatorInfoPage())); }),
    ListTile(leading: const Icon(Icons.star_outline), title: const Text('Rate on Google Play'), subtitle: const Text('Rate PromptGo on the Play Store'), onTap: () async { Navigator.pop(context); await launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=com.promptgo.safi'), mode: LaunchMode.externalApplication); }),
    ListTile(leading: const Icon(Icons.share_outlined), title: Text(pg('Share app')), onTap: () { Navigator.pop(context); Share.share('Try PromptGo — an AI prompt library for creative ideas.'); }),
    ListTile(leading: const Icon(Icons.info_outline), title: Text(pg('About')), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPromptGoPage())); }),
    ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Privacy Policy'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyPage())); }),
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
   if(!snap.hasData)return const Center(child:CircularProgressIndicator());
   final raw=snap.data!.snapshot.value;
   if(raw is! Map||raw.isEmpty)return const Center(child:Text('No short prompts available yet.'));
   final entries=raw.entries.where((e)=>e.value is Map).toList();
   entries.sort((a,b){final aa=(a.value as Map)['createdAt'];final bb=(b.value as Map)['createdAt'];return (bb is num?bb:0).compareTo(aa is num?aa:0);});
   return ListView.separated(padding:const EdgeInsets.all(14),itemCount:entries.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(context,i){
    final d=Map<dynamic,dynamic>.from(entries[i].value as Map);final title=(d['title']??'Untitled').toString();final content=(d['content']??'').toString();final imageUrl=(d['imageUrl']??'').toString();
    return Card(clipBehavior:Clip.antiAlias,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     if(imageUrl.startsWith('http')) ...[
      GestureDetector(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>PromptImageViewer(imageUrl:imageUrl))),child:ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.network(imageUrl,height:185,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox(height:100,child:Center(child:Icon(Icons.broken_image_outlined)))))),
      const SizedBox(height:12),
     ],
     Row(children:[Icon(Icons.bolt_rounded,color:Theme.of(context).colorScheme.primary),const SizedBox(width:8),Expanded(child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)))]),
     const SizedBox(height:10),SelectableText(content,style:const TextStyle(height:1.5,fontSize:14)),const SizedBox(height:12),
     Align(alignment:Alignment.centerRight,child:FilledButton.tonalIcon(onPressed:content.isEmpty?null:()async{await Clipboard.setData(ClipboardData(text:content));if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Short prompt copied')));},icon:const Icon(Icons.copy_rounded,size:18),label:const Text('Copy prompt'))),
    ])));
   });
  }));
 }
}

class PromptImageViewer extends StatelessWidget {
  final String imageUrl;
  const PromptImageViewer({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('View image'), elevation: 0),
    body: Center(child: InteractiveViewer(minScale: 0.5, maxScale: 5, child: Image.network(imageUrl, fit: BoxFit.contain, width: double.infinity, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white, size: 56)))),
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
    _typingTimer = Timer.periodic(const Duration(milliseconds: 18), (timer) {
      if (!mounted) { timer.cancel(); return; }
      final nextLength = (_typedText.length + 1).clamp(0, fullText.length).toInt();
      setState(() { _typedText = fullText.substring(0, nextLength); if (nextLength >= fullText.length) { _typingComplete = true; timer.cancel(); } });
    });
  }
  @override
  void dispose() { _typingTimer?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final imageUrl = (widget.prompt['imageUrl'] ?? '').toString();
    final fullText = (widget.prompt['content'] ?? '').toString();
    return Scaffold(appBar: AppBar(title: const Text('Prompt details')), body: ListView(padding: const EdgeInsets.all(16), children: [
      if (imageUrl.isNotEmpty) GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromptImageViewer(imageUrl: imageUrl))), child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Container(width: double.infinity, color: Theme.of(context).colorScheme.surfaceContainerHighest, alignment: Alignment.center, child: ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.62), child: Image.network(imageUrl, width: double.infinity, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(height: 180, child: Icon(Icons.broken_image_outlined, size: 48))))))),
      const SizedBox(height: 18),
      Text((widget.prompt['category'] ?? '').toString(), style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6), Text((widget.prompt['title'] ?? '').toString(), style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
      const SizedBox(height: 20),
      Container(width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)), child: SelectableText(_typedText, style: const TextStyle(fontSize: 16, height: 1.7))),
      const SizedBox(height: 10),
      if (!_typingComplete) Row(children: [const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: 9), Text('Preparing prompt...', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))]),
      const SizedBox(height: 18),
      SizedBox(height: 52, child: FilledButton.icon(onPressed: _typingComplete && fullText.isNotEmpty ? () async { await Clipboard.setData(ClipboardData(text: fullText)); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Prompt copied successfully'))); } : null, icon: const Icon(Icons.copy_rounded), label: const Text('Copy prompt'))),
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
      final dns = await InternetAddress.lookup('google.com').timeout(const Duration(seconds: 6));
      if (dns.isEmpty || dns.first.rawAddress.isEmpty) return false;
      await FirebaseDatabase.instance.ref('.info/connected').onValue
          .firstWhere((event) => event.snapshot.value == true)
          .timeout(const Duration(seconds: 10));
      return true;
    } catch (_) {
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
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
      const MapEntry('Purple', Color(0xff6750a4)),
      const MapEntry('Blue', Color(0xff1565c0)),
      const MapEntry('Teal', Color(0xff00897b)),
      const MapEntry('Orange', Color(0xffef6c00)),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(pg('Settings'))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(pg('Language'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 9),
          DropdownButtonFormField<String>(
            initialValue: promptGoLanguage.value,
            isExpanded: true,
            decoration: InputDecoration(labelText: pg('Choose language'), border: const OutlineInputBorder()),
            items: promptGoLanguages.map((language) => DropdownMenuItem(value: language, child: Text(language))).toList(),
            onChanged: (value) async {
              if (value == null) return;
              promptGoLanguage.value = value;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('promptgo_language', value);
            },
          ),
          const SizedBox(height: 26),
          Text(pg('Appearance'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 9),
          DropdownButtonFormField<ThemeMode>(
            initialValue: promptGoThemeMode.value,
            isExpanded: true,
            decoration: InputDecoration(labelText: pg('Choose appearance'), border: const OutlineInputBorder()),
            items: [
              DropdownMenuItem(value: ThemeMode.system, child: Text(pg('Automatic'))),
              DropdownMenuItem(value: ThemeMode.light, child: Text(pg('Light'))),
              DropdownMenuItem(value: ThemeMode.dark, child: Text(pg('Dark'))),
            ],
            onChanged: (value) async {
              if (value == null) return;
              promptGoThemeMode.value = value;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('promptgo_theme', value.name);
            },
          ),
          const SizedBox(height: 26),
          const Text('Accent color', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 9),
          DropdownButtonFormField<int>(
            initialValue: promptGoAccent.value.value,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Choose accent color', border: OutlineInputBorder()),
            items: accentOptions.map((entry) => DropdownMenuItem(
              value: entry.value.value,
              child: Row(children: [
                CircleAvatar(radius: 10, backgroundColor: entry.value),
                const SizedBox(width: 10),
                Text(entry.key),
              ]),
            )).toList(),
            onChanged: (value) async {
              if (value == null) return;
              promptGoAccent.value = Color(value);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setInt('promptgo_accent', value);
            },
          ),
          const SizedBox(height: 24),
          ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: Text(pgContact('Privacy Policy')), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()))),
          ListTile(leading: const Icon(Icons.info_outline), title: Text(pg('About')), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPromptGoPage()))),
        ],
      ),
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
      Card(child: ListTile(
        leading: const Icon(Icons.privacy_tip_outlined),
        title: const Text('Advertising privacy choices'),
        subtitle: const Text('Review or change your Google advertising consent choices.'),
        onTap: () => ConsentForm.showPrivacyOptionsForm((error) {
          if (error != null) debugPrint('PromptGo privacy options: $error');
        }),
      )),
      const SizedBox(height: 8),
      const Text('Effective date: November 4, 2026'),
      _section('1. About PromptGo', 'PromptGo is an online AI prompt library. You can browse prompt posts, save favorites on your device, receive optional new-post notifications, and view creator information. PromptGo does not require you to create an account.'),
      _section('2. Information and data', 'Favorites, selected language, theme, and accent-color preferences are stored locally on your device. When notifications are enabled, Firebase Cloud Messaging may process a device registration token so that new-post notifications can be delivered. Firebase services may also process technical connection, delivery, and diagnostic information needed to operate the database and notifications. PromptGo does not ask for your precise location, contacts, photos, or microphone access for ordinary browsing.'),
      _section('3. How data is used', 'Data is used to display prompt content and creator details from Firebase Realtime Database, check whether an app update is required, remember your local preferences, deliver notifications if you allow them, and request and display Google AdMob advertisements. PromptGo displays advertisements provided by Google AdMob, including banner, interstitial, rewarded, and app-open ads. Google may process device identifiers, IP address, ad interactions, and related technical information to deliver, measure, and protect advertising.'),
      _section('4. Service providers and sharing', 'PromptGo uses Google Firebase services, including Firebase Realtime Database and Firebase Cloud Messaging, and Google Mobile Ads (AdMob) to display advertising. Google may use information collected by its advertising services in accordance with Google\'s advertising and privacy policies. Advertising personalization and consent choices may depend on your region and device settings. These services are provided by Google and process information under Google and Firebase terms and privacy documentation. PromptGo does not sell personal information. If you tap an email, WhatsApp, website, or social-media link, your device opens that third-party service; that service then handles your information under its own privacy policy. Prompt images may be hosted on external websites and are retrieved from those hosts when displayed.'),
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
).hasMatch(ext)?ext:'jpg';
  final path='\${folder}/\${DateTime.now().microsecondsSinceEpoch}.\${safe}';
  final storage=Supabase.instance.client.storage.from('promptgo-media');
  await storage.upload(path,file); return storage.getPublicUrl(path);
}

const promptCategories = <String>[
  'All', 'Short Prompts', 'New', 'Trending', 'Video Prompt', 'Kids', 'DP Maker',
  'Game', 'Cinematic', 'Anime & Cartoon',
  'Drawing and sketch', 'Photo Editing', 'Logo Design', 'Products',
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  unawaited(PromptGoAds.instance.initialize());
  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('promptgo_theme') ?? 'system';
  promptGoLanguage.value = prefs.getString('promptgo_language') ?? 'English';
  promptGoThemeMode.value = savedTheme == 'dark' ? ThemeMode.dark : savedTheme == 'light' ? ThemeMode.light : ThemeMode.system;
  final savedAccent = prefs.getInt('promptgo_accent');
  if (savedAccent != null) promptGoAccent.value = Color(savedAccent);
  runApp(const PromptGoUser());
}


ThemeData promptGoTheme({required bool dark, required Color seed}) {
  final base = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    tertiary: const Color(0xff00d4ff),
    surface: dark ? const Color(0xff15182b) : const Color(0xfffbfaff),
  );
  final glass = dark ? const Color(0xff252943).withValues(alpha: .76) : Colors.white.withValues(alpha: .82);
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
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: edge, width: 1),
      ),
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
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: ZoomPageTransitionsBuilder(),
      TargetPlatform.linux: ZoomPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    }),
  );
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
    Future.delayed(const Duration(milliseconds: 1900), () {
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const OnlineGate()));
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

class PromptLibrary extends StatefulWidget {
  const PromptLibrary({super.key});
  @override
  State<PromptLibrary> createState() => _PromptLibraryState();
}
class _PromptLibraryState extends State<PromptLibrary> {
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

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _updateSubscription = PromptGoDatabase.instance.ref('appUpdate').onValue.listen((event) async {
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
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => favoriteIds.addAll(prefs.getStringList('promptgo_favorites') ?? []));
  }
  Future<void> _toggleFavorite(String id) async {
    setState(() { if (!favoriteIds.add(id)) favoriteIds.remove(id); });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('promptgo_favorites', favoriteIds.toList());
  }
  @override
  void dispose() {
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
        title: const Text('PromptGo', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          IconButton(tooltip: 'Favorites', onPressed: () => setState(() => showFavoritesOnly = !showFavoritesOnly), icon: Icon(showFavoritesOnly ? Icons.favorite : Icons.favorite_border)),
        ],
      ),
      body: StreamBuilder<DatabaseEvent>(
        stream: ref.onValue,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load prompts: ${snapshot.error}')));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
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
            Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: TextField(
              controller: searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search prompts...', prefixIcon: const Icon(Icons.search),
                suffixIcon: searchController.text.isEmpty ? null : IconButton(onPressed: () { searchController.clear(); setState(() {}); }, icon: const Icon(Icons.close)),
                filled: true, fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            )),
            SizedBox(height: 46, child: ListView.separated(
              scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: promptCategories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = promptCategories[index];
                return ChoiceChip(label: Text(category), selected: selectedCategory == category, onSelected: (_) {
                  if (category == 'Short Prompts') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const ShortPromptsPage()));
                  } else {
                    setState(() => selectedCategory = category);
                    PromptGoAds.instance.showInterstitialIfReady();
                  }
                });
              },
            )),
            _buildAdvertisementSection(context),
            const PromptGoBannerAd(),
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
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.82),
                  itemBuilder: (context, index) {
                    final p = visible[index];
                    final id = p['id'] as String;
                    final favorite = favoriteIds.contains(id);
                    final imageUrl = (p['imageUrl'] ?? '').toString();
                    return Card(clipBehavior: Clip.antiAlias, child: InkWell(onTap: () => _showDetails(context, p), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Stack(fit: StackFit.expand, children: [
                        if (imageUrl.isNotEmpty) Container(color: Theme.of(context).colorScheme.surfaceContainerHighest, alignment: Alignment.center, child: Image.network(imageUrl, width: double.infinity, height: double.infinity, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined))) else Container(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: const Icon(Icons.image_outlined, size: 42)),
                        Positioned(right: 4, top: 4, child: CircleAvatar(backgroundColor: Colors.black45, radius: 17, child: IconButton(padding: EdgeInsets.zero, iconSize: 18, onPressed: () => _toggleFavorite(id), icon: Icon(favorite ? Icons.favorite : Icons.favorite_border, color: Colors.white)))),
                      ])),
                      Padding(padding: const EdgeInsets.fromLTRB(10, 9, 10, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p['title'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)), const SizedBox(height: 5), Text(p['category'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.primary))])),
                    ]))); 
                  },
                ),
            if (visible.length > _itemsToShow) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 28), child: FilledButton.icon(onPressed: () => setState(() => _itemsToShow += 10), icon: const Icon(Icons.expand_more_rounded), label: const Text('Load 10 more prompts'))),
          ]));
        },
      ),
    ));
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
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: Row(children: [
        const Expanded(child: Text('Latest posts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
        Text('Latest 10', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ])),
      SizedBox(height: 184, child: posts.isEmpty
        ? Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Container(width: double.infinity, decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)), alignment: Alignment.center, child: const Text('New prompts will appear here')))
        : PageView.builder(
            controller: _latestPageController,
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final p = posts[index];
              final url = (p['imageUrl'] ?? '').toString();
              return Padding(padding: const EdgeInsets.only(right: 10), child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Stack(fit: StackFit.expand, children: [
                if (url.isNotEmpty) Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Theme.of(context).colorScheme.primaryContainer)) else Container(color: Theme.of(context).colorScheme.primaryContainer),
                DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: 0.02), Colors.black.withValues(alpha: 0.78)]))),
                Positioned(left: 16, right: 16, bottom: 14, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((p['category'] ?? '').toString().toUpperCase(), style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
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

  Widget _buildDrawer(BuildContext context) => Drawer(child: SafeArea(child: ListView(padding: EdgeInsets.zero, children: [
    UserAccountsDrawerHeader(margin: EdgeInsets.zero, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, image: const DecorationImage(image: AssetImage('assets/caver.JPG'), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Colors.black38, BlendMode.darken))), accountName: const Text('PromptGo', style: TextStyle(fontWeight: FontWeight.w900)), accountEmail: const Text('AI Prompt Library'), currentAccountPicture: Padding(padding: const EdgeInsets.all(5), child: promptGoLogo(context, size: 52))),
    ListTile(leading: const Icon(Icons.short_text_rounded), title: const Text('Short Prompts'), subtitle: const Text('Quick prompts with one-tap copy'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const ShortPromptsPage())); }),
    ListTile(leading: const Icon(Icons.settings_outlined), title: Text(pg('Settings')), subtitle: Text(pg('Theme and app preferences')), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())); }),
    ListTile(leading: const Icon(Icons.palette_outlined), title: Text(pg('Appearance')), subtitle: Text(pg('Light') + ' • ' + pg('Dark') + ' • ' + pg('Automatic')), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())); }),
    ListTile(leading: const Icon(Icons.favorite_outline), title: Text(pg('Favorites')), onTap: () { Navigator.pop(context); setState(() => showFavoritesOnly = !showFavoritesOnly); }),
    const Divider(),
    ListTile(leading: const Icon(Icons.person_outline), title: Text(pg('Creator info')), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatorInfoPage())); }),
    ListTile(leading: const Icon(Icons.star_outline), title: const Text('Rate on Google Play'), subtitle: const Text('Rate PromptGo on the Play Store'), onTap: () async { Navigator.pop(context); await launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=com.promptgo.safi'), mode: LaunchMode.externalApplication); }),
    ListTile(leading: const Icon(Icons.share_outlined), title: Text(pg('Share app')), onTap: () { Navigator.pop(context); Share.share('Try PromptGo — an AI prompt library for creative ideas.'); }),
    ListTile(leading: const Icon(Icons.info_outline), title: Text(pg('About')), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPromptGoPage())); }),
    ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Privacy Policy'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyPage())); }),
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
   if(!snap.hasData)return const Center(child:CircularProgressIndicator());
   final raw=snap.data!.snapshot.value;
   if(raw is! Map||raw.isEmpty)return const Center(child:Text('No short prompts available yet.'));
   final entries=raw.entries.where((e)=>e.value is Map).toList();
   entries.sort((a,b){final aa=(a.value as Map)['createdAt'];final bb=(b.value as Map)['createdAt'];return (bb is num?bb:0).compareTo(aa is num?aa:0);});
   return ListView.separated(padding:const EdgeInsets.all(14),itemCount:entries.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(context,i){
    final d=Map<dynamic,dynamic>.from(entries[i].value as Map);final title=(d['title']??'Untitled').toString();final content=(d['content']??'').toString();final imageUrl=(d['imageUrl']??'').toString();
    return Card(clipBehavior:Clip.antiAlias,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     if(imageUrl.startsWith('http')) ...[
      GestureDetector(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>PromptImageViewer(imageUrl:imageUrl))),child:ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.network(imageUrl,height:185,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox(height:100,child:Center(child:Icon(Icons.broken_image_outlined)))))),
      const SizedBox(height:12),
     ],
     Row(children:[Icon(Icons.bolt_rounded,color:Theme.of(context).colorScheme.primary),const SizedBox(width:8),Expanded(child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)))]),
     const SizedBox(height:10),SelectableText(content,style:const TextStyle(height:1.5,fontSize:14)),const SizedBox(height:12),
     Align(alignment:Alignment.centerRight,child:FilledButton.tonalIcon(onPressed:content.isEmpty?null:()async{await Clipboard.setData(ClipboardData(text:content));if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Short prompt copied')));},icon:const Icon(Icons.copy_rounded,size:18),label:const Text('Copy prompt'))),
    ])));
   });
  }));
 }
}

class PromptImageViewer extends StatelessWidget {
  final String imageUrl;
  const PromptImageViewer({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('View image'), elevation: 0),
    body: Center(child: InteractiveViewer(minScale: 0.5, maxScale: 5, child: Image.network(imageUrl, fit: BoxFit.contain, width: double.infinity, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white, size: 56)))),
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
    _typingTimer = Timer.periodic(const Duration(milliseconds: 18), (timer) {
      if (!mounted) { timer.cancel(); return; }
      final nextLength = (_typedText.length + 1).clamp(0, fullText.length).toInt();
      setState(() { _typedText = fullText.substring(0, nextLength); if (nextLength >= fullText.length) { _typingComplete = true; timer.cancel(); } });
    });
  }
  @override
  void dispose() { _typingTimer?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final imageUrl = (widget.prompt['imageUrl'] ?? '').toString();
    final fullText = (widget.prompt['content'] ?? '').toString();
    return Scaffold(appBar: AppBar(title: const Text('Prompt details')), body: ListView(padding: const EdgeInsets.all(16), children: [
      if (imageUrl.isNotEmpty) GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromptImageViewer(imageUrl: imageUrl))), child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Container(width: double.infinity, color: Theme.of(context).colorScheme.surfaceContainerHighest, alignment: Alignment.center, child: ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.62), child: Image.network(imageUrl, width: double.infinity, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(height: 180, child: Icon(Icons.broken_image_outlined, size: 48))))))),
      const SizedBox(height: 18),
      Text((widget.prompt['category'] ?? '').toString(), style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6), Text((widget.prompt['title'] ?? '').toString(), style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
      const SizedBox(height: 20),
      Container(width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)), child: SelectableText(_typedText, style: const TextStyle(fontSize: 16, height: 1.7))),
      const SizedBox(height: 10),
      if (!_typingComplete) Row(children: [const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: 9), Text('Preparing prompt...', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))]),
      const SizedBox(height: 18),
      SizedBox(height: 52, child: FilledButton.icon(onPressed: _typingComplete && fullText.isNotEmpty ? () async { await Clipboard.setData(ClipboardData(text: fullText)); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Prompt copied successfully'))); } : null, icon: const Icon(Icons.copy_rounded), label: const Text('Copy prompt'))),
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
      final dns = await InternetAddress.lookup('google.com').timeout(const Duration(seconds: 6));
      if (dns.isEmpty || dns.first.rawAddress.isEmpty) return false;
      await FirebaseDatabase.instance.ref('.info/connected').onValue
          .firstWhere((event) => event.snapshot.value == true)
          .timeout(const Duration(seconds: 10));
      return true;
    } catch (_) {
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
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
      const MapEntry('Purple', Color(0xff6750a4)),
      const MapEntry('Blue', Color(0xff1565c0)),
      const MapEntry('Teal', Color(0xff00897b)),
      const MapEntry('Orange', Color(0xffef6c00)),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(pg('Settings'))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(pg('Language'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 9),
          DropdownButtonFormField<String>(
            initialValue: promptGoLanguage.value,
            isExpanded: true,
            decoration: InputDecoration(labelText: pg('Choose language'), border: const OutlineInputBorder()),
            items: promptGoLanguages.map((language) => DropdownMenuItem(value: language, child: Text(language))).toList(),
            onChanged: (value) async {
              if (value == null) return;
              promptGoLanguage.value = value;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('promptgo_language', value);
            },
          ),
          const SizedBox(height: 26),
          Text(pg('Appearance'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 9),
          DropdownButtonFormField<ThemeMode>(
            initialValue: promptGoThemeMode.value,
            isExpanded: true,
            decoration: InputDecoration(labelText: pg('Choose appearance'), border: const OutlineInputBorder()),
            items: [
              DropdownMenuItem(value: ThemeMode.system, child: Text(pg('Automatic'))),
              DropdownMenuItem(value: ThemeMode.light, child: Text(pg('Light'))),
              DropdownMenuItem(value: ThemeMode.dark, child: Text(pg('Dark'))),
            ],
            onChanged: (value) async {
              if (value == null) return;
              promptGoThemeMode.value = value;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('promptgo_theme', value.name);
            },
          ),
          const SizedBox(height: 26),
          const Text('Accent color', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 9),
          DropdownButtonFormField<int>(
            initialValue: promptGoAccent.value.value,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Choose accent color', border: OutlineInputBorder()),
            items: accentOptions.map((entry) => DropdownMenuItem(
              value: entry.value.value,
              child: Row(children: [
                CircleAvatar(radius: 10, backgroundColor: entry.value),
                const SizedBox(width: 10),
                Text(entry.key),
              ]),
            )).toList(),
            onChanged: (value) async {
              if (value == null) return;
              promptGoAccent.value = Color(value);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setInt('promptgo_accent', value);
            },
          ),
          const SizedBox(height: 24),
          ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: Text(pgContact('Privacy Policy')), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()))),
          ListTile(leading: const Icon(Icons.info_outline), title: Text(pg('About')), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPromptGoPage()))),
        ],
      ),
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
      Card(child: ListTile(
        leading: const Icon(Icons.privacy_tip_outlined),
        title: const Text('Advertising privacy choices'),
        subtitle: const Text('Review or change your Google advertising consent choices.'),
        onTap: () => ConsentForm.showPrivacyOptionsForm((error) {
          if (error != null) debugPrint('PromptGo privacy options: $error');
        }),
      )),
      const SizedBox(height: 8),
      const Text('Effective date: November 4, 2026'),
      _section('1. About PromptGo', 'PromptGo is an online AI prompt library. You can browse prompt posts, save favorites on your device, receive optional new-post notifications, and view creator information. PromptGo does not require you to create an account.'),
      _section('2. Information and data', 'Favorites, selected language, theme, and accent-color preferences are stored locally on your device. When notifications are enabled, Firebase Cloud Messaging may process a device registration token so that new-post notifications can be delivered. Firebase services may also process technical connection, delivery, and diagnostic information needed to operate the database and notifications. PromptGo does not ask for your precise location, contacts, photos, or microphone access for ordinary browsing.'),
      _section('3. How data is used', 'Data is used to display prompt content and creator details from Firebase Realtime Database, check whether an app update is required, remember your local preferences, deliver notifications if you allow them, and request and display Google AdMob advertisements. PromptGo displays advertisements provided by Google AdMob, including banner, interstitial, rewarded, and app-open ads. Google may process device identifiers, IP address, ad interactions, and related technical information to deliver, measure, and protect advertising.'),
      _section('4. Service providers and sharing', 'PromptGo uses Google Firebase services, including Firebase Realtime Database and Firebase Cloud Messaging, and Google Mobile Ads (AdMob) to display advertising. Google may use information collected by its advertising services in accordance with Google\'s advertising and privacy policies. Advertising personalization and consent choices may depend on your region and device settings. These services are provided by Google and process information under Google and Firebase terms and privacy documentation. PromptGo does not sell personal information. If you tap an email, WhatsApp, website, or social-media link, your device opens that third-party service; that service then handles your information under its own privacy policy. Prompt images may be hosted on external websites and are retrieved from those hosts when displayed.'),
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
