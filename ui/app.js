/* WinPulse Studio v7.0 — Sovereign Edition Frontend Controller
 * Pure Vanilla ES2020, Zero External Dependencies, Zero Inline Event Handlers (Strict CSP script-src 'self').
 */
(() => {
  'use strict';

  // 1. Session Handshake — exchange the one-time launch nonce for an HttpOnly cookie.
  // The nonce lives only in location.hash (never sent to the server as part of the URL),
  // and no bearer token is ever embedded in the HTML.
  async function ensureSession() {
    const params = new URLSearchParams((location.hash || '').replace(/^#/, ''));
    const nonce = params.get('wp') || '';
    if (!nonce) return;
    try {
      const res = await fetch('/api/session', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ Nonce: nonce }),
        credentials: 'same-origin',
        cache: 'no-store'
      });
      if (!res.ok) throw new Error('session exchange failed');
      history.replaceState(null, '', location.pathname + location.search);
    } catch {
      // Keep the hash only on failure so the user can reopen from the tray.
    }
  }

  // 2. Bilingual I18N Dictionary (100% Arabic RTL & English LTR parity)
  const I18N = {
    ar: {
      brandSub: 'الجيل الجديد v9.1',
      grpOverview: 'القيادة والتحليل', grpTune: 'الأداء والتنظيف', grpControl: 'التحكم والأمان',
      hubMission: 'مركز القيادة', hubAdvisor: 'المستشار والبرهان', hubPerf: 'محرك الأداء',
      hubStorage: 'التخزين والتنظيف', hubApps: 'التطبيقات والواجهة', hubGaming: 'الألعاب والشبكة',
      hubMonitor: 'الخدمات والمراقبة', hubSecurity: 'الأمان، الذكاء والخزنة',
      srvConnecting: 'جاري الاتصال...', srvConnected: 'محرك C# متصل', srvOffline: 'المحرك غير متصل',
      cmdkHint: 'بحث وأوامر سريعة', btnRefresh: 'تحديث', btnShutdown: 'إيقاف', btnRetry: 'إعادة المحاولة',
      btnDismiss: 'إخفاء', btnGoAdvisor: 'افتح المستشار', btnCancel: 'إلغاء', btnConfirm: 'تأكيد',
      offlineBanner: 'انقطع الاتصال بالمحرك المحلي WinPulse — أعد تشغيل البرنامج أو اضغط إعادة المحاولة.',
      noadminBanner: 'البرنامج يعمل بصلاحيات محدودة (بدون مسؤول) — بعض التعديلات والخدمات تتطلب تشغيل كمسؤول (Run as Administrator).',
      rebootBanner: 'تتطلب بعض التغييرات الأخيرة (النواة / MSI / Pagefile) إعادة تشغيل ويندوز لتفعيلها بالكامل.',
      ms1: 'لقطة الأمان التلقائية جاهزة', ms2: 'راجع التوصيات وكاشف الخرافات', ms3: 'قارن الأداء قبل/بعد واحفظ PDF',
      healthScore: 'مؤشر صحة النظام', heroTitle: 'لوحة القيادة اللحظية — Native C# Core',
      liveModeLbl: 'وضع التشغيل الفوري:', pilPerf: 'الأداء', pilSec: 'الأمان', pilStor: 'التخزين', pilDetox: 'نقاء النظام',
      kpiCpu: 'المعالج (CPU)', kpiRam: 'الذاكرة (RAM)', kpiDisk: 'نشاط القرص', kpiProcs: 'العمليات والطاقة',
      ramStackTitle: 'توزيع ضغط الذاكرة الحقيقي (Active · Standby · Free)',
      btnPurgeStandby: 'تصفير كاش Standby فوراً (ISLC)', btnTrimRam: 'تخفيف Working Sets',
      lblActiveRam: 'نشط (Active):', lblStandbyRam: 'احتياطي (Standby Cache):', lblFreeRam: 'فارغ (Free):',
      profilesTitle: 'الحزم الذكية بضغطة زر (محمية بحراس العتاد و Anti-Cheat)', profilesGuard: 'Auto-Backup + Vanguard Safe',
      profSafe: 'الوضع الآمن (Safe)', profSafeDesc: 'توازن مثالي: خصوصية + تحديثات أمنية + خدمات آمنة.',
      profRevival: 'إنعاش الأجهزة الضعيفة (Revival)', profRevivalDesc: 'أقصى توفير للرام 4-8GB وتخفيف الرسوميات والإقلاع.',
      profGaming: 'الألعاب والأداء الأقصى (Gaming)', profGamingDesc: 'أولوية معالج وشبكة و GameDVR مع حماية Vanguard/HVCI.',
      profPrivacy: 'درع الخصوصية الكامل (Privacy)', profPrivacyDesc: 'إيقاف التتبع والإعلانات والذكاء الاصطناعي والتجارب المخصصة.',
      drivesTitle: 'الأقراص والمساحات', topProcsTitle: 'أعلى العمليات استهلاكاً للرام',
      thProcess: 'العملية', thRam: 'الرام', thCpu: 'المعالج', thStage: 'المرحلة', thTime: 'الوقت',
      thScore: 'الصحة', thSvcs: 'الخدمات', thDiskRW: 'القرص W/R', thKind: 'النوع', thName: 'الاسم',
      thDelay: 'التأخير', thAction: 'إجراء', thSource: 'المصدر', thStatus: 'الحالة', thFile: 'الملف',
      thSize: 'الحجم', thPassword: 'كلمة المرور', thTier: 'التصنيف', thDesc: 'الوصف والتوصية',
      thPriority: 'الأولوية', thTarget: 'الهدف', thRisk: 'المخاطرة', thUndo: 'تراجع ذري',
      subRecs: 'التوصيات الذكية', subDetox: 'كاشف الخرافات (Myth Detox)', subBench: 'القياس قبل/بعد وتقرير PDF',
      subDoctor: 'طبيب الأعطال (Crash Doctor v2)', subSelfTest: 'الفحص الذاتي',
      recsTitle: 'التوصيات المخصصة لعتادك الفعلي', btnApplySafeRecs: 'تطبيق جميع التوصيات الآمنة',
      detoxTitle: 'كاشف الخرافات والإعدادات الضارة (Myth & Misconfig Detox)', btnRescan: 'إعادة الفحص',
      detoxDesc: 'يكشف ويصلح تعديلات الإنترنت الضارة المطبّقة مسبقاً (مثل HPET الإجباري، تعطيل Pagefile، تعطيل TCP Auto-Tuning/RSS، قفل أنوية msconfig، وتعارض Riot Vanguard مع HVCI).',
      benchTitle: 'القياس الشامل قبل/بعد وتقرير PDF القابل للطباعة', btnBenchBefore: 'التقاط قياس (قبل)',
      btnBenchAfter: 'التقاط قياس (بعد)', btnOpenReport: 'فتح تقرير HTML/PDF',
      doctorTitle: 'طبيب الأعطال الشامل v2 (مفلتر بدقة بالمزوّد — 0 إنذارات كاذبة)', btnRunDoctor: 'تشخيص آخر 14 يوماً',
      selftestTitle: 'الفحص الذاتي للمحرك (8 نقاط تحقق)', btnRunSelfTest: 'تشغيل الفحص الذاتي',
      subCpu: 'المعالج والطاقة المخفية', subRam: 'الرام والذاكرة (ISLC)', subBoot: 'الإقلاع وبرامج التشغيل',
      proBalanceTitle: 'ProBalance v2 — منظم المعالج الحي (يحمي التطبيق الأمامي ويعيد الأولوية تلقائياً)',
      btnUltimatePlan: 'تفعيل خطة WinPulse Turbo (متوافق S0ix)', btnCpuEpp: 'ضبط CPU EPP + أولوية P-Cores',
      hiddenPowerTitle: 'فتح إعدادات الطاقة المخفية وضبط أنوية P/E-Cores (AC / DC فوري)',
      cpuTweaksTitle: 'تعديلات المعالج وجدولة النواة',
      ramGuardTitle: 'مراقب الرام التلقائي (ISLC Standby Purge — بلا تقطيع)',
      btnMmAgent: 'ضبط ضغط الرام التكيفي (MMAgent)', pagefileTitle: 'إدارة ملف الترحيل (Pagefile)',
      btnPfLock: 'تثبيت الحجم (MB)', btnPfAuto: 'إدارة تلقائية لويندوز', ramTweaksTitle: 'تعديلات الذاكرة والمتصفحات',
      bootTitle: 'تحليل سرعة الإقلاع والمسببات البطيئة', btnFastStart: 'تفعيل Fast Startup الخفيف',
      btnBcdTurbo: 'تسريع BCD الآمن', startupTitle: 'برامج بدء التشغيل (يشمل UWP StartupTask)',
      tasksTitle: 'المهام المجدولة (خارجية وتتبع)', bootTweaksTitle: 'تعديلات الإقلاع والإغلاق',
      subSmart: 'صحة NVMe SMART والتسريع', subClean: 'تنظيف المخلفات والمتصفح و WinSxS',
      subSpace: 'صائد المساحة والمكررات', subRepair: 'إصلاح النظام والأدوات الكلاسيكية',
      smartTitle: 'صحة وعمر الأقراص الحقيقي (NVMe / SATA SMART Inspector)', lblStorOverride: 'تصنيف قرص النظام:',
      btnSsdTurbo: 'حزمة تسريع SSD/NVMe (TRIM بلا Defrag)', btnHddTurbo: 'حزمة تسريع HDD (Boot Defrag /B)',
      btnNtfsTurbo: 'تسريع NTFS Cache', btnDiskBench: 'اختبار سرعة القرص الحقيقي (64MB Unbuffered)',
      storTweaksTitle: 'تعديلات التخزين والقرص', junkTitle: 'منظّف مخلفات النظام الآمن (Junction-Safe)',
      btnCleanSelected: 'تنظيف المحدد', browserCleanTitle: 'تنظيف كاش المتصفحات (لا يمس كلمات المرور أو الكوكيز)',
      btnCleanBrowsers: 'تنظيف المتصفحات المغلقة', shaderTitle: 'تنظيف كاش الشيدرز (DirectX / NVIDIA / AMD / Intel)',
      btnCleanShaders: 'تنظيف Shader Cache', winsxsTitle: 'خدمة WinSxS و Delivery Optimization (آمن لـ 24H2/25H2)',
      btnWinSxS: 'تنظيف WinSxS الآمن', btnDoClean: 'تنظيف كاش DO المقفل', btnHiberRed: 'Hiberboot مخفّض',
      btnHiberOff: 'إلغاء السبات', spaceTitle: 'صائد الملفات الضخمة (>=50 MB — حذف آمن لسلة المحذوفات)',
      btnScanSpace: 'فحص الملفات الضخمة', dupTitle: 'صائد الملفات المكررة 3-Pass (آمن مع OneDrive)',
      btnScanDups: 'فحص المكررات', repairTitle: 'إصلاحات ويندوز الفورية (بضغطة زر)',
      btnWuRepair: 'إصلاح تحديثات ويندوز', btnNetReset: 'إعادة ضبط الشبكة', btnRestartExp: 'إعادة تشغيل Explorer',
      btnIconCache: 'إعادة بناء كاش الأيقونات', btnFixAudio: 'إصلاح الصوت', btnFixPrint: 'إصلاح الطابعة',
      legacyTitle: 'لوحات التحكم الكلاسيكية', envShortTitle: 'مدقق PATH والاختصارات التالفة (آمن بـ Recycle Bin + REG_EXPAND_SZ)',
      btnScanEnv: 'فحص', btnCleanShort: 'نقل الاختصارات لسلة المحذوفات', btnCleanPath: 'تنظيف مسارات PATH الميتة',
      subWinGet: 'متجر WinGet السريع', subAppsInv: 'التطبيقات وإزالة Bloatware + البقايا', subShell: 'واجهة ويندوز وقائمة الزر الأيمن',
      wingetTitle: 'متجر WinGet — تثبيت دفعة واحدة أو تحديث جميع برامجك', btnWgUpgrade: 'تحديث كل البرامج (Upgrade All)',
      btnClear: 'مسح التحديد', btnWgInstall: 'تثبيت المحدد عبر WinGet',
      uwpTitle: 'تطبيقات المتجر (UWP — حماية Store/Xbox/Calc)', btnCleanBloat: 'إزالة إعلانات Bloatware الآمنة',
      win32Title: 'البرامج المثبّتة (Win32)', leftoverTitle: 'صائد بقايا البرامج المحذوفة في AppData (آمن بـ Recycle Bin)',
      shellTweaksTitle: 'تخصيص واجهة ويندوز (Explorer & Taskbar)', ctxMenuTitle: 'مدير قائمة الزر الأيمن (Shell Extensions + DLL)',
      subGpu: 'كرت الشاشة و EDID و Jitter Lab', subNet: 'الشبكة وسباق DNS و Ping', subWifi: 'الواي فاي (wlanapi العربي) والشبكات',
      displayTitle: 'فاحص الشاشات EDID ومعدل التحديث و RAM XMP', jitterTitle: 'مختبر تذبذب المؤقت (P95/P99) ومقياس المعالج C#',
      btnRunJitter: 'تشغيل الاختبار', jitterHint: 'يقيس دقة جدولة المؤقت الحقيقية ونتيجة النواة الواحدة مقابل الأنوية المتعددة.',
      gpuTweaksTitle: 'تعديلات كرت الشاشة والألعاب والرسوميات', dnsRaceTitle: 'سباق سرعة خوادم DNS المتوازي (5 خوادم خلال ثانية)',
      btnDnsRace: 'ابدأ سباق DNS', btnTcpOpt: 'تحسين TCP/RSS/RFC1323', btnFlushDns: 'تصفير كاش DNS/ARP',
      pingTitle: 'اختبار Ping والـ Packet Loss المباشر', btnPing: 'اختبار Ping', netTweaksTitle: 'تعديلات الشبكة وتقليل Ping',
      wifiTitle: 'تشخيص الواي فاي والشبكات المحفوظة (wlanapi.dll — كلمات السر مخفية افتراضياً)',
      subSvcs: 'مستشار الخدمات الذكي', subProcs: 'العمليات الحية', subPorts: 'المنافذ وجدار حماية التطبيقات',
      subHwDiag: 'الأجهزة الشبحية والبطارية و BSOD', svcsTitle: 'مستشار خدمات ويندوز (حماية صارمة للخدمات الحرجة و OEM)',
      btnSvcSafe: 'تحسين الخدمات الآمنة', btnSvcRevival: 'وضع الإنعاش (Revival)', procsTitle: 'العمليات الحية ومراقبة الأمان',
      btnScanSusp: 'رادار العمليات المشبوهة', portsTitle: 'منافذ TCP و UDP النشطة',
      fwTitle: 'قاطع إنترنت التطبيقات (GlassWire-Style Firewall)', btnBlockApp: 'حظر الإنترنت',
      ghostsTitle: 'منظّف الأجهزة الشبحية غير المتصلة (Ghost PnP Cleaner)', btnCleanGhosts: 'تنظيف الأجهزة الشبحية',
      sleepTitle: 'صحة البطارية وتقرير Modern Standby (S0ix)', btnBatReport: 'فتح تقرير البطارية الرسمي',
      diagTitle: 'الأجهزة المعطّلة وملفات BSOD Minidumps والميزات الاختيارية',
      subSecAudit: 'التدقيق الأمني (10 نقاط)', subAiPrivacy: 'محايد AI/Recall والخصوصية والتحديثات',
      subAutoruns: 'صائد التهديدات Autoruns-Lite', subProTools: 'أدوات الخبراء (HOSTS / MSI / License)',
      subAuto: 'الأتمتة والتحديث الأوفلاين', subVault: 'الخزنة v2 وكاشف الانجراف Drift',
      subDfir: 'مركز التحقيق DFIR العميق', btnTheme: 'المظهر', btnCompact: 'عرض مكثف', btnViewAllProcs: 'عرض الكل', v9MissionTitle: 'محرك .NET 8 والأمان الجنائي السريع', btnV9Health: 'فحص صحة المحرك', btnV9Rec: 'أعلى توصية ذكية', btnV9Lock: 'تبديل القفل الجنائي', btnOpenDfir: 'فتح مركز DFIR', filterAll: 'الكل', btnCopyDiag: 'نسخ التشخيص', btnPfCalc: 'حساب الحجم الآمن تلقائياً', btnExportSmart: 'تصدير تقرير SMART', btnSelectAll: 'تحديد الكل', btnWinSxSAnalyze: 'تحليل WinSxS', phSearch: 'بحث...', ramDeepTitle: 'ضغط الذاكرة (MMAgent) وسعة التخصيص (Commit Charge)', btnCheckMemDeep: 'فحص الذاكرة العميق', btnToggleMc: 'تبديل ضغط الرام (MC)', btnExportBoot: 'تصدير تقرير الإقلاع', btnTrimNow: 'تشغيل TRIM الآن (SSD)', btnInFlightCheck: 'فحص تسريب InFlight (25H2)', btnExportCsv: 'تصدير CSV', btnCopyRepair: 'نسخ أوامر الإصلاح', btnWgBundleDev: 'حزمة المطورين', btnWgBundleSec: 'حزمة الأمان', btnWgExport: 'نسخ سكربت التثبيت', btnExportEdid: 'تصدير EDID', btnExportWifi: 'تصدير التشخيص',
    btnPalette: 'Ctrl+K',
    phPalette: 'ابحث عن أداة أو إجراء أو تبويب...',
    btnClose: 'إغلاق',
    btnDfirCancel: 'إلغاء الفحص',
    dfirFindingsTitle: 'النتائج الحرجة التي تحتاج مراجعة (Findings & MITRE ATT&CK)',
    dfirNotesTitle: 'ملاحظات المحقق (Investigator Notes)',
    btnSaveNotes: 'حفظ الملاحظات',
    phCaseNotes: 'اكتب ملاحظات القضية أو خطوات الاحتواء...',
    bannerForensicLock: 'القفل الجنائي نشط (Forensic Lock ACTIVE) — وضع القراءة فقط، لا يتم تعديل أو تنظيف أي بيانات على النظام.',
    btnEndInvestigation: 'إنهاء التحقيق وإطلاق القفل',
    lblFullCmd: 'أوامر التشغيل الكاملة (حساس)',
    lblUxMode: 'الوضع:',
    modeAll: 'الكل',
    modeOptimize: 'تحسين أداء',
    modeHarden: 'أمان وخصوصية',
    modeDiagnose: 'تشخيص أعطال',
    modeInvestigate: 'تحقيق DFIR (قراءة فقط)',
    btnDfirVolatile: 'DNS/ARP/Users',
    btnDfirUaUsb: 'UserAssist & USB',
    btnDfirCsv: 'Timeline CSV',
    dfirV8Title: 'محركات التحليل العميق (v8.0 Enterprise: NTFS · Prefetch · RWX · ETW)',
    btnDfirUsn: 'USN & ADS',
    btnDfirPrefetch: 'Prefetch & Shim',
    btnDfirRwx: 'Memory RWX',
    btnDfirGaps: 'Event Gaps',
    btnDfirEtw: 'ETW Traces',
    phLockPath: 'C:\\path\\to\\locked-file.dll',
    btnFileLocks: 'فحص مقابض القفل',
    btnApplyPreset: 'تطبيق القالب',
    dfirTitle: 'مركز قيادة التحقيق الجنائي الرقمي (DeepClean DFIR v8.3.0)', btnDfirScan: 'بدء فحص DFIR', btnDfirRefresh: 'تحديث', btnDfirReport: 'تقرير HTML', dfirCorrTitle: 'ترابط الأدلة (SHA-256 · المسار · PID@CreateTime)', dfirAppTitle: 'طابور الموافقات وخزينة العزل المشفرة (DPAPI Vault)', dfirEventsTitle: 'سجل أحداث DFIR (أحدث 300 سجل)', btnDfirBundle: 'تصدير حزمة ZIP', btnDfirLock: 'قفل الأدلة الجنائية', dfirDiffTitle: 'مقارنة القضايا عبر الزمن (Multi-Case Diff)', btnDfirDiff: 'مقارنة', dfirTreeTitle: 'شجرة العمليات التفاعلية (Parent → Child)',
      secAuditTitle: 'التدقيق الأمني الشامل لويندوز (تحقق حقيقي للخدمات والسياسات)',
      defExclTitle: 'استثناءات Windows Defender (محمية ضد جذور النظام)', btnAdd: 'إضافة', btnDefCap: 'تحديد سقف CPU 20%',
      aiTitle: 'محايد الذكاء الاصطناعي و Recall لويندوز 11 24H2/25H2 (سياسات قابلة للعكس 100%)',
      btnAiNeutralizeAll: 'تحييد الكل (Neutralize All)', btnAiRestoreAll: 'استعادة الافتراضي',
      wuModeTitle: 'إدارة تحديثات ويندوز (3 أوضاع — TargetReleaseVersion لـ Win11)',
      wuDefault: 'الوضع الافتراضي', wuSec: 'الأمني الموصى به (تأجيل 365 يوم)', wuDis: 'تعطيل كامل (خبير)',
      privTweaksTitle: 'تعديلات الخصوصية وإيقاف التتبع',
      autorunsTitle: 'صائد الاستمرارية Autoruns-Lite (WMI · IFEO · Winlogon · Tasks · إضافات المتصفح)',
      hostsTitle: 'درع ومحرّر ملف HOSTS (28 نطاق تتبع)', btnToggleShield: 'تفعيل/إيقاف الدرع',
      rescueLicTitle: 'إنقاذ السياسات + النسخ الاحتياطي للتعريفات + ترخيص ويندوز',
      btnRescue: 'إنقاذ HKCU/HKLM/IFEO', btnDrvBackup: 'نسخ التعريفات (pnputil)', btnExportPs1: 'تصدير سكربت .ps1 شفاف',
      btnRevealKey: 'إظهار المفتاح (محمي)', msiTitle: 'مدير وضع المقاطعات PCIe MSI Mode (محمي ضد كسر إقلاع NVMe/xHCI)',
      lblRebootReq: 'يتطلب إعادة تشغيل', gameModeTitle: 'وضع الألعاب التلقائي (Auto Game Mode Watcher)',
      gameModeDesc: 'يراقب تشغيل ألعابك تلقائياً، يصفّر كاش Standby ويرفع أولوية اللعبة ثم يعيد كل شيء عند إغلاقها.',
      btnAddRule: 'حفظ قاعدة ثابتة', schedTitle: 'الصيانة الأسبوعية المجدولة (Elevated Highest) والتحديث الأوفلاين',
      btnEnableSched: 'تفعيل الجدولة', btnDisableSched: 'إيقاف',
      driftTitle: 'حارس انجراف النظام (OS Drift Guard & Time-Machine Diff)', btnDriftSnap: 'التقاط لقطة مرجعية',
      btnDriftDiff: 'ما الذي تغير في جهازي؟', btnDriftHeal: 'إصلاح الانجراف بضغطة (Heal Drift)',
      vaultTitle: 'خزنة الأمان v2 (النسخ الاحتياطية + التراجع الذري + JSON)', btnNewSnap: 'إنشاء لقطة كاملة',
      btnRestorePt: 'نقطة استعادة ويندوز', btnExportJson: 'تصدير JSON', consoleTitle: 'سجل الأوامر الحية والعمليات الخلفية',
      phSearchApps: 'ابحث عن تطبيق...', phSearchUwp: 'بحث في UWP...', phSearchWin32: 'بحث في البرامج...',
      phSearchSvcs: 'ابحث عن خدمة...', phSearchProcs: 'ابحث عن عملية...',
      phCmdk: 'ابحث عن أي تعديل، خدمة، أداة، مركز، أو إجراء...',
      loading: 'جاري الفحص والتحميل...', emptyClean: 'ممتاز — لم يتم رصد أي مشاكل هنا!',
      btnCode: 'كود', btnFix: 'إصلاح', btnApply: 'تطبيق', btnRestore: 'استعادة', btnRemove: 'إزالة',
      btnRecycle: 'لسلة المحذوفات', btnKill: 'إنهاء', btnReveal: 'إظهار', btnForget: 'نسيان',
      btnUndo: 'تراجع', btnUnblock: 'فك الحظر', protectedLbl: 'محمي', runningLbl: 'قيد التشغيل',
      wgSelectedFmt: 'تم تحديد {n} تطبيق للتثبيت'
    },
    en: {
      brandSub: 'NextGen Edition v9.1',
      grpOverview: 'Command & Insight', grpTune: 'Performance & Clean', grpControl: 'Control & Security',
      hubMission: 'Mission Control', hubAdvisor: 'Advisor & Proof', hubPerf: 'Performance Engine',
      hubStorage: 'Storage & Cleaner', hubApps: 'Apps & Shell', hubGaming: 'Gaming & Network',
      hubMonitor: 'Services & Monitor', hubSecurity: 'Security, AI & Vault',
      srvConnecting: 'Connecting...', srvConnected: 'Native C# Core Ready', srvOffline: 'Engine Disconnected',
      cmdkHint: 'Search & Quick Commands', btnRefresh: 'Refresh', btnShutdown: 'Stop', btnRetry: 'Retry',
      btnDismiss: 'Dismiss', btnGoAdvisor: 'Open Advisor', btnCancel: 'Cancel', btnConfirm: 'Confirm',
      offlineBanner: 'Lost connection to local WinPulse Engine — restart the app or click Retry.',
      noadminBanner: 'Running without Administrator privileges — some tweaks and services require Run as Administrator.',
      rebootBanner: 'Recent changes (Kernel / MSI / Pagefile) require a Windows restart to take full effect.',
      ms1: 'Auto Safety Snapshot Ready', ms2: 'Review Advisor & Myth Detox', ms3: 'Benchmark Before/After & PDF',
      healthScore: 'System Health Score', heroTitle: 'Live Mission Control — Native C# Core',
      liveModeLbl: 'Live Profile Mode:', pilPerf: 'Performance', pilSec: 'Security', pilStor: 'Storage', pilDetox: 'Detox',
      kpiCpu: 'Processor (CPU)', kpiRam: 'Memory (RAM)', kpiDisk: 'Disk Throughput', kpiProcs: 'Processes & Power',
      ramStackTitle: 'Real Memory Pressure Breakdown (Active · Standby · Free)',
      btnPurgeStandby: 'Purge Standby Cache (ISLC)', btnTrimRam: 'Trim Working Sets',
      lblActiveRam: 'Active:', lblStandbyRam: 'Standby Cache:', lblFreeRam: 'Free:',
      profilesTitle: 'One-Click Hardware-Guarded Profiles (Vanguard & S0ix Safe)', profilesGuard: 'Auto-Backup + Vanguard Safe',
      profSafe: 'Safe Mode', profSafeDesc: 'Balanced privacy, security updates, and safe service tuning.',
      profRevival: 'Low-Spec Revival', profRevivalDesc: 'Maximum 4-8GB RAM savings, crisp visuals, and fast boot.',
      profGaming: 'Gaming Max FPS', profGamingDesc: 'CPU/Network/GameDVR priority with Vanguard/HVCI guard.',
      profPrivacy: 'Full Privacy Shield', profPrivacyDesc: 'Neutralizes telemetry, ads, AI Recall, and tracking tasks.',
      drivesTitle: 'Drives & Capacity', topProcsTitle: 'Top Memory Processes',
      thProcess: 'Process', thRam: 'RAM', thCpu: 'CPU', thStage: 'Stage', thTime: 'Time',
      thScore: 'Health', thSvcs: 'Services', thDiskRW: 'Disk W/R', thKind: 'Kind', thName: 'Name',
      thDelay: 'Delay', thAction: 'Action', thSource: 'Source', thStatus: 'Status', thFile: 'File',
      thSize: 'Size', thPassword: 'Password', thTier: 'Tier', thDesc: 'Description & Advice',
      thPriority: 'Priority', thTarget: 'Target', thRisk: 'Risk', thUndo: 'Atomic Undo',
      subRecs: 'Smart Advisor', subDetox: 'Myth Detox', subBench: 'Before/After & PDF',
      subDoctor: 'Crash Doctor v2', subSelfTest: 'Self-Test',
      recsTitle: 'Hardware-Matched Recommendations', btnApplySafeRecs: 'Apply All Safe Recommendations',
      detoxTitle: 'Myth & Misconfig Detox Scanner', btnRescan: 'Rescan',
      detoxDesc: 'Detects and repairs harmful internet tweaks (forced HPET, disabled Pagefile, disabled TCP Auto-Tuning/RSS, msconfig core cap, Riot Vanguard/HVCI conflict).',
      benchTitle: 'Before/After Benchmark & Printable PDF Report', btnBenchBefore: 'Capture Before',
      btnBenchAfter: 'Capture After', btnOpenReport: 'Open HTML/PDF Report',
      doctorTitle: 'Crash Doctor v2 (Provider+ID Filtered — Zero False Positives)', btnRunDoctor: 'Analyze Last 14 Days',
      selftestTitle: 'Engine Self-Test (8 Verification Checks)', btnRunSelfTest: 'Run Self-Test',
      subCpu: 'CPU & Hidden Power', subRam: 'RAM & ISLC', subBoot: 'Boot & Startup',
      proBalanceTitle: 'ProBalance v2 — Live CPU Governor (Foreground-Safe + Auto-Restore)',
      btnUltimatePlan: 'Activate WinPulse Turbo (S0ix Safe)', btnCpuEpp: 'Tune CPU EPP + P-Core Priority',
      hiddenPowerTitle: 'Hidden Power Plan Unlocker & Hybrid P/E-Core Tuner (Live AC / DC)',
      cpuTweaksTitle: 'CPU & Kernel Scheduler Tweaks',
      ramGuardTitle: 'Auto-RAM Guardian (ISLC Standby Purge — Zero Stutter)',
      btnMmAgent: 'Adaptive Memory Compression (MMAgent)', pagefileTitle: 'Pagefile Management',
      btnPfLock: 'Lock Size (MB)', btnPfAuto: 'Windows Auto-Managed', ramTweaksTitle: 'Memory & Browser Tweaks',
      bootTitle: 'Boot Time & Slow Culprits Analyzer', btnFastStart: 'Enable Reduced Fast Startup',
      btnBcdTurbo: 'Apply Safe BCD Fast Boot', startupTitle: 'Startup Programs (Includes UWP StartupTask)',
      tasksTitle: 'Scheduled Tasks (3rd-Party & Telemetry)', bootTweaksTitle: 'Boot & Shutdown Tweaks',
      subSmart: 'NVMe SMART & Speed', subClean: 'Junk, Browsers & WinSxS',
      subSpace: 'Space & Duplicates', subRepair: 'Repair & Classic Panels',
      smartTitle: 'NVMe / SATA SMART Disk Health & Wear Inspector', lblStorOverride: 'OS Disk Class:',
      btnSsdTurbo: 'SSD/NVMe Turbo Suite (TRIM, No Defrag)', btnHddTurbo: 'HDD Turbo Suite (Boot Defrag /B)',
      btnNtfsTurbo: 'Optimize NTFS Cache', btnDiskBench: 'Real Disk Speed Test (64MB Unbuffered)',
      storTweaksTitle: 'Storage & Disk Tweaks', junkTitle: 'Safe System Junk Cleaner (Junction-Safe)',
      btnCleanSelected: 'Clean Selected', browserCleanTitle: 'Browser Cache Cleaner (Keeps Passwords & Cookies)',
      btnCleanBrowsers: 'Clean Closed Browsers', shaderTitle: 'GPU Shader Cache Cleaner (DirectX / NVIDIA / AMD / Intel)',
      btnCleanShaders: 'Clean Shader Cache', winsxsTitle: 'WinSxS & Delivery Optimization (24H2/25H2 Safe)',
      btnWinSxS: 'Safe WinSxS Cleanup', btnDoClean: 'Clean Locked DO Cache', btnHiberRed: 'Reduced Hiberboot',
      btnHiberOff: 'Disable Hibernation', spaceTitle: 'Large File Hunter (>=50 MB — Safe Recycle Bin)',
      btnScanSpace: 'Scan Large Files', dupTitle: '3-Pass Duplicate Hunter (OneDrive-Safe)',
      btnScanDups: 'Scan Duplicates', repairTitle: 'One-Click Windows Repair Actions',
      btnWuRepair: 'Repair Windows Update', btnNetReset: 'Reset Network Stack', btnRestartExp: 'Restart Explorer',
      btnIconCache: 'Rebuild Icon Cache', btnFixAudio: 'Fix Audio', btnFixPrint: 'Fix Printer',
      legacyTitle: 'Classic Control Panels', envShortTitle: 'Broken Shortcuts & Dead PATH Auditor (Recycle Bin + REG_EXPAND_SZ)',
      btnScanEnv: 'Scan', btnCleanShort: 'Recycle Broken Shortcuts', btnCleanPath: 'Clean Dead PATH Entries',
      subWinGet: 'WinGet App Store', subAppsInv: 'Apps, Bloatware & Leftovers', subShell: 'Shell & Context Menu',
      wingetTitle: 'WinGet Store — Batch Install or Upgrade All Apps', btnWgUpgrade: 'Upgrade All Apps',
      btnClear: 'Clear', btnWgInstall: 'Install Selected via WinGet',
      uwpTitle: 'Store Apps (UWP — Store/Xbox/Calc Protected)', btnCleanBloat: 'Remove Safe Ad Bloatware',
      win32Title: 'Installed Programs (Win32)', leftoverTitle: 'Leftover AppData Radar (Safe Recycle Bin)',
      shellTweaksTitle: 'Windows Shell & Taskbar Customization', ctxMenuTitle: 'Context Menu Manager (Shell Extensions + DLL)',
      subGpu: 'GPU, EDID & Jitter Lab', subNet: 'Network, DNS Race & Ping', subWifi: 'Wi-Fi (Native wlanapi) & Profiles',
      displayTitle: 'Display EDID, True Refresh Rate & RAM XMP Inspector', jitterTitle: 'Timer Jitter Lab (P95/P99) & C# CPU Bench',
      btnRunJitter: 'Run Benchmark', jitterHint: 'Measures real Windows timer scheduling jitter and Single/Multi-Core CPU throughput.',
      gpuTweaksTitle: 'GPU, Gaming & Visual FX Tweaks', dnsRaceTitle: 'Parallel DNS Latency Racer (5 Servers in <1s)',
      btnDnsRace: 'Start DNS Race', btnTcpOpt: 'Optimize TCP/RSS/RFC1323', btnFlushDns: 'Flush DNS/ARP Cache',
      pingTitle: 'Live Ping & Packet Loss Tester', btnPing: 'Run Ping', netTweaksTitle: 'Network & Low-Ping Tweaks',
      wifiTitle: 'Wi-Fi Diagnostics & Saved Profiles (wlanapi.dll — Keys Masked by Default)',
      subSvcs: 'Smart Service Advisor', subProcs: 'Live Processes', subPorts: 'Ports & App Firewall',
      subHwDiag: 'Ghost Devices, Battery & BSOD', svcsTitle: 'Windows Service Advisor (Strict Critical & OEM Protection)',
      btnSvcSafe: 'Optimize Safe Services', btnSvcRevival: 'Revival Mode', procsTitle: 'Live Processes & Threat Radar',
      btnScanSusp: 'Scan Suspicious Processes', portsTitle: 'Active TCP & UDP Ports',
      fwTitle: 'App Internet Blocker (GlassWire-Style Firewall)', btnBlockApp: 'Block Internet',
      ghostsTitle: 'Disconnected Ghost PnP Device Cleaner', btnCleanGhosts: 'Clean Ghost Devices',
      sleepTitle: 'Battery Health & Modern Standby (S0ix) Report', btnBatReport: 'Open Official Battery Report',
      diagTitle: 'Problem Devices, BSOD Minidumps & Optional Features',
      subSecAudit: 'Security Audit (10 Checks)', subAiPrivacy: 'AI/Recall Neutralizer & Privacy',
      subAutoruns: 'Autoruns-Lite Threat Hunter', subProTools: 'Pro Tools (HOSTS / MSI / License)',
      subAuto: 'Automation & USB Update', subVault: 'Safety Vault v2 & OS Drift Guard',
      subDfir: 'DeepClean DFIR Center', btnTheme: 'Theme', btnCompact: 'Compact', btnViewAllProcs: 'View All', v9MissionTitle: '.NET 8 Engine & Quick DFIR', btnV9Health: 'Engine Health', btnV9Rec: 'Top Recommendation', btnV9Lock: 'Toggle Forensic Lock', btnOpenDfir: 'Open DFIR Center', filterAll: 'All', btnCopyDiag: 'Copy Diagnostics', btnPfCalc: 'Auto-Calc Safe Size', btnExportSmart: 'Export SMART JSON', btnSelectAll: 'Select All', btnWinSxSAnalyze: 'Analyze WinSxS', phSearch: 'Search...', ramDeepTitle: 'Memory Compression (MMAgent) & Commit Charge', btnCheckMemDeep: 'Check Deep Memory', btnToggleMc: 'Toggle Compression (MC)', btnExportBoot: 'Export Boot JSON', btnTrimNow: 'Run SSD TRIM Now', btnInFlightCheck: 'Check InFlight Leak (25H2)', btnExportCsv: 'Export CSV', btnCopyRepair: 'Copy Repair Cmds', btnWgBundleDev: 'Dev Pack', btnWgBundleSec: 'Security Pack', btnWgExport: 'Copy Install Script', btnExportEdid: 'Export EDID', btnExportWifi: 'Export Diagnostics',
    btnPalette: 'Ctrl+K',
    phPalette: 'Search actions, tabs, or DFIR tools...',
    btnClose: 'Close',
    btnDfirCancel: 'Cancel Scan',
    dfirFindingsTitle: 'Critical Findings & Review Required (MITRE ATT&CK)',
    dfirNotesTitle: 'Investigator Notes',
    btnSaveNotes: 'Save Notes',
    phCaseNotes: 'Write case notes, timestamps, or containment steps...',
    bannerForensicLock: 'Forensic Lock ACTIVE — Read-Only Investigation Mode (cleanup & tweaks blocked).',
    btnEndInvestigation: 'End Investigation & Unlock',
    lblFullCmd: 'Full Command Lines (sensitive)',
    lblUxMode: 'Mode:',
    modeAll: 'All',
    modeOptimize: 'Optimize',
    modeHarden: 'Harden',
    modeDiagnose: 'Diagnose',
    modeInvestigate: 'Investigate (Read-Only)',
    btnDfirVolatile: 'DNS/ARP/Users',
    btnDfirUaUsb: 'UserAssist & USB',
    btnDfirCsv: 'Timeline CSV',
    dfirV8Title: 'Deep Forensic Engines (v8.0 Enterprise: NTFS · Prefetch · RWX · ETW)',
    btnDfirUsn: 'USN & ADS',
    btnDfirPrefetch: 'Prefetch & Shim',
    btnDfirRwx: 'Memory RWX',
    btnDfirGaps: 'Event Gaps',
    btnDfirEtw: 'ETW Traces',
    phLockPath: 'C:\\path\\to\\locked-file.dll',
    btnFileLocks: 'Check File Locks',
    btnApplyPreset: 'Apply Preset',
    dfirTitle: 'DeepClean DFIR & Incident Response Command Center (v8.3.0)', btnDfirScan: 'Start DFIR Scan', btnDfirRefresh: 'Refresh', btnDfirReport: 'HTML Report', dfirCorrTitle: 'Evidence Correlations (SHA-256 · Path · PID@CreateTime)', dfirAppTitle: 'Human Approval Queue & Encrypted Quarantine Vault', dfirEventsTitle: 'DFIR Evidence Ledger (Latest 300)', btnDfirBundle: 'Export Case ZIP', btnDfirLock: 'Forensic Lock', dfirDiffTitle: 'Multi-Case History Diff', btnDfirDiff: 'Compare', dfirTreeTitle: 'Interactive Process Tree (Parent -> Child)',
      secAuditTitle: 'Comprehensive Windows Security Audit (Live Service & GPO Checks)',
      defExclTitle: 'Windows Defender Exclusions (System-Root Protected)', btnAdd: 'Add', btnDefCap: 'Cap Defender CPU 20%',
      aiTitle: 'Win11 24H2/25H2 AI & Recall Neutralizer (100% Reversible Policies)',
      btnAiNeutralizeAll: 'Neutralize All', btnAiRestoreAll: 'Restore Defaults',
      wuModeTitle: 'Windows Update Control (3 Modes — TargetReleaseVersion for Win11)',
      wuDefault: 'Default', wuSec: 'Security Recommended (Defer 365d)', wuDis: 'Fully Disabled (Expert)',
      privTweaksTitle: 'Privacy & Anti-Telemetry Tweaks',
      autorunsTitle: 'Autoruns-Lite Persistence Hunter (WMI · IFEO · Winlogon · Tasks · Extensions)',
      hostsTitle: 'HOSTS Telemetry Shield & Editor (28 Trackers)', btnToggleShield: 'Toggle Shield',
      rescueLicTitle: 'Policy Rescue + Drivers Backup + Windows License',
      btnRescue: 'Rescue HKCU/HKLM/IFEO', btnDrvBackup: 'Backup Drivers (pnputil)', btnExportPs1: 'Export Transparent .ps1',
      btnRevealKey: 'Reveal Key (Protected)', msiTitle: 'PCIe MSI Interrupt Mode Manager (Protected vs Boot NVMe/xHCI Brick)',
      lblRebootReq: 'Restart Required', gameModeTitle: 'Auto Game Mode Watcher',
      gameModeDesc: 'Watches running games automatically, purges Standby cache, boosts priority, and restores on exit.',
      btnAddRule: 'Save Sticky Rule', schedTitle: 'Weekly Elevated Maintenance & Offline USB Update',
      btnEnableSched: 'Enable Schedule', btnDisableSched: 'Disable',
      driftTitle: 'OS Drift Guard & Time-Machine Diff', btnDriftSnap: 'Capture Baseline',
      btnDriftDiff: 'What Changed on My PC?', btnDriftHeal: 'Heal Drift (1-Click)',
      vaultTitle: 'Safety Vault v2 (Snapshots + Atomic Undo + JSON)', btnNewSnap: 'Create Full Snapshot',
      btnRestorePt: 'Windows Restore Point', btnExportJson: 'Export JSON', consoleTitle: 'Live Command Log & Background Jobs',
      phSearchApps: 'Search apps...', phSearchUwp: 'Search UWP...', phSearchWin32: 'Search Win32...',
      phSearchSvcs: 'Search services...', phSearchProcs: 'Search processes...',
      phCmdk: 'Search any tweak, service, tool, hub, or command...',
      loading: 'Scanning & loading...', emptyClean: 'All clear — zero issues detected!',
      btnCode: 'Code', btnFix: 'Fix', btnApply: 'Apply', btnRestore: 'Restore', btnRemove: 'Remove',
      btnRecycle: 'Recycle', btnKill: 'End', btnReveal: 'Reveal', btnForget: 'Forget',
      btnUndo: 'Undo', btnUnblock: 'Unblock', protectedLbl: 'Protected', runningLbl: 'Running',
      wgSelectedFmt: '{n} app(s) selected for batch install'
    }
  };

  // 3. Centralized Application State
  const S = {
    lang: localStorage.getItem('winpulse_lang') || 'ar',
    theme: localStorage.getItem('winpulse_theme') || 'midnight',
    rail: localStorage.getItem('winpulse_rail') === '1',
    hub: 'mission',
    subtabs: {
      advisor: 'adv-recs', performance: 'perf-cpu', storage: 'stor-smart',
      apps: 'apps-winget', gaming: 'gam-gpu', monitor: 'mon-svcs', security: 'sec-audit'
    },
    health: null,
    baseline: null,
    telemetry: null,
    profile: null,
    tweaksData: null,
    services: null,
    recs: null,
    security: null,
    boot: null,
    startup: null,
    apps: null,
    cleanup: null,
    winget: null,
    monitor: null,
    diag: null,
    battery: null,
    msi: null,
    smart: null,
    ai: null,
    detox: null,
    power: null,
    autoruns: null,
    ghosts: null,
    display: null,
    leftovers: null,
    winsxs: null,
    sleepstudy: null,
    drift: null,
    hosts: null,
    vault: null,
    svcTier: 'all',
    wgSelected: new Set(),
    histCpu: [],
    histRam: [],
    histDisk: [],
    telFails: 0,
    telTimer: null,
    stopped: false,
    modalAction: null,
    cmdkItems: [],
    cmdkIdx: 0,
    inFlight: new Map(),
    sliceSeqs: {}
  };

  // 4. Safe DOM & Formatting Helpers (Zero-XSS)
  const $ = (id) => document.getElementById(id);
  const t = (k) => (I18N[S.lang] && I18N[S.lang][k]) || (I18N.en[k] || k);
  const pickLang = (ar, en) => (S.lang === 'ar' ? (ar || en || '') : (en || ar || ''));
  const esc = (v) => String(v == null ? '' : v)
    .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  const setText = (id, v) => { const el = $(id); if (el) el.textContent = v == null ? '' : String(v); };
  const setHtml = (id, h) => { const el = $(id); if (el) el.innerHTML = h; };

  function toast(msg, kind = 'info') {
    const stack = $('toast-stack');
    if (!stack) return;
    const div = document.createElement('div');
    div.className = `toast t-${kind}`;
    div.textContent = msg;
    stack.appendChild(div);
    setTimeout(() => { div.style.opacity = '0'; setTimeout(() => div.remove(), 220); }, 4200);
  }

  function showModal({ title, body, code, confirmText, danger, onConfirm }) {
    setText('modal-title', title || '');
    setText('modal-body', body || '');
    const codeEl = $('modal-code');
    if (code) { codeEl.textContent = code; codeEl.classList.remove('hidden'); }
    else { codeEl.textContent = ''; codeEl.classList.add('hidden'); }
    const btn = $('modal-confirm-btn');
    if (onConfirm) {
      btn.classList.remove('hidden');
      btn.className = `btn btn-xs ${danger ? 'btn-danger' : 'btn-primary'}`;
      btn.textContent = confirmText || t('btnConfirm');
      S.modalAction = onConfirm;
    } else {
      btn.classList.add('hidden');
      S.modalAction = null;
    }
    $('confirm-modal').classList.add('open');
  }

  function closeModal() {
    $('confirm-modal').classList.remove('open');
    S.modalAction = null;
  }

  // 5. Authenticated Fetch Engine (HttpOnly session cookie on every /api/* GET & POST)
  async function apiGet(url, opts = {}) {
    if (!opts.noDedup && S.inFlight.has(url)) return S.inFlight.get(url);
    const p = (async () => {
      const ctrl = new AbortController();
      const ms = opts.timeoutMs || 45000;
      const timer = setTimeout(() => ctrl.abort(), ms);
      try {
        const res = await fetch(url, {
          method: 'GET',
          credentials: 'same-origin',
          signal: ctrl.signal,
          cache: 'no-store'
        });
        const seq = res.headers.get('X-WinPulse-Cache-Seq');
        const dirty = res.headers.get('X-WinPulse-Cache-Dirty') === '1';
        if (opts.rawText) {
          const text = await res.text();
          return { status: res.status, ok: res.ok, text };
        }
        const data = await res.json().catch(() => ({}));
        return { status: res.status, ok: res.ok, data, seq, dirty };
      } finally {
        clearTimeout(timer);
        S.inFlight.delete(url);
      }
    })();
    if (!opts.noDedup) S.inFlight.set(url, p);
    return p;
  }

  async function apiPost(url, payload = {}, timeoutMs = 120000) {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), timeoutMs);
    try {
      const res = await fetch(url, {
        method: 'POST',
        credentials: 'same-origin',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
        signal: ctrl.signal
      });
      const data = await res.json().catch(() => ({ OK: false, Message: `HTTP ${res.status}` }));
      return { status: res.status, ok: res.ok && data.OK !== false, data };
    } catch (err) {
      return { status: 0, ok: false, data: { OK: false, Message: err.message || 'Network error' } };
    } finally {
      clearTimeout(timer);
    }
  }

  async function withActionLock(el, fn) {
    if (el && el.dataset && el.dataset.busy === '1') return;
    if (el) { el.dataset.busy = '1'; el.disabled = true; }
    try { await fn(); }
    finally { if (el) { el.dataset.busy = '0'; el.disabled = false; } }
  }

  function renderLoadingBox(containerId, msg) {
    const el = $(containerId);
    if (!el) return;
    if (el.tagName === 'TBODY') el.innerHTML = `<tr><td colspan="6" class="empty-state">${esc(msg || t('loading'))}</td></tr>`;
    else el.innerHTML = `<div class="empty-state">${esc(msg || t('loading'))}</div>`;
  }

  function renderErrorBox(containerId, msg, retrySlice) {
    const el = $(containerId);
    if (!el) return;
    const btn = retrySlice ? ` <button class="btn btn-outline btn-xs" data-action="reload-slice" data-slice="${esc(retrySlice)}">${esc(t('btnRetry'))}</button>` : '';
    if (el.tagName === 'TBODY') el.innerHTML = `<tr><td colspan="6" class="empty-state">${esc(msg)}${btn}</td></tr>`;
    else el.innerHTML = `<div class="empty-state">${esc(msg)}${btn}</div>`;
  }

  // Slice Loader with 202-warm retry + Dirty header check
  const SLICE_ROUTES = {
    profile: '/api/profile', tweaks: '/api/tweaks', winget: '/api/winget', services: '/api/services',
    recommendations: '/api/recommendations', security: '/api/security', boot_analyzer: '/api/boot/analyzer',
    startup: '/api/startup', apps: '/api/apps', cleanup: '/api/cleanup', monitor: '/api/monitor',
    diagnostics: '/api/diagnostics', battery: '/api/battery', msi: '/api/pro/msi', smart: '/api/sovereign/smart',
    ai: '/api/sovereign/ai', detox: '/api/sovereign/detox', power: '/api/sovereign/power',
    autoruns: '/api/sovereign/autoruns', ghosts: '/api/sovereign/ghosts', display: '/api/sovereign/display',
    leftovers: '/api/sovereign/leftovers', winsxs: '/api/sovereign/winsxs', sleepstudy: '/api/sovereign/sleepstudy',
    drift: '/api/sovereign/drift'
  };

  async function loadSlice(sliceName, onData, targetBoxId, attempt = 0) {
    const route = SLICE_ROUTES[sliceName];
    if (!route) return;
    if (attempt === 0 && targetBoxId) renderLoadingBox(targetBoxId);
    try {
      const r = await apiGet(route, { noDedup: attempt > 0 });
      if (r.status === 202) {
        if (attempt < 18 && !S.stopped) {
          setTimeout(() => loadSlice(sliceName, onData, targetBoxId, attempt + 1), 650);
        } else if (targetBoxId) {
          renderErrorBox(targetBoxId, 'Scanner still warming...', sliceName);
        }
        return;
      }
      if (!r.ok) {
        if (targetBoxId) renderErrorBox(targetBoxId, (r.data && r.data.Message) || `HTTP ${r.status}`, sliceName);
        return;
      }
      S.sliceSeqs[sliceName] = r.seq;
      onData(r.data);
      if (r.dirty && attempt < 6 && !S.stopped) {
        setTimeout(() => loadSlice(sliceName, onData, null, attempt + 1), 900);
      }
    } catch (err) {
      if (targetBoxId) renderErrorBox(targetBoxId, err.message || 'Load failed', sliceName);
    }
  }

  // 6. Theme, Language & Collapsible Rail
  function applyTheme(themeName) {
    const valid = ['midnight', 'emerald', 'crimson', 'light'];
    S.theme = valid.includes(themeName) ? themeName : 'midnight';
    document.documentElement.setAttribute('data-theme', S.theme);
    const sel = $('theme-select');
    if (sel) sel.value = S.theme;
    localStorage.setItem('winpulse_theme', S.theme);
  }

  function applyRail(collapsed) {
    S.rail = !!collapsed;
    const shell = $('app-shell');
    if (shell) shell.classList.toggle('rail-collapsed', S.rail);
    localStorage.setItem('winpulse_rail', S.rail ? '1' : '0');
  }

  function applyI18n() {
    document.documentElement.lang = S.lang;
    document.documentElement.dir = S.lang === 'ar' ? 'rtl' : 'ltr';
    document.querySelectorAll('[data-i18n]').forEach((el) => {
      const k = el.getAttribute('data-i18n');
      if (k) el.textContent = t(k);
    });
    document.querySelectorAll('[data-i18n-placeholder]').forEach((el) => {
      const k = el.getAttribute('data-i18n-placeholder');
      if (k) el.setAttribute('placeholder', t(k));
    });
    const langBtn = $('btn-lang');
    if (langBtn) langBtn.textContent = S.lang === 'ar' ? 'EN' : 'AR';
    updateHubTitle();
    rerenderLoadedPanels();
  }

  const HUB_TITLE_KEYS = {
    mission: 'hubMission', advisor: 'hubAdvisor', performance: 'hubPerf', storage: 'hubStorage',
    apps: 'hubApps', gaming: 'hubGaming', monitor: 'hubMonitor', security: 'hubSecurity'
  };

  function updateHubTitle() {
    setText('hub-title', t(HUB_TITLE_KEYS[S.hub] || 'hubMission'));
  }

  // 7. Pure-SVG Visualizations (Area Sparklines, 4-Pillar Health Gauge, Stacked RAM Bar)
  function renderSparkline(svgId, series, maxVal, strokeColor, gradId) {
    const svg = $(svgId);
    if (!svg || !series.length) return;
    const w = 200, h = 42, pad = 3;
    const cap = Math.max(maxVal || 100, ...series, 1);
    const pts = series.map((v, i) => {
      const x = series.length === 1 ? w : (i / (series.length - 1)) * w;
      const y = h - pad - ((Math.max(0, v) / cap) * (h - pad * 2));
      return [x.toFixed(1), y.toFixed(1)];
    });
    const linePath = pts.map((p, i) => `${i === 0 ? 'M' : 'L'}${p[0]},${p[1]}`).join(' ');
    const areaPath = `${linePath} L${pts[pts.length - 1][0]},${h} L${pts[0][0]},${h} Z`;
    const last = pts[pts.length - 1];
    svg.innerHTML =
      `<defs><linearGradient id="${gradId}" x1="0" y1="0" x2="0" y2="1">` +
      `<stop offset="0%" stop-color="${strokeColor}" stop-opacity="0.32"/>` +
      `<stop offset="100%" stop-color="${strokeColor}" stop-opacity="0.01"/></linearGradient></defs>` +
      `<path d="${areaPath}" fill="url(#${gradId})"/>` +
      `<path d="${linePath}" fill="none" stroke="${strokeColor}" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round"/>` +
      `<circle cx="${last[0]}" cy="${last[1]}" r="2.8" fill="${strokeColor}"/>`;
  }

  function updateHeroGauge() {
    const perf = S.telemetry ? (S.telemetry.PerfScore || 80) : 80;
    const stor = S.telemetry ? (S.telemetry.StorageScore || 85) : 85;
    const sec  = S.security ? (S.security.Score || 85) : 85;
    const detoxIssues = S.detox ? (S.detox.Count || 0) : 0;
    const detox = Math.max(20, 100 - detoxIssues * 15);
    const total = Math.round(perf * 0.35 + sec * 0.25 + stor * 0.20 + detox * 0.20);

    setText('hero-score', total);
    const arc = $('gauge-arc');
    if (arc) {
      const C = 477.5;
      arc.style.strokeDashoffset = (C - (C * Math.min(100, Math.max(0, total)) / 100)).toFixed(1);
      arc.style.stroke = total >= 80 ? 'var(--ok)' : (total >= 60 ? 'var(--warn)' : 'var(--err)');
    }
    const setPillar = (valId, barId, score) => {
      setText(valId, `${score}%`);
      const b = $(barId);
      if (b) {
        b.style.width = `${score}%`;
        b.className = `bar-fill ${score >= 80 ? 'bar-ok' : (score >= 60 ? 'bar-warn' : 'bar-err')}`;
      }
    };
    setPillar('pil-perf', 'bar-perf', perf);
    setPillar('pil-sec', 'bar-sec', sec);
    setPillar('pil-stor', 'bar-stor', stor);
    setPillar('pil-detox', 'bar-detox', detox);
  }

  function renderTelemetry(tel) {
    if (!tel) return;
    S.telemetry = tel;
    const cpu = Number(tel.CpuPercent || 0);
    const ram = Number(tel.RAMPercent || 0);
    const dR  = Number(tel.DiskReadMBs || 0);
    const dW  = Number(tel.DiskWriteMBs || 0);
    const dTot = +(dR + dW).toFixed(1);

    S.histCpu.push(cpu); if (S.histCpu.length > 36) S.histCpu.shift();
    S.histRam.push(ram); if (S.histRam.length > 36) S.histRam.shift();
    S.histDisk.push(dTot); if (S.histDisk.length > 36) S.histDisk.shift();

    setText('kpi-cpu', `${cpu.toFixed(1)}%`);
    setText('kpi-cpu-sub', `DPC: ${Number(tel.DpcPercent || 0).toFixed(1)}% · IRQ: ${Number(tel.InterruptPercent || 0).toFixed(1)}%`);
    setText('kpi-ram', `${ram.toFixed(1)}%`);
    setText('kpi-ram-sub', `${tel.UsedRAMGB || 0} / ${tel.TotalRAMGB || 0} GB`);
    setText('kpi-disk', `${dTot} MB/s`);
    setText('kpi-disk-sub', `R: ${dR} · W: ${dW} MB/s`);
    setText('kpi-procs', `${tel.ProcessCount || 0}`);
    setText('kpi-plan-sub', tel.ActivePowerPlan || 'Balanced');
    setText('kpi-commit-sub', `Commit: ${tel.CommitUsedGB || 0} / ${tel.CommitLimitGB || 0} GB`);

    renderSparkline('spark-cpu', S.histCpu, 100, 'var(--accent)', 'g-cpu');
    renderSparkline('spark-ram', S.histRam, 100, 'var(--ok)', 'g-ram');
    renderSparkline('spark-disk', S.histDisk, 50, 'var(--warn)', 'g-disk');

    // Stacked RAM Pressure Bar
    const actMb = Number(tel.ActiveRAMMB || 0);
    const stMb  = Number(tel.StandbyRAMMB || 0);
    const frMb  = Number(tel.FreeRAMMB || 0);
    const sumMb = Math.max(1, actMb + stMb + frMb);
    const elA = $('ram-seg-active'), elS = $('ram-seg-standby'), elF = $('ram-seg-free');
    if (elA) elA.style.width = `${(actMb * 100 / sumMb).toFixed(1)}%`;
    if (elS) elS.style.width = `${(stMb * 100 / sumMb).toFixed(1)}%`;
    if (elF) elF.style.width = `${(frMb * 100 / sumMb).toFixed(1)}%`;
    setText('ram-active-val', `${(actMb / 1024).toFixed(2)} GB`);
    setText('ram-standby-val', `${(stMb / 1024).toFixed(2)} GB`);
    setText('ram-free-val', `${(frMb / 1024).toFixed(2)} GB`);

    // Live Alert Pill in Topbar if RAM >= 84% or Standby >= 3000 MB
    const pill = $('live-alert-pill');
    if (pill) {
      if (ram >= 84 || stMb >= 3072) {
        pill.textContent = S.lang === 'ar'
          ? `ضغط رام ${ram.toFixed(0)}% (Standby ${(stMb / 1024).toFixed(1)}GB) — صفّر الكاش`
          : `RAM ${ram.toFixed(0)}% (Standby ${(stMb / 1024).toFixed(1)}GB) — Purge`;
        pill.classList.remove('hidden');
      } else {
        pill.classList.add('hidden');
      }
    }

    // Drives
    const drives = Array.isArray(tel.Drives) ? tel.Drives : [];
    setHtml('drives-list', drives.map((d) => {
      const pct = Number(d.UsedPercent || 0);
      const cls = pct >= 90 ? 'bar-err' : (pct >= 78 ? 'bar-warn' : 'bar-ok');
      return `<div class="tweak-row"><div class="tweak-info" style="width:100%">
        <div class="pillar-top"><span class="ltr-iso"><strong>${esc(d.Letter)}</strong> ${esc(d.Label)}</span>
        <span class="ltr-iso muted">${esc(d.FreeGB)} GB free / ${esc(d.TotalGB)} GB (${pct}%)</span></div>
        <div class="bar-track" style="margin-top:6px"><div class="bar-fill ${cls}" style="width:${pct}%"></div></div>
      </div></div>`;
    }).join('') || `<div class="empty-state">---</div>`);

    // Top RAM Processes
    const tp = Array.isArray(tel.TopProcesses) ? tel.TopProcesses : [];
    setHtml('top-procs-body', tp.map((p) =>
      `<tr><td class="ltr-iso"><strong>${esc(p.Name)}</strong></td><td class="ltr-iso">${esc(p.PID)}</td>` +
      `<td class="ltr-iso">${esc(p.RAM_MB)} MB</td><td class="ltr-iso">${esc(p.CPU_Pct)}%</td></tr>`
    ).join('') || `<tr><td colspan="4" class="empty-state">---</td></tr>`);

    // Baseline Delta Chips
    if (S.baseline) {
      const dRam = +(ram - Number(S.baseline.RAMPercent || ram)).toFixed(1);
      const dCpu = +(cpu - Number(S.baseline.CpuPercent || cpu)).toFixed(1);
      const dPr  = Number(tel.ProcessCount || 0) - Number(S.baseline.ProcessCount || tel.ProcessCount || 0);
      const chip = (lbl, val, unit, invertGood) => {
        const good = invertGood ? val <= 0 : val >= 0;
        const sign = val > 0 ? '+' : '';
        return `<span class="delta-chip ${val === 0 ? '' : (good ? 'delta-good' : 'delta-bad')}">${esc(lbl)}: <strong class="ltr-iso">${sign}${val}${unit}</strong></span>`;
      };
      setHtml('baseline-deltas',
        chip(S.lang === 'ar' ? 'تغيّر الرام' : 'RAM Δ', dRam, '%', true) +
        chip(S.lang === 'ar' ? 'تغيّر المعالج' : 'CPU Δ', dCpu, '%', true) +
        chip(S.lang === 'ar' ? 'العمليات' : 'Procs Δ', dPr, '', true)
      );
    }

    updateHeroGauge();
  }

  function renderProfile(p) {
    if (!p) return;
    S.profile = p;
    const cpu = (p.CPU && p.CPU.Name) || p.CPUName || 'CPU';
    const ramVal = (p.RAM && p.RAM.InstalledGB) || p.RAMGB || '?';
    const ram = `${ramVal}GB RAM`;
    const disk = p.OSDiskClass || 'Disk';
    const gpu = (Array.isArray(p.GPUs) && p.GPUs[0] && p.GPUs[0].Name) || p.GPUName || 'GPU';
    setText('hw-strip', `${cpu} · ${ram} · ${disk}`);
    const traits = p.Traits || {};
    const flags = [];
    if (traits.IsLaptop) flags.push('Laptop');
    if (traits.IsModernStandby) flags.push('S0ix');
    if (traits.HasVanguard) flags.push('Vanguard Guard');
    if (traits.IsHybridCPU) flags.push('Hybrid P/E');
    if (traits.IsWin11_24H2Plus) flags.push('Win11 24H2+');
    setText('hero-hw-summary', `${p.OSCaption || p.OSName || 'Windows'} (Build ${p.OSBuild || '?'}) · ${gpu} · ${p.OSDiskModel || p.OSDiskMedia || disk}${flags.length ? ' · [' + flags.join(' · ') + ']' : ''}`);
    setText('os-disk-badge', `${disk} (${p.OSDiskMedia || p.OSDiskBus || '?'})`);
  }

  // 8. Tweaks Renderer (with Glass-Box [Code] Inspector button!)
  function renderTweaks(data) {
    if (!data) return;
    S.tweaksData = data;
    const list = Array.isArray(data.Tweaks) ? data.Tweaks : [];
    const byCat = { CPU: [], RAM: [], Boot: [], Storage: [], Shell: [], GPU: [], Network: [], Privacy: [] };
    list.forEach((tw) => {
      if (byCat[tw.Category]) byCat[tw.Category].push(tw);
    });

    Object.keys(byCat).forEach((cat) => {
      const boxId = `tweaks-${cat}`;
      const rows = byCat[cat].map((tw) => {
        const rCls = tw.Risk === 'Safe' ? 'b-ok' : (tw.Risk === 'Medium' ? 'b-warn' : 'b-err');
        return `<div class="tweak-row" id="tw-row-${esc(tw.Id)}">
          <div class="tweak-info">
            <div class="tweak-title">
              <span>${esc(pickLang(tw.TitleAr, tw.TitleEn))}</span>
              <span class="badge ${rCls}">${esc(tw.Risk)}</span>
              ${tw.AppliesWhen ? `<span class="badge b-neutral ltr-iso">${esc(tw.AppliesWhen)}</span>` : ''}
            </div>
            <div class="tweak-desc">${esc(pickLang(tw.DescAr, tw.DescEn))}</div>
          </div>
          <div class="tweak-actions">
            <button class="btn btn-ghost btn-xs" data-action="inspect-tweak" data-tid="${esc(tw.Id)}">&lt;/&gt; ${esc(t('btnCode'))}</button>
            <label class="switch">
              <input type="checkbox" ${tw.Enabled ? 'checked' : ''} data-change="toggle-tweak" data-tid="${esc(tw.Id)}">
              <span class="slider"></span>
            </label>
          </div>
        </div>`;
      }).join('');
      setHtml(boxId, rows || `<div class="empty-state">---</div>`);
    });

    if (data.Pagefile) {
      const pf = data.Pagefile;
      setText('pf-status', pf.AutoManaged ? 'Windows Auto' : `Fixed: ${pf.InitialMB}-${pf.MaxMB} MB`);
    }
    if (data.WindowsUpdateMode) {
      document.querySelectorAll('#wu-mode-btns button').forEach((b) => {
        b.classList.toggle('btn-primary', b.dataset.mode === data.WindowsUpdateMode);
        b.classList.toggle('btn-outline', b.dataset.mode !== data.WindowsUpdateMode && b.dataset.mode !== 'Disabled');
      });
    }
  }

  // 9. Hub 2 — Advisor, Myth Detox, Benchmarks, Crash Doctor, Self-Test
  function renderRecs(data) {
    if (!data) return;
    S.recs = data;
    const allItems = Array.isArray(data.Items) ? data.Items : (Array.isArray(data.Recommendations) ? data.Recommendations : []);
    const rf = S.recsFilter || 'all';
    const items = rf === 'all' ? allItems : allItems.filter((r) => (r.Risk || 'Safe') === rf);
    setText('pill-recs', allItems.length);
    setText('recs-count-badge', `${items.length}/${allItems.length}`);
    setText('recs-hw-summary', data.HardwareSummary || '---');
    setHtml('recs-list', items.map((r) => {
      const pCls = r.Risk === 'Safe' ? 'b-ok' : (r.Risk === 'Medium' ? 'b-warn' : 'b-err');
      return `<div class="tweak-row">
        <div class="tweak-info">
          <div class="tweak-title"><span>${esc(pickLang(r.TitleAr, r.TitleEn))}</span><span class="badge ${pCls}">${esc(r.Risk || 'Safe')}</span></div>
          <div class="tweak-desc">${esc(pickLang(r.ReasonAr, r.ReasonEn))}</div>
        </div>
        <button class="btn btn-primary btn-xs" data-action="apply-rec" data-kind="${esc(r.Kind)}" data-target="${esc(r.Target)}">${esc(t('btnApply'))}</button>
      </div>`;
    }).join('') || `<div class="empty-state">${esc(t('emptyClean'))}</div>`);
  }

  function renderDetox(data) {
    if (!data) return;
    S.detox = data;
    const issues = Array.isArray(data.Issues) ? data.Issues : [];
    setHtml('detox-list', issues.map((x) => {
      const sCls = x.Severity === 'Critical' ? 'b-err' : (x.Severity === 'High' ? 'b-err' : 'b-warn');
      return `<div class="tweak-row">
        <div class="tweak-info">
          <div class="tweak-title"><span>${esc(pickLang(x.TitleAr, x.TitleEn))}</span><span class="badge ${sCls}">${esc(x.Severity)}</span></div>
          <div class="tweak-desc">${esc(pickLang(x.ImpactAr, x.ImpactEn))}</div>
        </div>
        <button class="btn btn-primary btn-xs" data-action="detox-fix" data-id="${esc(x.Id)}">${esc(t('btnFix'))}</button>
      </div>`;
    }).join('') || `<div class="empty-state">${esc(t('emptyClean'))}</div>`);
    updateHeroGauge();
  }

  function renderBenchmarks(data) {
    if (!data) return;
    const hist = Array.isArray(data.Runs) ? data.Runs : (Array.isArray(data.History) ? data.History : []);
    if (data.Delta) {
      const d = data.Delta;
      setHtml('bench-delta-chips',
        `<span class="delta-chip ${d.HealthScoreDiff >= 0 ? 'delta-good' : 'delta-bad'}">Health Δ: <strong class="ltr-iso">${d.HealthScoreDiff >= 0 ? '+' : ''}${esc(d.HealthScoreDiff)}</strong></span>` +
        `<span class="delta-chip ${d.RamSavedMB >= 0 ? 'delta-good' : 'delta-bad'}">RAM Saved: <strong class="ltr-iso">${d.RamSavedMB >= 0 ? '+' : ''}${esc(d.RamSavedMB)} MB</strong></span>` +
        `<span class="delta-chip ${d.RunningSvcsDiff <= 0 ? 'delta-good' : 'delta-bad'}">Services Δ: <strong class="ltr-iso">${d.RunningSvcsDiff > 0 ? '+' : ''}${esc(d.RunningSvcsDiff)}</strong></span>`
      );
    } else {
      setHtml('bench-delta-chips', '');
    }
    setHtml('bench-history-body', [...hist].reverse().map((b) =>
      `<tr><td><span class="badge ${b.Tag === 'After' ? 'b-ok' : 'b-info'}">${esc(b.Tag)}</span></td>` +
      `<td class="ltr-iso">${esc(b.Timestamp)}</td><td class="ltr-iso"><strong>${esc(b.HealthScore)}</strong></td>` +
      `<td class="ltr-iso">${esc(b.RAMUsedGB)} GB (${esc(b.RAMUsedPct)}%)</td><td class="ltr-iso">${esc(b.RunningServices)}</td>` +
      `<td class="ltr-iso">${esc(b.CpuScore)}</td><td class="ltr-iso">${esc(b.DiskWriteMBps)}/${esc(b.DiskReadMBps)} MB/s</td></tr>`
    ).join('') || `<tr><td colspan="7" class="empty-state">---</td></tr>`);
  }

  function renderDoctor(data) {
    if (!data) return;
    S.doctor = data;
    const c = data.Counts || {};
    setHtml('doctor-counts',
      `<span class="delta-chip">Kernel-Power 41: <strong class="ltr-iso">${esc(c.KernelPower41 || 0)}</strong></span>` +
      `<span class="delta-chip">WHEA Hardware: <strong class="ltr-iso">${esc(c.WheaErrors || 0)}</strong></span>` +
      `<span class="delta-chip">Disk I/O: <strong class="ltr-iso">${esc(c.DiskErrors || 0)}</strong></span>` +
      `<span class="delta-chip">GPU TDR: <strong class="ltr-iso">${esc(c.GpuTdr || 0)}</strong></span>` +
      `<span class="delta-chip">BSOD / Dumps: <strong class="ltr-iso">${esc(c.BugChecks || 0)} / ${esc(c.Minidumps || 0)}</strong></span>`
    );
    const rawItems = Array.isArray(data.Findings) ? data.Findings : (Array.isArray(data.Diagnoses) ? data.Diagnoses : []);
    const df = ($('doctor-filter') && $('doctor-filter').value) || 'all';
    const items = df === 'all' ? rawItems : rawItems.filter((d) => (d.Severity || '') === df);
    setHtml('doctor-list', items.map((d) => {
      const cls = d.Severity === 'Critical' ? 'b-err' : (d.Severity === 'Warn' ? 'b-warn' : 'b-ok');
      return `<div class="tweak-row"><div class="tweak-info">
        <div class="tweak-title"><span>${esc(pickLang(d.TitleAr, d.TitleEn))}</span><span class="badge ${cls}">${esc(d.Severity)}</span></div>
        <div class="tweak-desc">${esc(pickLang(d.AdviceAr || d.FixAr, d.AdviceEn || d.FixEn))}</div>
      </div></div>`;
    }).join('') || `<div class="empty-state">${esc(t('emptyClean'))}</div>`);
  }

  function renderSelfTest(data) {
    if (!data) return;
    const checks = Array.isArray(data.Checks) ? data.Checks : [];
    const passed = checks.filter((c) => c.Pass).length;
    const badge = $('selftest-summary-badge');
    if (badge) {
      badge.textContent = `${passed}/${checks.length} PASS`;
      badge.className = `badge ltr-iso ${passed === checks.length && checks.length > 0 ? 'b-ok' : 'b-warn'}`;
    }
    setHtml('selftest-list', checks.map((c) =>
      `<div class="tweak-row"><div class="tweak-info">
        <div class="tweak-title"><span>${esc(c.Name)}</span><span class="badge ${c.Pass ? 'b-ok' : 'b-err'}">${c.Pass ? 'PASS' : 'FAIL'}</span></div>
        <div class="tweak-desc ltr-iso">${esc(c.Detail)}</div>
      </div></div>`
    ).join(''));
  }

  // 10. Hub 3 — Performance (Hidden Power, Boot, Startup, Tasks)
  function renderHiddenPower(data) {
    if (!data) return;
    S.power = data;
    document.querySelectorAll('#live-mode-group .seg-btn').forEach((b) => {
      b.classList.toggle('active', b.dataset.mode === data.ActiveLiveMode);
    });
    const list = Array.isArray(data.Settings) ? data.Settings : [];
    setHtml('hidden-power-list', list.map((s) => {
      const opts = (s.Options || []).map((o) =>
        `<option value="${esc(o.Val)}" ${Number(s.CurrentAC) === Number(o.Val) ? 'selected' : ''}>${esc(o.Label)}</option>`
      ).join('');
      const dcOpts = (s.Options || []).map((o) =>
        `<option value="${esc(o.Val)}" ${Number(s.CurrentDC) === Number(o.Val) ? 'selected' : ''}>${esc(o.Label)}</option>`
      ).join('');
      return `<div class="tweak-row">
        <div class="tweak-info">
          <div class="tweak-title">${esc(pickLang(s.TitleAr, s.TitleEn))}</div>
          <div class="tweak-desc ltr-iso">AC: ${s.CurrentAC == null ? 'Default' : s.CurrentAC} · DC: ${s.CurrentDC == null ? 'Default' : s.CurrentDC}</div>
        </div>
        <div class="tweak-actions">
          <span class="muted">AC</span><select class="select" id="hp-ac-${esc(s.Id)}">${opts}</select>
          <span class="muted">DC</span><select class="select" id="hp-dc-${esc(s.Id)}">${dcOpts}</select>
          <button class="btn btn-primary btn-xs" data-action="set-hidden-power" data-id="${esc(s.Id)}">${esc(t('btnApply'))}</button>
        </div>
      </div>`;
    }).join('') || `<div class="empty-state">---</div>`);
  }

  function renderBootAnalyzer(data) {
    if (!data) return;
    S.boot = data;
    setHtml('boot-summary',
      `<span class="delta-chip">Latest Boot: <strong class="ltr-iso">${esc(data.LatestBootSec || '--')}s</strong></span>` +
      `<span class="delta-chip">Average Boot: <strong class="ltr-iso">${esc(data.AverageBootSec || '--')}s</strong></span>`
    );
    const items = Array.isArray(data.Culprits) ? data.Culprits : [];
    setHtml('boot-culprits-body', items.map((x) =>
      `<tr><td><span class="badge b-warn">${esc(x.Kind)}</span></td><td class="ltr-iso">${esc(x.Name)}</td>` +
      `<td class="ltr-iso">${esc(x.DelayMs || 0)} ms</td><td>` +
      (x.Actionable && x.Actionable.Kind === 'Service'
        ? `<button class="btn btn-outline btn-xs" data-action="svc-ctrl" data-svc="${esc(x.Actionable.Name)}" data-act="Manual">Manual</button>`
        : '<span class="muted">---</span>') +
      `</td></tr>`
    ).join('') || `<tr><td colspan="4" class="empty-state">${esc(t('emptyClean'))}</td></tr>`);
  }

  function renderStartup(data) {
    if (!data) return;
    S.startup = data;
    const st = Array.isArray(data.StartupItems) ? data.StartupItems : [];
    setHtml('startup-body', st.map((i) =>
      `<tr><td class="ltr-iso"><strong>${esc(i.Name)}</strong><div class="muted" style="font-size:11px">${esc((i.Command || '').slice(0, 56))}</div></td>` +
      `<td><span class="badge b-neutral">${esc(i.Source)}</span></td>` +
      `<td><label class="switch"><input type="checkbox" ${i.Enabled ? 'checked' : ''} data-change="toggle-startup" data-src="${esc(i.Source)}" data-name="${esc(i.Name)}"><span class="slider"></span></label></td></tr>`
    ).join('') || `<tr><td colspan="3" class="empty-state">---</td></tr>`);

    const tks = Array.isArray(data.ScheduledTasks) ? data.ScheduledTasks : [];
    setHtml('tasks-body', tks.map((tk) =>
      `<tr><td class="ltr-iso"><strong>${esc(tk.TaskName)}</strong><div class="muted" style="font-size:11px">${esc(tk.TaskPath)}</div></td>` +
      `<td><label class="switch"><input type="checkbox" ${tk.Enabled ? 'checked' : ''} data-change="toggle-task" data-tpath="${esc(tk.TaskPath)}" data-tname="${esc(tk.TaskName)}"><span class="slider"></span></label></td></tr>`
    ).join('') || `<tr><td colspan="2" class="empty-state">---</td></tr>`);
  }

  // 11. Hub 4 — Storage SMART, Junk, Browsers, Shaders, WinSxS, Space, Duplicates, Env
  function renderSmart(data) {
    if (!data) return;
    S.smart = data;
    const list = Array.isArray(data.Drives) ? data.Drives : [];
    setHtml('smart-drives-grid', list.map((d) => {
      const cls = d.Status === 'Healthy' ? 'b-ok' : (d.Status === 'Critical' ? 'b-err' : 'b-warn');
      return `<div class="card" style="margin:0;padding:12px">
        <div class="card-head" style="margin-bottom:6px">
          <strong class="ltr-iso">${esc(d.Model)}</strong>
          <span class="badge ${cls}">${esc(d.Status)}</span>
        </div>
        <div class="muted ltr-iso" style="margin-bottom:8px">${esc(d.MediaType)} · ${esc(d.BusType)} · ${esc(d.SizeGB)} GB</div>
        <div class="delta-strip">
          <span class="delta-chip">Temp: <strong class="ltr-iso">${d.TempC != null ? d.TempC + '°C' : 'N/A'}</strong></span>
          <span class="delta-chip">Life Left: <strong class="ltr-iso">${d.LifeLeftPct != null ? d.LifeLeftPct + '%' : 'N/A'}</strong></span>
          <span class="delta-chip">POH: <strong class="ltr-iso">${d.PowerOnHours != null ? d.PowerOnHours + 'h' : 'N/A'}</strong></span>
          <span class="delta-chip">Errors: <strong class="ltr-iso">${esc((d.ReadErrors || 0) + (d.WriteErrors || 0))}</strong></span>
        </div>
        ${d.Note ? `<div class="muted" style="margin-top:6px;font-size:11px">${esc(d.Note)}</div>` : ''}
      </div>`;
    }).join('') || `<div class="empty-state">---</div>`);
  }

  function renderCleanup(data) {
    if (!data) return;
    S.cleanup = data;
    const items = Array.isArray(data.Items) ? data.Items : (Array.isArray(data.Categories) ? data.Categories : []);
    setHtml('junk-list', items.map((c) =>
      `<label class="tweak-row" style="cursor:pointer">
        <div class="tweak-info">
          <div class="tweak-title"><input type="checkbox" class="junk-cb" value="${esc(c.Id)}" ${c.SafeAuto ? 'checked' : ''}> <span>${esc(pickLang(c.LabelAr || c.NameAr, c.LabelEn || c.NameEn))}</span></div>
          <div class="tweak-desc ltr-iso">${esc(c.SizeMB)} MB · ${esc(c.Files || c.FileCount || 0)} files</div>
        </div>
        <span class="badge b-neutral ltr-iso">${esc(c.SizeMB)} MB</span>
      </label>`
    ).join('') || `<div class="empty-state">---</div>`);
  }

  function renderBrowsers(data) {
    if (!data) return;
    const list = Array.isArray(data.Browsers) ? data.Browsers : [];
    setHtml('browser-list', list.map((b) =>
      `<label class="tweak-row" style="cursor:pointer">
        <div class="tweak-info">
          <div class="tweak-title"><input type="checkbox" class="browser-cb" value="${esc(b.Id)}" ${b.Running ? 'disabled' : 'checked'}> <strong>${esc(b.Name)}</strong>
            ${b.Running ? `<span class="badge b-warn">${esc(t('runningLbl'))}</span>` : `<span class="badge b-ok ltr-iso">${esc(b.CacheMB || b.SizeMB || 0)} MB</span>`}
          </div>
          <div class="tweak-desc">${esc(b.Profiles || 1)} profile(s)</div>
        </div>
      </label>`
    ).join('') || `<div class="empty-state">---</div>`);
  }

  function renderShaders(data) {
    if (!data) return;
    const list = Array.isArray(data.Items) ? data.Items : (Array.isArray(data.Caches) ? data.Caches : []);
    setHtml('shader-list', list.map((s) =>
      `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title">${esc(s.Name || s.Vendor)}</div><div class="tweak-desc ltr-iso">${esc(s.Path || '')}</div></div>` +
      `<span class="badge b-neutral ltr-iso">${esc(s.SizeMB)} MB</span></div>`
    ).join('') || `<div class="empty-state">0 MB</div>`);
  }

  function renderWinSxS(data) {
    if (!data) return;
    S.winsxs = data;
    setHtml('winsxs-box',
      `<div class="delta-strip">` +
      `<span class="delta-chip">hiberfil.sys: <strong class="ltr-iso">${esc(data.HiberfilGB)} GB</strong></span>` +
      `<span class="delta-chip">Delivery Opt Cache: <strong class="ltr-iso">${esc(data.DOCacheMB)} MB</strong></span>` +
      `<span class="delta-chip">WU Download: <strong class="ltr-iso">${esc(data.WUCacheMB)} MB</strong></span>` +
      `</div><div style="margin-top:6px">${esc(pickLang(data.SafeNoteAr, data.SafeNoteEn))}</div>`
    );
  }

  function renderSpace(data) {
    if (!data) return;
    const folders = Array.isArray(data.Folders) ? data.Folders : (Array.isArray(data.FolderSummary) ? data.FolderSummary : []);
    setHtml('space-folders', folders.map((f) =>
      `<span class="delta-chip">${esc(f.Name)}: <strong class="ltr-iso">${esc(f.SizeMB)} MB</strong></span>`
    ).join(''));
    const files = Array.isArray(data.LargeFiles) ? data.LargeFiles : [];
    setHtml('space-files-body', files.map((f) =>
      `<tr><td class="ltr-iso" title="${esc(f.Path)}"><strong>${esc(f.Name)}</strong><div class="muted" style="font-size:11px">${esc((f.Path || '').slice(0, 52))}</div></td>` +
      `<td class="ltr-iso">${esc(f.SizeMB)} MB</td>` +
      `<td><button class="btn btn-danger btn-xs" data-action="recycle-file" data-path="${esc(f.Path)}" data-refresh="space">${esc(t('btnRecycle'))}</button></td></tr>`
    ).join('') || `<tr><td colspan="3" class="empty-state">${esc(t('emptyClean'))}</td></tr>`);
  }

  function renderDuplicates(data) {
    if (!data) return;
    const groups = Array.isArray(data.Groups) ? data.Groups : [];
    setHtml('dup-list', groups.map((g) => {
      const files = (g.Files || []).map((f, idx) =>
        `<div class="tweak-row" style="margin-top:6px"><div class="tweak-info"><div class="tweak-desc ltr-iso">${esc(f)}</div></div>` +
        (idx === 0
          ? `<span class="badge b-ok">Keep</span>`
          : `<button class="btn btn-danger btn-xs" data-action="recycle-file" data-path="${esc(f)}" data-refresh="dups">${esc(t('btnRecycle'))}</button>`) +
        `</div>`
      ).join('');
      return `<div class="card" style="margin:0;padding:10px">
        <div class="card-head" style="margin-bottom:4px"><strong class="ltr-iso">${esc(g.SizeMB)} MB × ${esc(g.Count)}</strong><span class="badge b-warn ltr-iso">Wasted ${esc(g.WastedMB)} MB</span></div>
        ${files}
      </div>`;
    }).join('') || `<div class="empty-state">${esc(t('emptyClean'))}</div>`);
  }

  function renderEnvShortcuts(data) {
    if (!data) return;
    const dead = Array.isArray(data.DeadPaths) ? data.DeadPaths : (Array.isArray(data.DeadPathEntries) ? data.DeadPathEntries : []);
    const broken = Array.isArray(data.BrokenShortcuts) ? data.BrokenShortcuts : [];
    S._brokenShortcuts = broken.map((b) => b.ShortcutPath);
    const html = [
      ...dead.map((d) => `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title"><span class="badge b-warn">Dead PATH (${esc(d.Scope)})</span></div><div class="tweak-desc ltr-iso">${esc(d.Path || d.Entry)}</div></div></div>`),
      ...broken.map((b) => `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title"><span class="badge b-err">Broken .lnk</span> ${esc(b.Name)}</div><div class="tweak-desc ltr-iso">${esc(b.MissingTarget || b.Target)}</div></div></div>`)
    ].join('');
    setHtml('env-short-list', html || `<div class="empty-state">${esc(t('emptyClean'))}</div>`);
  }

  // 12. Hub 5 — WinGet, Apps, Leftovers, Context Menu
  function renderWinGet() {
    if (!S.winget) return;
    const q = (($('wg-search') && $('wg-search').value) || '').trim().toLowerCase();
    const list = (Array.isArray(S.winget.Apps) ? S.winget.Apps : []).filter((a) =>
      !q || (a.Name || '').toLowerCase().includes(q) || (a.Category || '').toLowerCase().includes(q) || (a.Id || '').toLowerCase().includes(q)
    );
    setHtml('winget-grid', list.map((a) => {
      const sel = S.wgSelected.has(a.Id);
      return `<div class="wg-card ${sel ? 'selected' : ''}" data-action="wg-toggle" data-id="${esc(a.Id)}">
        <div class="wg-cat">${esc(a.Category)}</div>
        <div class="wg-name">${esc(a.Name)}</div>
        <div class="wg-id ltr-iso">${esc(a.Id)}</div>
      </div>`;
    }).join('') || `<div class="empty-state">---</div>`);
    updateWinGetTray();
  }

  function updateWinGetTray() {
    const tray = $('wg-sticky-tray');
    if (!tray) return;
    const n = S.wgSelected.size;
    tray.classList.toggle('hidden', n === 0);
    setText('wg-sel-count', t('wgSelectedFmt').replace('{n}', n));
  }

  function renderApps() {
    if (!S.apps) return;
    const qU = (($('uwp-search') && $('uwp-search').value) || '').trim().toLowerCase();
    const qW = (($('win32-search') && $('win32-search').value) || '').trim().toLowerCase();
    const uwps = (Array.isArray(S.apps.UWPApps) ? S.apps.UWPApps : []).filter((a) => !qU || (a.Name || '').toLowerCase().includes(qU));
    const w32s = (Array.isArray(S.apps.Win32Apps) ? S.apps.Win32Apps : []).filter((a) => !qW || (a.Name || '').toLowerCase().includes(qW));

    setHtml('uwp-body', uwps.map((a) =>
      `<tr><td class="ltr-iso"><strong>${esc(a.Name)}</strong> ${a.SafeBloat ? '<span class="badge b-warn">Bloat</span>' : ''}</td><td>` +
      (a.Protected
        ? `<span class="badge b-ok">${esc(t('protectedLbl'))}</span>`
        : `<button class="btn btn-danger btn-xs" data-action="remove-app" data-kind="UWP" data-id="${esc(a.Name)}">${esc(t('btnRemove'))}</button>`) +
      `</td></tr>`
    ).join('') || `<tr><td colspan="2" class="empty-state">---</td></tr>`);

    setHtml('win32-body', w32s.map((a) =>
      `<tr><td class="ltr-iso"><strong>${esc(a.Name)}</strong><div class="muted" style="font-size:11px">${esc(a.Publisher || '')}</div></td>` +
      `<td class="ltr-iso">${esc(a.SizeMB || 0)} MB</td>` +
      `<td><button class="btn btn-danger btn-xs" data-action="remove-app" data-kind="Win32" data-id="${esc(a.Id || a.Name)}" data-name="${esc(a.Name)}">${esc(t('btnRemove'))}</button></td></tr>`
    ).join('') || `<tr><td colspan="3" class="empty-state">---</td></tr>`);
  }

  function renderLeftovers(data) {
    if (!data) return;
    S.leftovers = data;
    const items = Array.isArray(data.Items) ? data.Items : [];
    setHtml('leftovers-list', items.map((i) =>
      `<div class="tweak-row"><div class="tweak-info">
        <div class="tweak-title ltr-iso"><strong>${esc(i.Name)}</strong> <span class="badge b-warn">${esc(i.SizeMB)} MB</span></div>
        <div class="tweak-desc ltr-iso">${esc(i.Path)} · ${esc(i.Modified)}</div>
      </div><button class="btn btn-danger btn-xs" data-action="clean-leftover" data-path="${esc(i.Path)}">${esc(t('btnRecycle'))}</button></div>`
    ).join('') || `<div class="empty-state">${esc(t('emptyClean'))}</div>`);
  }

  function renderContextMenu(data) {
    if (!data) return;
    const items = Array.isArray(data.Items) ? data.Items : [];
    setHtml('ctxmenu-body', items.map((i) =>
      `<tr><td class="ltr-iso"><strong>${esc(i.Name)}</strong><div class="muted" style="font-size:11px">${esc(i.DllPath || i.CLSID)}</div></td>` +
      `<td><span class="badge b-neutral">${esc(i.Scope)}</span></td>` +
      `<td><label class="switch"><input type="checkbox" ${i.Enabled ? 'checked' : ''} data-change="toggle-ctxmenu" data-clsid="${esc(i.CLSID)}"><span class="slider"></span></label></td></tr>`
    ).join('') || `<tr><td colspan="3" class="empty-state">---</td></tr>`);
  }

  // 13. Hub 6 — Gaming, Display EDID, Tunero, Jitter, DNS Race, Wi-Fi
  function renderDisplayEdid(data) {
    if (!data) return;
    S.display = data;
    const list = Array.isArray(data.Displays) ? data.Displays : [];
    setHtml('display-edid-list', list.map((d) =>
      `<div class="tweak-row"><div class="tweak-info">
        <div class="tweak-title ltr-iso"><strong>${esc(d.PanelModel)}</strong> <span class="badge ${d.SubOptimalHz ? 'b-warn' : 'b-ok'}">${esc(d.CurrentHz)}Hz / Max ${esc(d.MaxHz)}Hz</span></div>
        <div class="tweak-desc ltr-iso">${esc(d.Adapter)} · ${esc(d.Resolution)} · ${esc(d.BitsPerPixel)}-bit${d.Year ? ' · ' + d.Year : ''}</div>
      </div></div>`
    ).join('') || `<div class="empty-state">---</div>`);
  }

  function renderTunero(data) {
    if (!data) return;
    const checks = Array.isArray(data.Checks) ? data.Checks : [];
    setHtml('tunero-list', checks.map((c) => {
      const cls = c.Status === 'OK' ? 'b-ok' : (c.Status === 'Warn' ? 'b-warn' : 'b-info');
      return `<div class="tweak-row"><div class="tweak-info">
        <div class="tweak-title"><span>${esc(pickLang(c.TitleAr, c.TitleEn))}</span><span class="badge ${cls}">${esc(c.Status)}</span></div>
        <div class="tweak-desc">${esc(pickLang(c.DetailAr, c.DetailEn))}</div>
      </div></div>`;
    }).join(''));
  }

  function renderWifi(live, profiles) {
    if (live) {
      setHtml('wifi-live-box',
        `<span class="delta-chip">SSID: <strong class="ltr-iso">${esc(live.SSID || 'Disconnected')}</strong></span>` +
        `<span class="delta-chip">Signal: <strong class="ltr-iso">${esc(live.Signal || '--')}</strong></span>` +
        `<span class="delta-chip">Radio: <strong class="ltr-iso">${esc(live.Radio || '--')}</strong></span>` +
        `<span class="delta-chip">Rx/Tx: <strong class="ltr-iso">${esc(live.RxMbps || '--')}/${esc(live.TxMbps || '--')} Mbps</strong></span>`
      );
    }
    if (profiles) {
      const list = Array.isArray(profiles.Profiles) ? profiles.Profiles : [];
      setHtml('wifi-profiles-body', list.map((p, idx) =>
        `<tr><td class="ltr-iso"><strong>${esc(p.SSID)}</strong></td>` +
        `<td class="ltr-iso" id="wifi-key-${idx}">${esc(p.KeyMasked || '••••••••')}</td>` +
        `<td class="btn-row"><button class="btn btn-outline btn-xs" data-action="wifi-reveal" data-ssid="${esc(p.SSID)}" data-idx="${idx}">${esc(t('btnReveal'))}</button>` +
        `<button class="btn btn-danger btn-xs" data-action="wifi-forget" data-ssid="${esc(p.SSID)}">${esc(t('btnForget'))}</button></td></tr>`
      ).join('') || `<tr><td colspan="3" class="empty-state">---</td></tr>`);
    }
  }

  // 14. Hub 7 — Services, Processes, Ports, Firewall, Ghosts, SleepStudy, Diagnostics
  function renderServices() {
    if (!S.services) return;
    const list = Array.isArray(S.services.Services) ? S.services.Services : [];
    const recCount = list.filter((x) => x.NeedsOptimization).length;
    setText('pill-svcs', recCount);

    const q = (($('svc-search') && $('svc-search').value) || '').trim().toLowerCase();
    const filtered = list.filter((s) => {
      if (S.svcTier === 'recommended' && !s.NeedsOptimization) return false;
      if (S.svcTier !== 'all' && S.svcTier !== 'recommended' && s.Tier !== S.svcTier) return false;
      if (!q) return true;
      return (s.Name || '').toLowerCase().includes(q) || (s.DisplayName || '').toLowerCase().includes(q) || (s.DescAr || '').toLowerCase().includes(q);
    }).slice(0, 180);

    setHtml('svcs-body', filtered.map((s) => {
      const tCls = s.Tier === 'Critical' ? 'b-err' : (s.Tier === 'SafeToDisable' ? 'b-ok' : (s.Tier === 'Manual' ? 'b-info' : 'b-warn'));
      const actions = s.Tier === 'Critical'
        ? `<span class="badge b-err">${esc(t('protectedLbl'))}</span>`
        : `<div class="btn-row"><button class="btn btn-outline btn-xs" data-action="svc-ctrl" data-svc="${esc(s.Name)}" data-act="Manual">Manual</button>` +
          `<button class="btn btn-danger btn-xs" data-action="svc-ctrl" data-svc="${esc(s.Name)}" data-act="Disabled">Disable</button>` +
          `<button class="btn btn-ghost btn-xs" data-action="svc-ctrl" data-svc="${esc(s.Name)}" data-act="Automatic">Auto</button></div>`;
      return `<tr id="svc-row-${esc(s.Name)}"><td class="ltr-iso"><strong>${esc(s.Name)}</strong><div class="muted" style="font-size:11px">${esc(s.DisplayName)}</div></td>` +
        `<td class="ltr-iso"><span class="badge ${s.Status === 'Running' ? 'b-ok' : 'b-neutral'}">${esc(s.Status)}</span><div class="muted" style="font-size:11px">${esc(s.StartType)}</div></td>` +
        `<td><span class="badge ${tCls}">${esc(s.Tier)}</span></td>` +
        `<td>${esc(pickLang(s.DescAr, s.DescEn))}</td><td>${actions}</td></tr>`;
    }).join('') || `<tr><td colspan="5" class="empty-state">---</td></tr>`);
  }

  function renderMonitor(data) {
    if (!data) return;
    S.monitor = data;
    const q = (($('proc-search') && $('proc-search').value) || '').trim().toLowerCase();
    const procs = (Array.isArray(data.Processes) ? data.Processes : []).filter((p) =>
      !q || (p.Name || '').toLowerCase().includes(q) || String(p.PID).includes(q)
    );
    setHtml('procs-body', procs.map((p) =>
      `<tr><td class="ltr-iso"><strong>${esc(p.Name)}</strong></td><td class="ltr-iso">${esc(p.PID)}</td>` +
      `<td class="ltr-iso">${esc(p.RAM_MB)} MB</td><td class="ltr-iso">${esc(p.Priority || 'Normal')}</td>` +
      `<td>${p.Protected
        ? `<span class="badge b-ok">${esc(t('protectedLbl'))}</span>`
        : `<div class="btn-row"><button class="btn btn-outline btn-xs" data-action="proc-ctrl" data-pid="${esc(p.PID)}" data-name="${esc(p.Name)}" data-act="High">High</button>` +
          `<button class="btn btn-danger btn-xs" data-action="proc-ctrl" data-pid="${esc(p.PID)}" data-name="${esc(p.Name)}" data-act="Kill">${esc(t('btnKill'))}</button></div>`
      }</td></tr>`
    ).join('') || `<tr><td colspan="5" class="empty-state">---</td></tr>`);

    const ports = Array.isArray(data.Ports) ? data.Ports : [];
    setHtml('ports-body', ports.map((c) =>
      `<tr><td><span class="badge ${c.Protocol === 'UDP' ? 'b-warn' : 'b-info'}">${esc(c.Protocol || 'TCP')}</span></td>` +
      `<td class="ltr-iso"><strong>${esc(c.ProcessName)}</strong> (${esc(c.PID)})</td>` +
      `<td class="ltr-iso">${esc(c.LocalAddress)}</td><td class="ltr-iso">${esc(c.RemoteAddress)}</td>` +
      `<td class="ltr-iso">${esc(c.State)}</td></tr>`
    ).join('') || `<tr><td colspan="5" class="empty-state">---</td></tr>`);
  }

  function renderFirewall(data) {
    if (!data) return;
    const list = Array.isArray(data.Rules) ? data.Rules : [];
    setHtml('fw-rules-list', list.map((r) =>
      `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso">${esc(r.Name || r.RuleName)}</div><div class="tweak-desc ltr-iso">${esc(r.Program || r.ExePath)}</div></div>` +
      `<button class="btn btn-outline btn-xs" data-action="fw-unblock" data-path="${esc(r.Program || r.ExePath)}">${esc(t('btnUnblock'))}</button></div>`
    ).join('') || `<div class="empty-state">0 blocked apps</div>`);
  }

  function renderGhosts(data) {
    if (!data) return;
    S.ghosts = data;
    const list = Array.isArray(data.Devices) ? data.Devices : [];
    setHtml('ghosts-list', list.map((g) =>
      `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso">${esc(g.Name)} <span class="badge b-neutral">${esc(g.Class)}</span></div>` +
      `<div class="tweak-desc ltr-iso">${esc(g.InstanceId)}</div></div></div>`
    ).join('') || `<div class="empty-state">${esc(t('emptyClean'))}</div>`);
  }

  function renderSleepStudy(data) {
    if (!data) return;
    S.sleepstudy = data;
    setHtml('battery-sleep-box', `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso">${esc(data.Summary || '---')}</div></div></div>`);
  }

  function renderDiagnostics(data) {
    if (!data) return;
    S.diag = data;
    const devs = Array.isArray(data.ProblemDevices) ? data.ProblemDevices : [];
    const bsod = Array.isArray(data.Minidumps) ? data.Minidumps : [];
    const feats = Array.isArray(data.OptionalFeatures) ? data.OptionalFeatures : [];
    const html = [
      ...devs.map((d) => `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title"><span class="badge b-err">Device Err ${esc(d.ErrorCode)}</span> ${esc(d.Name)}</div></div></div>`),
      ...bsod.map((b) => `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title"><span class="badge b-warn">BSOD Dump</span> ${esc(b.Name)}</div><div class="tweak-desc ltr-iso">${esc(b.Date)} · ${esc(b.SizeKB)} KB</div></div></div>`),
      ...feats.map((f) => `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso">${esc(f.Label || f.Name)}</div><div class="tweak-desc ltr-iso">${esc(f.Name)}</div></div>` +
        `<div class="btn-row"><button class="btn btn-outline btn-xs" data-action="feat-set" data-feat="${esc(f.Name)}" data-en="1">Enable</button><button class="btn btn-ghost btn-xs" data-action="feat-set" data-feat="${esc(f.Name)}" data-en="0">Disable</button></div></div>`)
    ].join('');
    setHtml('diag-summary', html || `<div class="empty-state">${esc(t('emptyClean'))}</div>`);
  }

  // 15. Hub 8 — Security, AI Neutralizer, Autoruns, Pro Tools, Automation, Vault & Drift
  function renderSecurity(data) {
    if (!data) return;
    S.security = data;
    setText('pill-sec', `${data.Score || 0}`);
    setText('sec-score-badge', `${data.Score || 0}/100`);
    const checks = Array.isArray(data.Checks) ? data.Checks : [];
    setHtml('sec-checks-list', checks.map((c) => {
      const ok = c.Status === 'PASS' || c.Pass === true;
      return `<div class="tweak-row"><div class="tweak-info">
        <div class="tweak-title"><span>${esc(pickLang(c.TitleAr, c.TitleEn))}</span><span class="badge ${ok ? 'b-ok' : 'b-err'}">${esc(c.Status || (ok ? 'PASS' : 'RISK'))}</span></div>
        <div class="tweak-desc">${esc(c.Detail || '')}</div>
      </div>${(!ok && c.Fixable) ? `<button class="btn btn-primary btn-xs" data-action="sec-fix" data-id="${esc(c.Id)}">${esc(t('btnFix'))}</button>` : ''}</div>`;
    }).join(''));
    updateHeroGauge();
  }

  function renderDefExcl(data) {
    if (!data) return;
    const list = Array.isArray(data.Paths) ? data.Paths : [];
    setHtml('def-excl-list', list.map((p) =>
      `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso">${esc(p)}</div></div>` +
      `<button class="btn btn-danger btn-xs" data-action="rm-def-excl" data-path="${esc(p)}">${esc(t('btnRemove'))}</button></div>`
    ).join('') || `<div class="empty-state">0 exclusions</div>`);
  }

  function renderAiPolicies(data) {
    if (!data) return;
    S.ai = data;
    const items = Array.isArray(data.Items) ? data.Items : [];
    setHtml('ai-policies-list', items.map((i) =>
      `<div class="tweak-row"><div class="tweak-info">
        <div class="tweak-title"><span>${esc(pickLang(i.TitleAr, i.TitleEn))}</span><span class="badge ${i.Neutralized ? 'b-ok' : 'b-warn'}">${i.Neutralized ? 'Neutralized' : 'Active'}</span></div>
        <div class="tweak-desc">${esc(pickLang(i.DescAr, i.DescEn))} <span class="ltr-iso" style="opacity:.7">(${esc(i.PolicyPath)})</span></div>
      </div><label class="switch"><input type="checkbox" ${i.Neutralized ? 'checked' : ''} data-change="toggle-ai" data-id="${esc(i.Id)}"><span class="slider"></span></label></div>`
    ).join(''));
  }


  function renderDfirSnapshot(d) {
  const fb = $('dfir-findings-body');
  if (fb && d) {
    const fl = Array.isArray(d.findings) ? d.findings : [];
    fb.innerHTML = fl.length ? fl.slice(0, 80).map((f) => `<tr><td><span class="badge">${esc(f.severity || '')}</span></td><td>${esc(f.status || '')}</td><td class="ltr-iso">${esc((f.mitreTags || []).join(', '))}</td><td>${esc(f.engine || '')}</td><td>${esc(f.title || '')}</td></tr>`).join('') : '<tr><td colspan="5" class="muted">No high/review-required findings</td></tr>';
  }
  const nt = $('dfir-notes-text');
  if (nt && d && typeof d.notes === 'string' && document.activeElement !== nt) { nt.value = d.notes; }
    if (!d) return;
    setText('dfir-integrity-badge', d.verification ? d.verification.message : 'Not verified');
    setText('dfir-status-line', d.status ? `State: ${d.status.state || 'idle'} | Engine: ${d.status.activeEngine || 'Ready'} | Profile: ${d.status.profile || 'standard'} | Records: ${d.status.recordsSoFar || (d.manifest ? d.manifest.recordCount : 0)}` : 'Ready');
    S.dfirLast = d;
    if ($('dfir-lock-btn')) $('dfir-lock-btn').textContent = d.forensicLock ? '🔒 Forensic Lock ON' : t('btnDfirLock');
    const caseOpts = (d.cases || []).map((c) => `<option value="${esc(c.caseId)}">${esc(c.caseId)} (${esc(c.profile)})</option>`).join('');
    if ($('dfir-case-base') && !$('dfir-case-base').innerHTML) setHtml('dfir-case-base', caseOpts);
    if ($('dfir-case-target') && !$('dfir-case-target').innerHTML) setHtml('dfir-case-target', caseOpts);
    const treeRows = (d.processTree || []).map((p) => {
      const indent = '&nbsp;&nbsp;'.repeat(p.depth || 0) + (p.depth ? '↳ ' : '');
      return `<tr><td class="ltr-iso">${indent}${esc(p.name)}</td><td>${esc(p.pid)}</td><td class="ltr-iso">${esc(p.parentName || p.parentPid)}</td><td>${esc(p.signature)}</td><td class="ltr-iso">${esc(p.path || '—')}</td></tr>`;
    }).join('') || '<tr><td colspan="5" class="muted">No process tree yet.</td></tr>';
    setHtml('dfir-proctree-body', treeRows);
    const corrRows = (d.correlations || []).map((c) =>
      `<tr><td class="ltr-iso">${esc(c.relation)}</td><td class="ltr-iso">${esc(c.value)}</td><td>${esc(c.count)}</td><td>${esc(c.confidence || 50)}%</td><td>${esc(c.engines)}</td></tr>`
    ).join('') || '<tr><td colspan="5" class="muted">No correlations yet. Run a DFIR scan.</td></tr>';
    setHtml('dfir-corr-body', corrRows);

    const appRows = (d.approvals || []).map((a) => `
      <div class="tweak-row">
        <div><b>${esc(a.title)}</b><div class="muted ltr-iso">${esc(a.target)} · ${esc(a.status)}</div></div>
        <div class="btn-row">
          ${a.status === 'pending' ? `<button class="btn btn-primary btn-xs" data-action="dfir-approve" data-id="${esc(a.id)}" data-dec="${esc(a.suggestedAction || 'quarantine')}">${esc(a.suggestedAction || 'quarantine')}</button><button class="btn btn-outline btn-xs" data-action="dfir-approve" data-id="${esc(a.id)}" data-dec="reject">Reject</button>` : (a.rollbackData && !a.rollbackData.rolledBack ? `<button class="btn btn-outline btn-xs" data-action="dfir-rollback" data-id="${esc(a.id)}">Rollback</button>` : `<span class="badge">${esc(a.status)}</span>`)}
        </div>
      </div>`).join('') || '<div class="muted">No pending DFIR approvals.</div>';
    setHtml('dfir-approvals-list', appRows);

    const qRows = (d.quarantine || []).map((q) => `
      <div class="tweak-row">
        <div><b>Quarantined</b><div class="muted ltr-iso">${esc(q.originalPath)} · SHA256: ${esc(String(q.sha256 || '').slice(0, 16))}...</div></div>
        <div class="btn-row">
          ${!q.restored ? `<button class="btn btn-outline btn-xs" data-action="dfir-restore" data-id="${esc(q.id)}">Restore</button>` : '<span class="badge">Restored</span>'}
        </div>
      </div>`).join('');
    setHtml('dfir-quarantine-list', qRows);

    const q = (($('dfir-filter-input') && $('dfir-filter-input').value) || '').toLowerCase();
    const engF = ($('dfir-engine-filter') && $('dfir-engine-filter').value) || '';
    const evRows = (d.events || []).slice().reverse().filter((e) => (!engF || e.engine === engF) && (!q || String(e.title || '').toLowerCase().includes(q) || String(e.engine || '').toLowerCase().includes(q))).map((e) =>
      `<tr><td class="ltr-iso">${esc(e.timestamp || '')}</td><td>${esc(e.engine)}</td><td>${esc(e.title)}</td><td>${esc(e.severity)}</td></tr>`
    ).join('') || '<tr><td colspan="4" class="muted">No DFIR events recorded yet.</td></tr>';
    setHtml('dfir-events-body', evRows);
  }

  function renderAutoruns(data) {
    if (!data) return;
    S.autoruns = data;
    const items = Array.isArray(data.Items) ? data.Items : [];
    setHtml('autoruns-body', items.map((i) => {
      const rCls = i.Risk === 'High' ? 'b-err' : 'b-info';
      const canDis = i.Category === 'IFEO-Debugger' || i.Category === 'ScheduledTask';
      return `<tr><td class="ltr-iso"><span class="badge b-neutral">${esc(i.Mitre)}</span></td>` +
        `<td class="ltr-iso">${esc(i.Category)}</td><td class="ltr-iso"><strong>${esc(i.Name)}</strong></td>` +
        `<td class="ltr-iso" style="max-width:260px;overflow:hidden;text-overflow:ellipsis">${esc(i.Target)}</td>` +
        `<td><span class="badge ${rCls}">${esc(i.Risk)}</span></td><td>` +
        (canDis ? `<button class="btn btn-danger btn-xs" data-action="autorun-disable" data-cat="${esc(i.Category)}" data-target="${esc(i.Name)}">Disable</button>` : `<span class="muted">${esc(i.Signed)}</span>`) +
        `</td></tr>`;
    }).join('') || `<tr><td colspan="6" class="empty-state">${esc(t('emptyClean'))}</td></tr>`);
  }

  function renderHosts(data) {
    if (!data) return;
    S.hosts = data;
    const btn = $('btn-hosts-shield');
    if (btn) btn.textContent = data.ShieldActive
      ? (S.lang === 'ar' ? 'درع HOSTS مفعّل (اضغط للإيقاف)' : 'Shield ACTIVE (Click to Disable)')
      : (S.lang === 'ar' ? 'تفعيل درع HOSTS (28 نطاق)' : 'Enable HOSTS Shield (28 Trackers)');
    const entries = Array.isArray(data.CustomEntries) ? data.CustomEntries : [];
    setHtml('hosts-list', entries.map((e) =>
      `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso">${esc(e.IP)} → ${esc(e.Host)}</div></div>` +
      `<button class="btn btn-danger btn-xs" data-action="rm-hosts" data-host="${esc(e.Host)}">${esc(t('btnRemove'))}</button></div>`
    ).join('') || `<div class="empty-state">0 custom HOSTS entries</div>`);
  }

  function renderLicense(data) {
    if (!data) return;
    setText('lic-edition', `${data.Edition || 'Windows'} · ${data.StatusText || ''}`);
    setText('lic-key', data.OemKeyFull || data.OemKeyMasked || data.PartialKey || 'N/A');
  }

  function renderMsi(data) {
    if (!data) return;
    S.msi = data;
    const devs = Array.isArray(data.Devices) ? data.Devices : [];
    setHtml('msi-body', devs.map((d) =>
      `<tr><td class="ltr-iso"><strong>${esc(d.Name)}</strong></td><td><span class="badge b-neutral">${esc(d.Class)}</span></td>` +
      `<td>${d.BootCritical ? '<span class="badge b-warn">Boot Storage</span>' : '<span class="badge b-ok">Safe</span>'}</td>` +
      `<td><label class="switch"><input type="checkbox" ${d.MsiEnabled ? 'checked' : ''} data-change="toggle-msi" data-path="${esc(d.InstancePath)}" data-boot="${d.BootCritical ? '1' : '0'}"><span class="slider"></span></label></td></tr>`
    ).join('') || `<tr><td colspan="4" class="empty-state">---</td></tr>`);
  }

  function renderAutomation(auto, usb) {
    if (auto) {
      const cb = $('cb-gamemode');
      if (cb) cb.checked = !!(auto.GameMode && auto.GameMode.Enabled);
      const rules = Array.isArray(auto.ProcessRules) ? auto.ProcessRules : [];
      setHtml('proc-rules-list', rules.map((r) =>
        `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso">${esc(r.Name)} → <span class="badge b-info">${esc(r.Priority)}</span></div></div>` +
        `<button class="btn btn-danger btn-xs" data-action="rm-proc-rule" data-name="${esc(r.Name)}">${esc(t('btnRemove'))}</button></div>`
      ).join('') || `<div class="empty-state">0 sticky rules</div>`);
    }
    if (usb) {
      setHtml('usb-update-box', usb.Found
        ? `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title">USB Update Found: v${esc(usb.AvailableVersion)}</div><div class="tweak-desc ltr-iso">${esc(usb.SourcePath)}</div></div>` +
          `<button class="btn btn-ok btn-xs" data-action="apply-usb-upd" data-path="${esc(usb.SourcePath)}">Apply</button></div>`
        : `<div class="muted">${esc(usb.Message || 'No USB update bundle detected.')}</div>`);
    }
  }

  function renderDrift(data) {
    if (!data) return;
    S.drift = data;
    const snaps = Array.isArray(data.Snapshots) ? data.Snapshots : [];
    if (!snaps.length) {
      setHtml('drift-diff-box', `<div class="empty-state">${S.lang === 'ar' ? 'التقط لقطة مرجعية أولاً لتتبع تغييرات تحديثات ويندوز.' : 'Capture a Drift Baseline first to track Windows Update changes.'}</div>`);
    } else {
      setHtml('drift-diff-box', snaps.slice(0, 5).map((s) =>
        `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso">${esc(s.Id)}</div>` +
        `<div class="tweak-desc ltr-iso">${esc(s.CapturedAt)} · ${esc(s.TweaksCount)} tweaks · ${esc(s.AiCount)} AI policies · ${esc(s.AppCount)} apps</div></div></div>`
      ).join(''));
    }
  }

  function renderVault(data) {
    if (!data) return;
    S.vault = data;
    const snaps = Array.isArray(data.Snapshots) ? data.Snapshots : [];
    setHtml('vault-snaps-list', snaps.map((s) =>
      `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso"><strong>${esc(s.Id)}</strong></div>` +
      `<div class="tweak-desc ltr-iso">${esc(s.CreatedAt || '')}</div></div>` +
      `<button class="btn btn-outline btn-xs" data-action="vault-restore" data-sid="${esc(s.Id)}">${esc(t('btnRestore'))}</button></div>`
    ).join('') || `<div class="empty-state">---</div>`);

    const j = Array.isArray(data.Journal) ? data.Journal : [];
    setHtml('vault-journal-body', [...j].reverse().slice(0, 80).map((e) =>
      `<tr><td class="ltr-iso">${esc(e.Timestamp)}</td><td><span class="badge b-neutral">${esc(e.Kind)}</span></td>` +
      `<td class="ltr-iso">${esc(e.Target)}</td><td class="ltr-iso">${esc(e.Action)}</td>` +
      `<td><span class="badge ${e.Status === 'OK' ? 'b-ok' : (e.Status === 'DryRun' ? 'b-info' : 'b-err')}">${esc(e.Status)}</span></td>` +
      `<td>${e.HasUndo ? `<button class="btn btn-outline btn-xs" data-action="vault-undo" data-eid="${esc(e.Id)}">${esc(t('btnUndo'))}</button>` : '—'}</td></tr>`
    ).join('') || `<tr><td colspan="6" class="empty-state">---</td></tr>`);
  }

  function renderConsole(entries) {
    const list = Array.isArray(entries) ? entries : [];
    setText('console-count', `${list.length} entries`);
    setHtml('console-body', [...list].reverse().map((e) => {
      const cls = e.Status === 'OK' ? 'c-ok' : (e.Status === 'WARN' ? 'c-warn' : 'c-fail');
      return `<div class="console-line"><span class="c-ts">${esc(e.Time)}</span> <span class="${cls}">[${esc(e.Status)}]</span> <strong>${esc(e.Cmd)}</strong> (${esc(e.Ms)}ms) — ${esc(e.Msg)}</div>`;
    }).join(''));
  }

  // 16. Navigation Router (8 Super-Hubs + Lazy Sub-Tab Loaders)
  function switchHub(hubName, subtabId) {
    S.hub = hubName;
    document.querySelectorAll('.nav-item[data-hub]').forEach((b) => {
      const active = b.dataset.hub === hubName;
      b.classList.toggle('active', active);
      if (active) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current');
    });
    document.querySelectorAll('.hub-panel').forEach((p) => p.classList.toggle('active', p.id === `hub-${hubName}`));
    updateHubTitle();
    const targetSub = subtabId || S.subtabs[hubName];
    if (targetSub) switchSubtab(hubName, targetSub);
    else loadHubData(hubName, null);
    const ws = $('workspace-scroll');
    if (ws) ws.scrollTop = 0;
  }

  function switchSubtab(hubName, subId) {
    S.subtabs[hubName] = subId;
    const panel = $(`hub-${hubName}`);
    if (!panel) return;
    panel.querySelectorAll('.subtab-btn').forEach((b) => b.classList.toggle('active', b.dataset.subtab === subId));
    panel.querySelectorAll('.subtab-pane').forEach((p) => p.classList.toggle('active', p.id === subId));
    loadHubData(hubName, subId);
  }

  function loadHubData(hub, sub) {
    if (hub === 'advisor') {
      if (sub === 'adv-recs') loadSlice('recommendations', renderRecs, 'recs-list');
      else if (sub === 'adv-detox') loadSlice('detox', renderDetox, 'detox-list');
      else if (sub === 'adv-bench') apiGet('/api/benchmarks').then((r) => r.ok && renderBenchmarks(r.data));
      else if (sub === 'adv-doctor') { renderLoadingBox('doctor-list'); apiGet('/api/apex/doctor').then((r) => r.ok && renderDoctor(r.data)); }
      else if (sub === 'adv-selftest') { renderLoadingBox('selftest-list'); apiGet('/api/selftest').then((r) => r.ok && renderSelfTest(r.data)); }
    } else if (hub === 'performance') {
      if (!S.tweaksData) loadSlice('tweaks', renderTweaks);
      if (sub === 'perf-cpu') loadSlice('power', renderHiddenPower, 'hidden-power-list');
      else if (sub === 'perf-boot') {
        loadSlice('boot_analyzer', renderBootAnalyzer, 'boot-culprits-body');
        loadSlice('startup', renderStartup, 'startup-body');
      }
    } else if (hub === 'storage') {
      if (!S.tweaksData) loadSlice('tweaks', renderTweaks);
      if (sub === 'stor-smart') loadSlice('smart', renderSmart, 'smart-drives-grid');
      else if (sub === 'stor-clean') {
        loadSlice('cleanup', renderCleanup, 'junk-list');
        loadSlice('winsxs', renderWinSxS);
        apiGet('/api/pro/browsers').then((r) => r.ok && renderBrowsers(r.data));
        apiGet('/api/pro/shaders').then((r) => r.ok && renderShaders(r.data));
      } else if (sub === 'stor-repair') {
        apiGet('/api/apex/env-shortcuts').then((r) => r.ok && renderEnvShortcuts(r.data));
      }
    } else if (hub === 'apps') {
      if (sub === 'apps-winget') loadSlice('winget', (d) => { S.winget = d; renderWinGet(); }, 'winget-grid');
      else if (sub === 'apps-inv') {
        loadSlice('apps', (d) => { S.apps = d; renderApps(); }, 'uwp-body');
        loadSlice('leftovers', renderLeftovers, 'leftovers-list');
      } else if (sub === 'apps-shell') {
        if (!S.tweaksData) loadSlice('tweaks', renderTweaks);
        apiGet('/api/pro/contextmenu').then((r) => r.ok && renderContextMenu(r.data));
      }
    } else if (hub === 'gaming') {
      if (!S.tweaksData) loadSlice('tweaks', renderTweaks);
      if (sub === 'gam-gpu') {
        loadSlice('display', renderDisplayEdid, 'display-edid-list');
        apiGet('/api/pro/tunero').then((r) => r.ok && renderTunero(r.data));
      } else if (sub === 'gam-wifi') {
        Promise.all([apiGet('/api/pro/wifi'), apiGet('/api/pro/wifi/profiles')]).then(([a, b]) => renderWifi(a.data, b.data));
      }
    } else if (hub === 'monitor') {
      if (sub === 'mon-svcs') loadSlice('services', (d) => { S.services = d; renderServices(); }, 'svcs-body');
      else if (sub === 'mon-procs') loadSlice('monitor', renderMonitor, 'procs-body');
      else if (sub === 'mon-ports') {
        loadSlice('monitor', renderMonitor, 'ports-body');
        apiGet('/api/apex/firewall').then((r) => r.ok && renderFirewall(r.data));
      } else if (sub === 'mon-hw') {
        loadSlice('ghosts', renderGhosts, 'ghosts-list');
        loadSlice('sleepstudy', renderSleepStudy);
        loadSlice('diagnostics', renderDiagnostics, 'diag-summary');
      }
    } else if (hub === 'security') {
      if (!S.tweaksData) loadSlice('tweaks', renderTweaks);
      if (sub === 'sec-audit') {
        loadSlice('security', renderSecurity, 'sec-checks-list');
        apiGet('/api/pro/defender/exclusions').then((r) => r.ok && renderDefExcl(r.data));
      } else if (sub === 'sec-ai') {
        loadSlice('ai', renderAiPolicies, 'ai-policies-list');
      } else if (sub === 'sec-autoruns') {
        loadSlice('autoruns', renderAutoruns, 'autoruns-body');
      } else if (sub === 'sec-pro') {
        apiGet('/api/pro/hosts').then((r) => r.ok && renderHosts(r.data));
        apiGet('/api/pro/license').then((r) => r.ok && renderLicense(r.data));
        loadSlice('msi', renderMsi, 'msi-body');
      } else if (sub === 'sec-auto') {
        Promise.all([apiGet('/api/automation'), apiGet('/api/update/check')]).then(([a, b]) => renderAutomation(a.data, b.data));
      } else if (sub === 'sec-vault') {
        loadSlice('drift', renderDrift, 'drift-diff-box');
        apiGet('/api/vault').then((r) => r.ok && renderVault(r.data));
      } else if (sub === 'sec-dfir') {
        apiGet('/api/dfir/snapshot').then((r) => r.ok && renderDfirSnapshot(r.data));
      }
    }
  }

  function rerenderLoadedPanels() {
    if (S.tweaksData) renderTweaks(S.tweaksData);
    if (S.recs) renderRecs(S.recs);
    if (S.detox) renderDetox(S.detox);
    if (S.power) renderHiddenPower(S.power);
    if (S.smart) renderSmart(S.smart);
    if (S.cleanup) renderCleanup(S.cleanup);
    if (S.winsxs) renderWinSxS(S.winsxs);
    if (S.winget) renderWinGet();
    if (S.apps) renderApps();
    if (S.services) renderServices();
    if (S.security) renderSecurity(S.security);
    if (S.ai) renderAiPolicies(S.ai);
    if (S.hosts) renderHosts(S.hosts);
    if (S.telemetry) renderTelemetry(S.telemetry);
  }

  // 17. Raycast / Linear Ctrl+K Command Palette (Full Keyboard ↑ ↓ Enter Esc)
  function buildCmdkIndex() {
    const items = [];
    // Hubs
    Object.keys(HUB_TITLE_KEYS).forEach((h) => {
      items.push({ kind: 'Hub', label: t(HUB_TITLE_KEYS[h]), sub: h, run: () => switchHub(h) });
    });
    // Live Modes
    ['Gaming', 'Work', 'Battery', 'UltraQuiet', 'Revert'].forEach((m) => {
      items.push({ kind: 'LiveMode', label: `Live Profile: ${m}`, sub: 'Instant AC/DC', run: () => triggerLiveMode(m) });
    });
    // Key Actions
    items.push({ kind: 'Action', label: t('btnPurgeStandby'), sub: 'ISLC RAM', run: () => triggerStandbyPurge() });
    items.push({ kind: 'Action', label: t('btnOpenReport'), sub: 'HTML/PDF', run: () => openHtmlReport() });
    items.push({ kind: 'Action', label: 'Toggle Language (AR / EN)', sub: 'RTL/LTR', run: () => { S.lang = S.lang === 'ar' ? 'en' : 'ar'; localStorage.setItem('winpulse_lang', S.lang); applyI18n(); } });
    // Themes
    ['midnight', 'emerald', 'crimson', 'light'].forEach((th) => {
      items.push({ kind: 'Theme', label: `Theme: ${th}`, sub: 'WCAG AA', run: () => applyTheme(th) });
    });
    // Tweaks
    const catToHub = { CPU: ['performance', 'perf-cpu'], RAM: ['performance', 'perf-ram'], Boot: ['performance', 'perf-boot'], Storage: ['storage', 'stor-smart'], Shell: ['apps', 'apps-shell'], GPU: ['gaming', 'gam-gpu'], Network: ['gaming', 'gam-net'], Privacy: ['security', 'sec-ai'] };
    if (S.tweaksData && Array.isArray(S.tweaksData.Tweaks)) {
      S.tweaksData.Tweaks.forEach((tw) => {
        const dest = catToHub[tw.Category] || ['performance', 'perf-cpu'];
        items.push({
          kind: 'Tweak', label: pickLang(tw.TitleAr, tw.TitleEn), sub: `${tw.Category} · ${tw.Id}`,
          run: () => {
            switchHub(dest[0], dest[1]);
            setTimeout(() => {
              const row = $(`tw-row-${tw.Id}`);
              if (row) { row.scrollIntoView({ behavior: 'smooth', block: 'center' }); row.classList.add('flash-row'); setTimeout(() => row.classList.remove('flash-row'), 1300); }
            }, 120);
          }
        });
      });
    }
    // Services
    if (S.services && Array.isArray(S.services.Services)) {
      S.services.Services.slice(0, 120).forEach((sv) => {
        items.push({
          kind: 'Service', label: `${sv.Name} — ${sv.DisplayName}`, sub: `${sv.Tier} · ${sv.Status}`,
          run: () => {
            S.svcTier = 'all';
            const inp = $('svc-search'); if (inp) inp.value = sv.Name;
            switchHub('monitor', 'mon-svcs');
            renderServices();
          }
        });
      });
    }
    // WinGet
    if (S.winget && Array.isArray(S.winget.Apps)) {
      S.winget.Apps.forEach((w) => {
        items.push({
          kind: 'WinGet', label: w.Name, sub: w.Id,
          run: () => {
            const inp = $('wg-search'); if (inp) inp.value = w.Name;
            switchHub('apps', 'apps-winget');
            renderWinGet();
          }
        });
      });
    }
    return items;
  }

  function openCmdk() {
    S.cmdkItems = buildCmdkIndex();
    S.cmdkIdx = 0;
    const inp = $('cmdk-input');
    if (inp) inp.value = '';
    $('cmdk-modal').classList.add('open');
    renderCmdkList('');
    if (inp) setTimeout(() => inp.focus(), 20);
  }

  function closeCmdk() { $('cmdk-modal').classList.remove('open'); }

  function renderCmdkList(query) {
    const q = (query || '').trim().toLowerCase();
    const matches = S.cmdkItems.filter((it) => !q || it.label.toLowerCase().includes(q) || it.sub.toLowerCase().includes(q) || it.kind.toLowerCase().includes(q)).slice(0, 30);
    S._cmdkFiltered = matches;
    if (S.cmdkIdx >= matches.length) S.cmdkIdx = 0;
    setText('cmdk-count', `${matches.length}`);
    setHtml('cmdk-list', matches.map((it, idx) =>
      `<div class="cmdk-item ${idx === S.cmdkIdx ? 'active' : ''}" role="option" data-action="cmdk-pick" data-idx="${idx}">
        <span>${esc(it.label)}</span>
        <span class="badge b-neutral ltr-iso">${esc(it.kind)}</span>
      </div>`
    ).join('') || `<div class="empty-state">No matches</div>`);
  }

  function execCmdk(idx) {
    const item = (S._cmdkFiltered || [])[idx];
    closeCmdk();
    if (item && typeof item.run === 'function') item.run();
  }

  // 18. Core Action Implementations
  async function triggerStandbyPurge(btn) {
    await withActionLock(btn, async () => {
      const r = await apiPost('/api/ram/standby-purge', {});
      toast(r.data.Message || 'Standby purged', r.ok ? 'ok' : 'err');
      refreshConsole();
    });
  }

  async function triggerLiveMode(mode, btn) {
    await withActionLock(btn, async () => {
      const r = await apiPost('/api/sovereign/profile/live', { mode });
      toast(r.data.Message || mode, r.ok ? 'ok' : 'err');
      loadSlice('power', renderHiddenPower);
      refreshConsole();
    });
  }

  async function openHtmlReport(btn) {
    await withActionLock(btn, async () => {
      const r = await apiGet('/api/report/html', { rawText: true, noDedup: true });
      if (!r.ok) { toast('Failed to generate report', 'err'); return; }
      const blob = new Blob([r.text], { type: 'text/html;charset=utf-8' });
      const url = URL.createObjectURL(blob);
      window.open(url, '_blank', 'noopener');
      setTimeout(() => URL.revokeObjectURL(url), 15000);
      toast(S.lang === 'ar' ? 'تم فتح تقرير المقارنة HTML/PDF' : 'Opened HTML/PDF comparison report', 'ok');
    });
  }

  function downloadBlob(filename, text, mime) {
    const blob = new Blob([text], { type: mime });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url; a.download = filename;
    document.body.appendChild(a); a.click(); a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 5000);
  }

  async function refreshConsole() {
    const r = await apiGet('/api/console', { noDedup: true });
    if (r.ok && r.data && Array.isArray(r.data.Entries)) renderConsole(r.data.Entries);
  }

  // 19. Centralized Delegated Event Handlers (Zero Inline JS!)
  document.addEventListener('click', async (ev) => {
    const hubBtn = ev.target.closest('[data-hub]');
    if (hubBtn) { switchHub(hubBtn.dataset.hub); return; }

    const subBtn = ev.target.closest('[data-subtab]');
    if (subBtn) { switchSubtab(S.hub, subBtn.dataset.subtab); return; }

    const actEl = ev.target.closest('[data-action]');
    if (!actEl) return;
    const act = actEl.dataset.action;

    if (act === 'backdrop-close') {
      if (ev.target === actEl) { closeCmdk(); closeModal(); }
      return;
    }

    switch (act) {
      case 'toggle-rail': applyRail(!S.rail); break;
      case 'toggle-lang':
        S.lang = S.lang === 'ar' ? 'en' : 'ar';
        localStorage.setItem('winpulse_lang', S.lang);
        applyI18n();
        break;
      case 'open-cmdk': openCmdk(); break;
      case 'cmdk-pick': execCmdk(Number(actEl.dataset.idx)); break;
      case 'close-modal': closeModal(); break;
      case 'confirm-modal': {
        const fn = S.modalAction; closeModal();
        if (typeof fn === 'function') await fn();
        break;
      }
      case 'dismiss-mission':
        $('mission-strip')?.classList.add('hidden');
        localStorage.setItem('winpulse_mission_dismissed', '1');
        break;
      case 'hide-reboot': $('reboot-banner')?.classList.add('hidden'); break;
      case 'jump-advisor': switchHub('advisor', 'adv-recs'); break;
      case 'jump-ram-purge': await triggerStandbyPurge(actEl); break;
      case 'goto': switchHub(actEl.dataset.targetHub, actEl.dataset.targetSub || null); break;
      case 'toggle-console': {
        const d = $('console-drawer');
        const open = d.classList.toggle('open');
        actEl.setAttribute('aria-expanded', open ? 'true' : 'false');
        if (open) refreshConsole();
        break;
      }
      case 'refresh-all':
        await withActionLock(actEl, async () => {
          $('offline-banner')?.classList.add('hidden');
          const r = await apiPost('/api/cache/refresh', {});
          toast(r.data.Message || 'Refreshing...', r.ok ? 'info' : 'err');
          loadHubData(S.hub, S.subtabs[S.hub]);
        });
        break;
      case 'shutdown-srv':
        showModal({
          title: t('btnShutdown'),
          body: S.lang === 'ar' ? 'هل تريد إيقاف محرك WinPulse Studio المحلي الآن؟' : 'Stop the local WinPulse Studio server now?',
          danger: true,
          onConfirm: async () => {
            S.stopped = true;
            clearTimeout(S.telTimer);
            await apiPost('/api/shutdown', {});
            setText('srv-meta', t('srvOffline'));
            $('srv-dot').className = 'dot dot-err';
            toast('WinPulse Studio stopped.', 'info');
          }
        });
        break;
      case 'standby-purge': await triggerStandbyPurge(actEl); break;
      case 'live-mode': await triggerLiveMode(actEl.dataset.mode, actEl); break;
      case 'quick-action':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/actions/run', { action: actEl.dataset.qa });
          toast(r.data.Message || 'Done', r.ok ? 'ok' : 'err');
          refreshConsole();
        });
        break;
      case 'legacy-panel':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/actions/run', { action: 'legacy_panel', params: { panel: actEl.dataset.panel } });
          toast(r.data.Message || 'Opened', r.ok ? 'ok' : 'err');
        });
        break;
      case 'maint-tool':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/maintenance/launch', { tool: actEl.dataset.tool });
          toast(r.data.Message || 'Launched', r.ok ? 'ok' : 'err');
        });
        break;
      case 'apply-profile': {
        const prof = actEl.dataset.profile;
        showModal({
          title: `${S.lang === 'ar' ? 'تطبيق الحزمة:' : 'Apply Profile:'} ${prof}`,
          body: S.lang === 'ar' ? 'سيتم إنشاء لقطة أمان تلقائياً قبل تطبيق الحزمة المحمية بحراس العتاد و Anti-Cheat.' : 'An automatic safety snapshot will be created before applying this hardware-guarded profile.',
          onConfirm: async () => {
            await withActionLock(actEl, async () => {
              const r = await apiPost('/api/profiles/apply', { profile: prof }, 180000);
              toast(r.data.Message || 'Profile applied', r.ok ? 'ok' : 'err');
              loadSlice('tweaks', renderTweaks);
              refreshConsole();
            });
          }
        });
        break;
      }
      case 'inspect-tweak': {
        const tw = S.tweaksData && (S.tweaksData.Tweaks || []).find((x) => x.Id === actEl.dataset.tid);
        if (tw) {
          showModal({
            title: pickLang(tw.TitleAr, tw.TitleEn),
            body: pickLang(tw.DescAr, tw.DescEn),
            code: tw.CodePreview || '# No preview available'
          });
        }
        break;
      }
      case 'reload-slice': {
        const sl = actEl.dataset.slice;
        const map = { detox: [renderDetox, 'detox-list'], leftovers: [renderLeftovers, 'leftovers-list'], autoruns: [renderAutoruns, 'autoruns-body'] };
        await apiPost('/api/cache/refresh', {});
        if (map[sl]) setTimeout(() => loadSlice(sl, map[sl][0], map[sl][1]), 350);
        break;
      }
      case 'apply-safe-recs':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/recommendations/apply-safe', {}, 120000);
          toast(r.data.Message || 'Applied', r.ok ? 'ok' : 'err');
          loadSlice('recommendations', renderRecs);
          loadSlice('tweaks', renderTweaks);
        });
        break;
      case 'apply-rec':
        await withActionLock(actEl, async () => {
          const k = actEl.dataset.kind, tgt = actEl.dataset.target;
          let r;
          if (k === 'Tweak') r = await apiPost('/api/tweaks/set', { id: tgt, enable: true });
          else if (k === 'SecurityFix' || k === 'Security') r = await apiPost('/api/security/fix', { checkId: tgt });
          else if (k === 'QuickAction' || k === 'Action') r = await apiPost('/api/actions/run', { action: tgt });
          else if (k === 'UpdateMode') r = await apiPost('/api/updates/mode', { mode: tgt || 'SecurityRecommended' });
          else if (k === 'ServiceClean' || k === 'Services') r = await apiPost('/api/services/smart-clean', { mode: tgt || 'Safe' });
          else if (k === 'Cleanup') r = await apiPost('/api/cleanup/run', { ids: ['user_temp', 'win_temp', 'wu_cache', 'wer_reports', 'do_cache'] });
          else r = { ok: false, data: { Message: 'Unsupported recommendation action' } };
          toast(r.data.Message || 'Applied', r.ok ? 'ok' : 'err');
          loadSlice('recommendations', renderRecs);
        });
        break;
      case 'feat-set':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/features/set', { feature: actEl.dataset.feat, enable: actEl.dataset.en === '1' });
          if (r.ok) $('reboot-banner')?.classList.remove('hidden');
          toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
        });
        break;
      case 'detox-fix':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/sovereign/detox/fix', { id: actEl.dataset.id });
          toast(r.data.Message || 'Fixed', r.ok ? 'ok' : 'err');
          loadSlice('detox', renderDetox);
        });
        break;
      case 'run-bench':
        await withActionLock(actEl, async () => {
          toast(S.lang === 'ar' ? 'جاري تشغيل قياس الأداء...' : 'Running benchmark...', 'info');
          const r = await apiPost('/api/benchmarks/run', { tag: actEl.dataset.tag }, 120000);
          toast(r.data.Message || 'Benchmark complete', r.ok ? 'ok' : 'err');
          const h = await apiGet('/api/benchmarks', { noDedup: true });
          if (h.ok) renderBenchmarks(h.data);
        });
        break;
      case 'open-report': await openHtmlReport(actEl); break;
      case 'load-doctor':
        await withActionLock(actEl, async () => {
          renderLoadingBox('doctor-list');
          const r = await apiGet('/api/apex/doctor', { noDedup: true });
          if (r.ok) renderDoctor(r.data);
        });
        break;
      case 'run-selftest':
        await withActionLock(actEl, async () => {
          renderLoadingBox('selftest-list');
          const r = await apiGet('/api/selftest', { noDedup: true });
          if (r.ok) renderSelfTest(r.data);
        });
        break;
      case 'set-hidden-power': {
        const id = actEl.dataset.id;
        const acVal = Number($(`hp-ac-${id}`)?.value);
        const dcVal = Number($(`hp-dc-${id}`)?.value);
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/sovereign/power/set', { id, acValue: acVal, dcValue: dcVal });
          toast(r.data.Message || 'Applied', r.ok ? 'ok' : 'err');
          loadSlice('power', renderHiddenPower);
        });
        break;
      }
      case 'set-pagefile':
        await withActionLock(actEl, async () => {
          const auto = actEl.dataset.auto === '1';
          const minMB = Number($('pf-min')?.value || 3072);
          const maxMB = Number($('pf-max')?.value || 6144);
          const r = await apiPost('/api/actions/run', { action: 'pagefile_set', params: { auto, minMB, maxMB } });
          toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
          if (r.ok) $('reboot-banner')?.classList.remove('hidden');
        });
        break;
      case 'run-disk-bench':
        await withActionLock(actEl, async () => {
          setHtml('disk-bench-result', `<span class="delta-chip">${esc(t('loading'))}</span>`);
          const r = await apiPost('/api/bench/disk', {});
          if (r.ok) {
            const d = r.data;
            setHtml('disk-bench-result',
              `<span class="delta-chip delta-good">Write: <strong class="ltr-iso">${esc(d.WriteMBps || d.WriteMBs)} MB/s</strong></span>` +
              `<span class="delta-chip delta-good">Read (Unbuffered): <strong class="ltr-iso">${esc(d.ReadMBps || d.ReadMBs)} MB/s</strong></span>` +
              `<span class="delta-chip">Tier: <strong class="ltr-iso">${esc(d.Rating || d.Tier || 'Verified')}</strong></span>`
            );
          } else toast(r.data.Message || 'Bench failed', 'err');
        });
        break;
      case 'run-junk-clean':
        await withActionLock(actEl, async () => {
          const ids = [...document.querySelectorAll('.junk-cb:checked')].map((c) => c.value);
          const r = await apiPost('/api/cleanup/run', { ids }, 120000);
          toast(r.data.Message || 'Cleaned', r.ok ? 'ok' : 'err');
          loadSlice('cleanup', renderCleanup);
        });
        break;
      case 'clean-browsers':
        await withActionLock(actEl, async () => {
          const ids = [...document.querySelectorAll('.browser-cb:checked:not(:disabled)')].map((c) => c.value);
          const r = await apiPost('/api/pro/browsers/clean', { ids });
          toast(r.data.Message || 'Cleaned', r.ok ? 'ok' : 'err');
          apiGet('/api/pro/browsers', { noDedup: true }).then((x) => x.ok && renderBrowsers(x.data));
        });
        break;
      case 'clean-shaders':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/pro/shaders/clean', {});
          toast(r.data.Message || 'Cleaned', r.ok ? 'ok' : 'err');
          apiGet('/api/pro/shaders', { noDedup: true }).then((x) => x.ok && renderShaders(x.data));
        });
        break;
      case 'winsxs-act':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/sovereign/winsxs/clean', { action: actEl.dataset.act }, 180000);
          toast(r.data.Message || 'Completed', r.ok ? 'ok' : 'err');
          loadSlice('winsxs', renderWinSxS);
        });
        break;
      case 'scan-space':
        await withActionLock(actEl, async () => {
          renderLoadingBox('space-files-body');
          const r = await apiGet('/api/pro/space', { noDedup: true, timeoutMs: 90000 });
          if (r.ok) renderSpace(r.data);
        });
        break;
      case 'scan-dups':
        await withActionLock(actEl, async () => {
          renderLoadingBox('dup-list');
          const r = await apiGet('/api/apex/duplicates', { noDedup: true, timeoutMs: 120000 });
          if (r.ok) renderDuplicates(r.data);
        });
        break;
      case 'recycle-file': {
        const fp = actEl.dataset.path, ref = actEl.dataset.refresh;
        showModal({
          title: t('btnRecycle'),
          body: fp,
          danger: true,
          onConfirm: async () => {
            const r = await apiPost('/api/pro/space/recycle', { path: fp });
            toast(r.data.Message || 'Recycled', r.ok ? 'ok' : 'err');
            if (ref === 'dups') apiGet('/api/apex/duplicates', { noDedup: true }).then((x) => x.ok && renderDuplicates(x.data));
            else apiGet('/api/pro/space', { noDedup: true }).then((x) => x.ok && renderSpace(x.data));
          }
        });
        break;
      }
      case 'load-env-shortcuts':
        await withActionLock(actEl, async () => {
          renderLoadingBox('env-short-list');
          const r = await apiGet('/api/apex/env-shortcuts', { noDedup: true });
          if (r.ok) renderEnvShortcuts(r.data);
        });
        break;
      case 'clean-shortcuts':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/apex/shortcuts/clean', { paths: S._brokenShortcuts || [] });
          toast(r.data.Message || 'Cleaned', r.ok ? 'ok' : 'err');
          apiGet('/api/apex/env-shortcuts', { noDedup: true }).then((x) => x.ok && renderEnvShortcuts(x.data));
        });
        break;
      case 'clean-dead-path':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/apex/path/clean', {});
          toast(r.data.Message || 'Cleaned', r.ok ? 'ok' : 'err');
          apiGet('/api/apex/env-shortcuts', { noDedup: true }).then((x) => x.ok && renderEnvShortcuts(x.data));
        });
        break;
      case 'wg-toggle': {
        const id = actEl.dataset.id;
        if (S.wgSelected.has(id)) S.wgSelected.delete(id); else S.wgSelected.add(id);
        actEl.classList.toggle('selected', S.wgSelected.has(id));
        updateWinGetTray();
        break;
      }
      case 'winget-clear': S.wgSelected.clear(); renderWinGet(); break;
      case 'winget-install':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/winget/run', { mode: 'install', ids: [...S.wgSelected] });
          toast(r.data.Message || 'Started', r.ok ? 'ok' : 'err');
          if (r.ok) { S.wgSelected.clear(); renderWinGet(); }
        });
        break;
      case 'winget-upgrade-all':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/winget/run', { mode: 'upgrade_all', ids: [] });
          toast(r.data.Message || 'Started', r.ok ? 'ok' : 'err');
        });
        break;
      case 'clean-bloat':
        showModal({
          title: t('btnCleanBloat'),
          body: S.lang === 'ar' ? 'سيتم إزالة التطبيقات الإعلانية الآمنة فقط مع حماية Store و Xbox و Calculator.' : 'Removes safe ad bloatware while protecting Store, Xbox, and Calculator.',
          danger: true,
          onConfirm: async () => {
            const r = await apiPost('/api/apps/clean-bloat', {}, 120000);
            toast(r.data.Message || 'Done', r.ok ? 'ok' : 'err');
            loadSlice('apps', (d) => { S.apps = d; renderApps(); });
          }
        });
        break;
      case 'remove-app': {
        const kd = actEl.dataset.kind, id = actEl.dataset.id, nm = actEl.dataset.name || id;
        showModal({
          title: `${t('btnRemove')}: ${nm}`,
          body: `${kd}: ${id}`,
          danger: true,
          onConfirm: async () => {
            const r = await apiPost('/api/apps/remove', { kind: kd, id });
            toast(r.data.Message || 'Removed', r.ok ? 'ok' : 'err');
            loadSlice('apps', (d) => { S.apps = d; renderApps(); });
          }
        });
        break;
      }
      case 'clean-leftover': {
        const p = actEl.dataset.path;
        showModal({
          title: t('btnRecycle'), body: p, danger: true,
          onConfirm: async () => {
            const r = await apiPost('/api/sovereign/leftovers/clean', { paths: [p] });
            toast(r.data.Message || 'Moved to Recycle Bin', r.ok ? 'ok' : 'err');
            loadSlice('leftovers', renderLeftovers);
          }
        });
        break;
      }
      case 'load-ctxmenu':
        apiGet('/api/pro/contextmenu', { noDedup: true }).then((r) => r.ok && renderContextMenu(r.data));
        break;
      case 'load-tunero':
        apiGet('/api/pro/tunero', { noDedup: true }).then((r) => r.ok && renderTunero(r.data));
        loadSlice('display', renderDisplayEdid);
        break;
      case 'run-jitter':
        await withActionLock(actEl, async () => {
          setHtml('jitter-result', esc(t('loading')));
          const r = await apiPost('/api/apex/jitter', {});
          if (r.ok) {
            const d = r.data;
            setHtml('jitter-result', `<div class="delta-strip">` +
              `<span class="delta-chip">Avg Jitter: <strong class="ltr-iso">${esc(d.JitterAvgMs)} ms</strong></span>` +
              `<span class="delta-chip">P95 / P99: <strong class="ltr-iso">${esc(d.JitterP95Ms || '--')} / ${esc(d.JitterP99Ms || '--')} ms</strong></span>` +
              `<span class="delta-chip delta-good">Single-Core: <strong class="ltr-iso">${esc(d.SingleScore || d.CpuSingleScore)}</strong></span>` +
              `<span class="delta-chip delta-good">Multi-Core: <strong class="ltr-iso">${esc(d.MultiScore || d.CpuMultiScore)}</strong></span>` +
              `</div>`);
          } else toast(r.data.Message || 'Failed', 'err');
        });
        break;
      case 'run-dns-race':
        await withActionLock(actEl, async () => {
          renderLoadingBox('dns-race-list');
          const r = await apiPost('/api/bench/dns', {});
          if (r.ok && Array.isArray(r.data.Results)) {
            setHtml('dns-race-list', r.data.Results.map((x, idx) =>
              `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso"><strong>${esc(x.Name)}</strong> (${esc(x.IP)}) ${idx === 0 ? '<span class="badge b-ok">Fastest</span>' : ''}</div></div>` +
              `<div class="tweak-actions"><span class="badge b-neutral ltr-iso">${x.AvgMs != null ? x.AvgMs + ' ms' : 'Timeout'}</span>` +
              `<button class="btn btn-primary btn-xs" data-action="apply-dns" data-preset="${esc(x.Preset)}">${esc(t('btnApply'))}</button></div></div>`
            ).join(''));
          }
        });
        break;
      case 'apply-dns':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/actions/run', { action: 'dns_preset', params: { preset: actEl.dataset.preset } });
          toast(r.data.Message || 'DNS updated', r.ok ? 'ok' : 'err');
        });
        break;
      case 'run-ping':
        await withActionLock(actEl, async () => {
          const target = ($('ping-target')?.value || '1.1.1.1').trim();
          const r = await apiPost('/api/pro/ping', { target, count: 4 });
          if (r.ok) {
            const d = r.data;
            setHtml('ping-result', `<div class="delta-strip">` +
              `<span class="delta-chip">Avg: <strong class="ltr-iso">${esc(d.AvgMs)} ms</strong></span>` +
              `<span class="delta-chip">Min/Max: <strong class="ltr-iso">${esc(d.MinMs)}/${esc(d.MaxMs)} ms</strong></span>` +
              `<span class="delta-chip ${d.LossPct > 0 ? 'delta-bad' : 'delta-good'}">Loss: <strong class="ltr-iso">${esc(d.LossPct)}%</strong></span></div>`);
          } else toast(r.data.Message || 'Ping failed', 'err');
        });
        break;
      case 'load-wifi':
        Promise.all([apiGet('/api/pro/wifi', { noDedup: true }), apiGet('/api/pro/wifi/profiles', { noDedup: true })]).then(([a, b]) => renderWifi(a.data, b.data));
        break;
      case 'wifi-reveal': {
        const ssid = actEl.dataset.ssid, idx = actEl.dataset.idx;
        const r = await apiPost('/api/pro/wifi/reveal', { ssid });
        if (r.ok) setText(`wifi-key-${idx}`, r.data.Key || '(Open / None)');
        else toast(r.data.Message || 'Unable to reveal', 'err');
        break;
      }
      case 'wifi-forget': {
        const ssid = actEl.dataset.ssid;
        showModal({
          title: `${t('btnForget')}: ${ssid}`, body: ssid, danger: true,
          onConfirm: async () => {
            const r = await apiPost('/api/pro/wifi/forget', { ssid });
            toast(r.data.Message || 'Removed', r.ok ? 'ok' : 'err');
            apiGet('/api/pro/wifi/profiles', { noDedup: true }).then((b) => renderWifi(null, b.data));
          }
        });
        break;
      }
      case 'svc-filter':
        S.svcTier = actEl.dataset.tier || 'all';
        document.querySelectorAll('#svc-tier-filter .seg-btn').forEach((b) => b.classList.toggle('active', b === actEl));
        renderServices();
        break;
      case 'svc-ctrl':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/services/control', { name: actEl.dataset.svc, action: actEl.dataset.act });
          toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
          loadSlice('services', (d) => { S.services = d; renderServices(); });
        });
        break;
      case 'smart-svcs':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/services/smart-clean', { mode: actEl.dataset.mode });
          toast(r.data.Message || 'Optimized', r.ok ? 'ok' : 'err');
          loadSlice('services', (d) => { S.services = d; renderServices(); });
        });
        break;
      case 'proc-ctrl': {
        const pid = Number(actEl.dataset.pid), name = actEl.dataset.name, pact = actEl.dataset.act;
        const run = async () => {
          const r = await apiPost('/api/process/control', { pid, action: pact, expectedName: name });
          toast(r.data.Message || 'Done', r.ok ? 'ok' : 'err');
          loadSlice('monitor', renderMonitor);
        };
        if (pact === 'Kill') showModal({ title: `${t('btnKill')}: ${name} (PID ${pid})`, body: `${name} (${pid})`, danger: true, onConfirm: run });
        else await run();
        break;
      }
      case 'load-suspicious':
        await withActionLock(actEl, async () => {
          renderLoadingBox('suspicious-list');
          const r = await apiGet('/api/apex/suspicious', { noDedup: true });
          if (r.ok) {
            const list = Array.isArray(r.data.Flagged) ? r.data.Flagged : (Array.isArray(r.data.Suspicious) ? r.data.Suspicious : []);
            setHtml('suspicious-list', list.map((x) =>
              `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title ltr-iso"><span class="badge ${x.Risk === 'High' ? 'b-err' : 'b-info'}">${esc(x.Signature || 'Check')}</span> ${esc(x.Name)} (PID ${esc(x.PID)})</div>` +
              `<div class="tweak-desc ltr-iso">${esc(x.Path)}</div></div></div>`
            ).join('') || `<div class="empty-state">${esc(t('emptyClean'))}</div>`);
          }
        });
        break;
      case 'fw-block': {
        const exePath = ($('fw-exe-path')?.value || '').trim();
        if (!exePath) return;
        const r = await apiPost('/api/apex/firewall/set', { action: 'block', exePath });
        toast(r.data.Message || 'Blocked', r.ok ? 'ok' : 'err');
        apiGet('/api/apex/firewall', { noDedup: true }).then((x) => x.ok && renderFirewall(x.data));
        break;
      }
      case 'fw-unblock': {
        const r = await apiPost('/api/apex/firewall/set', { action: 'unblock', exePath: actEl.dataset.path });
        toast(r.data.Message || 'Unblocked', r.ok ? 'ok' : 'err');
        apiGet('/api/apex/firewall', { noDedup: true }).then((x) => x.ok && renderFirewall(x.data));
        break;
      }
      case 'clean-ghosts':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/sovereign/ghosts/clean', { instanceIds: [] });
          toast(r.data.Message || 'Cleaned', r.ok ? 'ok' : 'err');
          loadSlice('ghosts', renderGhosts);
        });
        break;
      case 'sec-fix':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/security/fix', { checkId: actEl.dataset.id });
          toast(r.data.Message || 'Fixed', r.ok ? 'ok' : 'err');
          loadSlice('security', renderSecurity);
        });
        break;
      case 'add-def-excl': {
        const path = ($('def-excl-input')?.value || '').trim();
        if (!path) return;
        const r = await apiPost('/api/pro/defender/exclusions', { action: 'add', path });
        toast(r.data.Message || 'Added', r.ok ? 'ok' : 'err');
        apiGet('/api/pro/defender/exclusions', { noDedup: true }).then((x) => x.ok && renderDefExcl(x.data));
        break;
      }
      case 'rm-def-excl': {
        const r = await apiPost('/api/pro/defender/exclusions', { action: 'remove', path: actEl.dataset.path });
        toast(r.data.Message || 'Removed', r.ok ? 'ok' : 'err');
        apiGet('/api/pro/defender/exclusions', { noDedup: true }).then((x) => x.ok && renderDefExcl(x.data));
        break;
      }
      case 'ai-set-all':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/sovereign/ai/set', { id: 'all', disable: actEl.dataset.disable === '1' });
          toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
          loadSlice('ai', renderAiPolicies);
        });
        break;
      case 'wu-mode':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/updates/mode', { mode: actEl.dataset.mode });
          toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
          loadSlice('tweaks', renderTweaks);
        });
        break;
      case 'autorun-disable':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/sovereign/autoruns/disable', { category: actEl.dataset.cat, target: actEl.dataset.target });
          toast(r.data.Message || 'Disabled', r.ok ? 'ok' : 'err');
          loadSlice('autoruns', renderAutoruns);
        });
        break;
      case 'toggle-hosts':
        await withActionLock(actEl, async () => {
          const en = !(S.hosts && S.hosts.ShieldActive);
          const r = await apiPost('/api/pro/hosts/shield', { enable: en });
          toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
          apiGet('/api/pro/hosts', { noDedup: true }).then((x) => x.ok && renderHosts(x.data));
        });
        break;
      case 'add-hosts': {
        const ip = ($('hosts-ip')?.value || '0.0.0.0').trim();
        const host = ($('hosts-domain')?.value || '').trim();
        if (!host) return;
        const r = await apiPost('/api/pro/hosts/add', { ip, host });
        toast(r.data.Message || 'Added', r.ok ? 'ok' : 'err');
        apiGet('/api/pro/hosts', { noDedup: true }).then((x) => x.ok && renderHosts(x.data));
        break;
      }
      case 'rm-hosts': {
        const r = await apiPost('/api/pro/hosts/remove', { host: actEl.dataset.host });
        toast(r.data.Message || 'Removed', r.ok ? 'ok' : 'err');
        apiGet('/api/pro/hosts', { noDedup: true }).then((x) => x.ok && renderHosts(x.data));
        break;
      }
      case 'run-rescue':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/pro/rescue', {});
          toast(r.data.Message || 'Rescued', r.ok ? 'ok' : 'err');
        });
        break;
      case 'run-driver-backup':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/pro/drivers/backup', {}, 180000);
          toast(r.data.Message || 'Backup complete', r.ok ? 'ok' : 'err');
        });
        break;
      case 'export-ps1': {
        const r = await apiGet('/api/pro/script/export', { noDedup: true });
        if (r.ok && r.data.Script) { downloadBlob('WinPulse_Standalone.ps1', r.data.Script, 'text/plain;charset=utf-8'); toast('Exported WinPulse_Standalone.ps1', 'ok'); }
        break;
      }
      case 'reveal-license': {
        const r = await apiPost('/api/pro/license/reveal', {});
        if (r.ok) renderLicense(r.data);
        break;
      }
      case 'add-proc-rule': {
        const name = ($('rule-proc-name')?.value || '').trim();
        const priority = $('rule-proc-prio')?.value || 'High';
        if (!name) return;
        const r = await apiPost('/api/automation/rules/add', { name, priority });
        toast(r.data.Message || 'Saved', r.ok ? 'ok' : 'err');
        apiGet('/api/automation', { noDedup: true }).then((x) => x.ok && renderAutomation(x.data, null));
        break;
      }
      case 'rm-proc-rule': {
        const r = await apiPost('/api/automation/rules/remove', { name: actEl.dataset.name });
        toast(r.data.Message || 'Removed', r.ok ? 'ok' : 'err');
        apiGet('/api/automation', { noDedup: true }).then((x) => x.ok && renderAutomation(x.data, null));
        break;
      }
      case 'save-schedule': {
        const r = await apiPost('/api/automation/schedule', {
          enable: actEl.dataset.en === '1',
          dayOfWeek: $('sched-day')?.value || 'Sunday',
          time: $('sched-time')?.value || '03:00'
        });
        toast(r.data.Message || 'Schedule updated', r.ok ? 'ok' : 'err');
        break;
      }
      case 'apply-usb-upd': {
        const r = await apiPost('/api/update/apply', { sourcePath: actEl.dataset.path });
        toast(r.data.Message || 'Update checked', r.ok ? 'ok' : 'err');
        break;
      }
      case 'drift-capture':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/sovereign/drift/capture', { label: 'Baseline' });
          toast(r.data.Message || 'Captured', r.ok ? 'ok' : 'err');
          loadSlice('drift', renderDrift);
        });
        break;
      case 'drift-diff':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/sovereign/drift/diff', {});
          if (r.ok) {
            const changes = Array.isArray(r.data.Changes) ? r.data.Changes : [];
            setHtml('drift-diff-box', changes.map((c) =>
              `<div class="tweak-row"><div class="tweak-info"><div class="tweak-title"><span class="badge ${c.Type === 'Drifted' ? 'b-err' : 'b-info'}">${esc(c.Category)} · ${esc(c.Type)}</span> <span class="ltr-iso">${esc(c.Target)}</span></div>` +
              `<div class="tweak-desc">${esc(c.Detail)}</div></div></div>`
            ).join('') || `<div class="empty-state">${esc(r.data.Message || t('emptyClean'))}</div>`);
          }
        });
        break;
      case 'drift-heal':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/sovereign/drift/heal', {});
          toast(r.data.Message || 'Healed', r.ok ? 'ok' : 'err');
        });
        break;

      case 'dfir-scan':
        await withActionLock(actEl, async () => {
          const prof = ($('dfir-profile') && $('dfir-profile').value) || 'standard';
          const fullCmd = !!($('dfir-full-cmd') && $('dfir-full-cmd').checked);
          const r = await apiPost('/api/jobs/start', { route: '/api/dfir/scan', name: 'DeepClean DFIR Scan', payload: { profile: prof, fullCommandLine: fullCmd } });
          toast(r.ok ? 'DFIR background scan started (300s worker)' : (r.data.Message || 'Failed'), r.ok ? 'ok' : 'err');
          if (r.ok) {
            const poll = window.setInterval(async () => {
              const x = await apiGet('/api/dfir/snapshot', { noDedup: true });
              if (x.ok && x.data) {
                renderDfirSnapshot(x.data);
                if (x.data.status && x.data.status.state !== 'running') window.clearInterval(poll);
              }
            }, 1500);
          }
        });
        break;
      case 'toggle-theme': {
        const cur = document.documentElement.getAttribute('data-theme') || 'midnight';
        const nextTheme = cur === 'light' ? 'midnight' : 'light';
        document.documentElement.setAttribute('data-theme', nextTheme);
        document.body.classList.toggle('theme-light', nextTheme === 'light');
        const sel = $('theme-select');
        if (sel) sel.value = nextTheme;
        try { localStorage.setItem('wp_theme', nextTheme); } catch {}
        break;
      }
      case 'filter-recs': {
        S.recsFilter = actEl.getAttribute('data-risk') || 'all';
        document.querySelectorAll('#recs-filter-group .seg-btn').forEach((b) => b.classList.toggle('active', b === actEl));
        if (S.recs) renderRecs(S.recs);
        break;
      }
      case 'calc-pagefile': {
        const ramGb = Number((S.overview && S.overview.RamTotalGB) || 16);
        const minMb = Math.max(2048, Math.round(ramGb * 1024));
        const maxMb = Math.min(65536, Math.max(4096, Math.round(ramGb * 1024 * 1.5)));
        if ($('pf-min')) $('pf-min').value = minMb;
        if ($('pf-max')) $('pf-max').value = maxMb;
        toast(`Safe Pagefile calculated: ${minMb} - ${maxMb} MB (1x - 1.5x RAM)`, 'ok');
        break;
      }
      case 'export-smart': {
        const txt = JSON.stringify(S.smart || {}, null, 2);
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(txt).then(() => toast('SMART Health JSON copied', 'ok'));
        }
        break;
      }
      case 'load-mem-deep': {
        const r = await apiGet('/api/perf/memory-telemetry', { noDedup: true });
        if (r.ok && r.data) {
          S.memDeep = r.data;
          const mc = r.data.MemoryCompression;
          setText('mmagent-status-badge', `MC: ${mc === null ? 'N/A' : (mc ? 'ON' : 'OFF')}`);
          setHtml('ram-deep-telemetry',
            `<span class="delta-chip">Commit: <strong class="ltr-iso">${esc(r.data.CommitUsedMB)} / ${esc(r.data.CommitLimitMB)} MB</strong></span>` +
            `<span class="delta-chip">PageCombining: <strong class="ltr-iso">${esc(r.data.PageCombining)}</strong></span>` +
            `<span class="delta-chip">Pagefiles: <strong class="ltr-iso">${esc((r.data.Pagefiles || []).length)}</strong></span>`
          );
          toast('Memory deep telemetry loaded', 'ok');
        }
        break;
      }
      case 'toggle-mmagent': {
        const cur = S.memDeep && S.memDeep.MemoryCompression === true;
        const r = await apiPost('/api/perf/mmagent', { enable: !cur });
        toast(r.data && r.data.Message ? r.data.Message : 'MMAgent updated', r.ok ? 'ok' : 'err');
        if (r.ok) {
          S.memDeep = Object.assign({}, S.memDeep || {}, { MemoryCompression: !cur });
          setText('mmagent-status-badge', `MC: ${!cur ? 'ON' : 'OFF'}`);
        }
        break;
      }
      case 'export-boot': {
        const txt = JSON.stringify({ boot: S.boot || null, startup: S.startup || null }, null, 2);
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(txt).then(() => toast('Boot & Startup JSON copied', 'ok'));
        }
        break;
      }
      case 'trim-ssd-now': {
        const r = await apiPost('/api/storage/trim-now', { drive: 'C' });
        toast(r.data && r.data.Message ? r.data.Message : 'SSD TRIM invoked', r.ok ? 'ok' : 'err');
        break;
      }
      case 'check-winsxs-inflight': {
        const r = await apiGet('/api/storage/winsxs-inflight', { noDedup: true });
        if (r.ok && r.data) {
          setText('inflight-badge', `InFlight: ${r.data.InFlightMB} MB`);
          toast(r.data.Message || 'InFlight checked', r.data.LeakDetected ? 'warn' : 'ok');
        }
        break;
      }
      case 'export-space-csv': {
        const rows = Array.from(document.querySelectorAll('#space-files-body tr')).map((tr) =>
          Array.from(tr.querySelectorAll('td')).slice(0, 2).map((td) => '"' + td.textContent.replace(/"/g, '""') + '"').join(',')
        );
        const csv = 'File,Size\n' + rows.join('\n');
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(csv).then(() => toast('Large files CSV copied', 'ok'));
        }
        break;
      }
      case 'winget-bundle': {
        const b = actEl.getAttribute('data-bundle') || 'dev';
        const wanted = b === 'sec'
          ? ['7zip.7zip', 'WiresharkFoundation.Wireshark', 'Microsoft.Sysinternals.Suite']
          : ['Git.Git', 'Microsoft.VisualStudioCode', 'Microsoft.PowerShell'];
        let matched = 0;
        document.querySelectorAll('#winget-grid .wg-card, #winget-grid input[type="checkbox"]').forEach((el) => {
          const id = (el.getAttribute('data-id') || el.value || '').toLowerCase();
          if (wanted.some((w) => id.includes(w.toLowerCase().split('.')[1] || w.toLowerCase()))) {
            if (el.type === 'checkbox') { el.checked = true; el.dispatchEvent(new Event('change', { bubbles: true })); }
            else { el.click(); }
            matched++;
          }
        });
        toast(`Selected ${matched} bundle app(s) (${b})`, matched > 0 ? 'ok' : 'warn');
        break;
      }
      case 'winget-export-script': {
        const ids = Array.from(S.wgSelected || []);
        const script = (ids.length ? ids : ['Git.Git', 'Microsoft.VisualStudioCode', '7zip.7zip'])
          .map((id) => `winget install --id ${id} -e --accept-package-agreements --accept-source-agreements`).join('\n');
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(script).then(() => toast('WinGet PowerShell script copied', 'ok'));
        }
        break;
      }
      case 'export-apps-csv': {
        const rows = Array.from(document.querySelectorAll('#win32-body tr')).map((tr) =>
          Array.from(tr.querySelectorAll('td')).slice(0, 2).map((td) => '"' + td.textContent.replace(/"/g, '""') + '"').join(',')
        );
        setText('win32-count-badge', rows.length);
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText('App,Size\n' + rows.join('\n')).then(() => toast('Win32 Apps CSV copied', 'ok'));
        }
        break;
      }
      case 'export-display': {
        const txt = JSON.stringify(S.tunero || {}, null, 2);
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(txt).then(() => toast('EDID & Display JSON copied', 'ok'));
        }
        break;
      }
      case 'set-ping-target': {
        const host = actEl.getAttribute('data-host') || '1.1.1.1';
        if ($('ping-target')) $('ping-target').value = host;
        toast(`Ping target set to ${host}`, 'ok');
        break;
      }
      case 'export-wifi': {
        const safeWifi = { Live: S.wifi || null, ProfilesMasked: (S.wifiProfiles || []).map((p) => ({ SSID: p.SSID, Auth: p.Auth || 'WPA2/3' })) };
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(JSON.stringify(safeWifi, null, 2)).then(() => toast('Wi-Fi diagnostics (masked) copied', 'ok'));
        }
        break;
      }
      case 'copy-repair-cmds': {
        const cmds = [
          'sfc /scannow',
          'dism /Online /Cleanup-Image /CheckHealth',
          'dism /Online /Cleanup-Image /ScanHealth',
          'dism /Online /Cleanup-Image /RestoreHealth',
          'dism /Online /Cleanup-Image /StartComponentCleanup'
        ].join('\n');
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(cmds).then(() => toast('Safe Windows 11 repair commands copied', 'ok'));
        }
        break;
      }
      case 'junk-select-all': {
        document.querySelectorAll('#junk-list input[type="checkbox"]').forEach((cb) => { cb.checked = true; });
        toast('All safe junk targets selected', 'ok');
        break;
      }
      case 'copy-doctor': {
        const d = S.doctor;
        if (!d) { toast('Run Crash Doctor first', 'warn'); break; }
        const txt = JSON.stringify({ Counts: d.Counts, Findings: d.Findings || d.Diagnoses || [] }, null, 2);
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(txt).then(() => toast('Diagnostic JSON copied', 'ok'));
        }
        break;
      }
      case 'toggle-compact': {
        const isCompact = document.body.classList.toggle('compact-mode');
        actEl.classList.toggle('active', isCompact);
        try { localStorage.setItem('wp_compact', isCompact ? '1' : '0'); } catch {}
        break;
      }
      case 'open-palette': {
        const pal = $('cmd-palette');
        if (pal) {
          pal.classList.add('open');
          const inp = $('cmd-palette-input');
          if (inp) { inp.value = ''; inp.focus(); renderCommandPalette(''); }
        }
        break;
      }
      case 'close-palette': {
        const pal = $('cmd-palette');
        if (pal) pal.classList.remove('open');
        break;
      }
      case 'dfir-unlock':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/dfir/forensic-lock', { locked: false });
          if (r.ok) {
            const bn = $('forensic-lock-banner');
            if (bn) bn.classList.remove('active');
            toast('Forensic Lock released', 'ok');
          }
        });
        break;
      case 'ux-mode': {
        const mode = actEl.getAttribute('data-mode') || 'all';
        document.querySelectorAll('.mode-pill').forEach((b) => b.classList.toggle('active', b === actEl));
        const modeMap = {
          all:         ['mission', 'advisor', 'performance', 'storage', 'apps', 'gaming', 'monitor', 'security'],
          optimize:    ['mission', 'advisor', 'performance', 'storage', 'apps', 'gaming'],
          harden:      ['mission', 'security'],
          diagnose:    ['mission', 'monitor', 'storage', 'performance'],
          investigate: ['security']
        };
        const allowed = modeMap[mode] || modeMap.all;
        document.querySelectorAll('.nav-item[data-hub]').forEach((n) => {
          const h = n.getAttribute('data-hub');
          n.style.display = allowed.includes(h) ? '' : 'none';
        });
        if (mode === 'investigate') {
          const secBtn = document.querySelector('.nav-item[data-hub="security"]');
          if (secBtn) secBtn.click();
          const dfirTab = document.querySelector('[data-subtab="sec-dfir"]');
          if (dfirTab) dfirTab.click();
          apiPost('/api/dfir/forensic-lock', { locked: true }).then(() => {
            const bn = $('forensic-lock-banner'); if (bn) bn.classList.add('active'); toast('Investigate Mode: DFIR Read-Only Forensic Lock enabled', 'ok');
          });
        } else {
          const firstAllowed = document.querySelector(`.nav-item[data-hub="${allowed[0]}"]`);
          if (firstAllowed) firstAllowed.click();
        }
        break;
      }
      case 'dfir-volatile':
        apiGet('/api/dfir/volatile-triage', { noDedup: true }).then((x) => {
          setText('dfir-v8-output', x.ok ? JSON.stringify(x.data, null, 2) : 'Volatile triage failed');
        });
        break;
      case 'dfir-ua-usb':
        apiGet('/api/dfir/userassist-usb', { noDedup: true }).then((x) => {
          setText('dfir-v8-output', x.ok ? JSON.stringify(x.data, null, 2) : 'UserAssist/USB scan failed');
        });
        break;
      case 'dfir-timeline-csv':
        window.open('/api/dfir/timeline-csv', '_blank', 'noopener');
        break;
      case 'dfir-usn-ads':
        apiGet('/api/dfir/usn-ads', { noDedup: true }).then((x) => {
          setText('dfir-v8-output', x.ok ? JSON.stringify(x.data, null, 2) : 'USN/ADS scan failed');
        });
        break;
      case 'dfir-prefetch-shim':
        apiGet('/api/dfir/prefetch-shim', { noDedup: true }).then((x) => {
          setText('dfir-v8-output', x.ok ? JSON.stringify(x.data, null, 2) : 'Prefetch/Shim scan failed');
        });
        break;
      case 'dfir-memory-rwx':
        apiGet('/api/dfir/memory-rwx', { noDedup: true }).then((x) => {
          setText('dfir-v8-output', x.ok ? JSON.stringify(x.data, null, 2) : 'Memory RWX scan failed');
        });
        break;
      case 'dfir-event-gaps':
        apiGet('/api/dfir/event-gaps', { noDedup: true }).then((x) => {
          setText('dfir-v8-output', x.ok ? JSON.stringify(x.data, null, 2) : 'Event gap check failed');
        });
        break;
      case 'dfir-etw-sessions':
        apiGet('/api/dfir/etw-sessions', { noDedup: true }).then((x) => {
          setText('dfir-v8-output', x.ok ? JSON.stringify(x.data, null, 2) : 'ETW query failed');
        });
        break;
      case 'tools-file-locks':
        await withActionLock(actEl, async () => {
          const fp = ($('dfir-lock-path') && $('dfir-lock-path').value) || '';
          const r = await apiPost('/api/tools/file-locks', { path: fp });
          setText('dfir-v8-output', JSON.stringify(r.data || {}, null, 2));
        });
        break;
      case 'tweak-preset-apply':
        await withActionLock(actEl, async () => {
          const pid = ($('tweak-preset-select') && $('tweak-preset-select').value) || 'minimal';
          const r = await apiPost('/api/tweaks/preset-apply', { presetId: pid });
          setText('dfir-v8-output', JSON.stringify(r.data || {}, null, 2));
          toast((r.data && r.data.Message) || 'Preset processed', (r.data && r.data.Ok) ? 'ok' : 'err');
        });
        break;
      case 'dfir-cancel':
        apiPost('/api/dfir/cancel', {}).then((r) => toast(r.ok ? 'Cancellation requested' : 'Cancel failed', r.ok ? 'ok' : 'err'));
        break;
      case 'dfir-save-notes':
        await withActionLock(actEl, async () => {
          const val = ($('dfir-notes-text') && $('dfir-notes-text').value) || '';
          const r = await apiPost('/api/dfir/notes', { notes: val });
          toast(r.ok ? 'Investigator notes saved' : 'Failed to save notes', r.ok ? 'ok' : 'err');
        });
        break;
      case 'dfir-refresh':
        apiGet('/api/dfir/snapshot', { noDedup: true }).then((x) => x.ok && renderDfirSnapshot(x.data));
        break;
      case 'dfir-report':
        window.open('/api/dfir/report', '_blank', 'noopener');
        break;
      case 'dfir-bundle':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/dfir/bundle', {}); if (r.ok && r.data && r.data.bundleSha256) { setText('dfir-status-line', 'ZIP SHA-256: ' + r.data.bundleSha256); }
          toast(r.data.Message || 'Bundle exported', r.ok ? 'ok' : 'err');
        });
        break;
      case 'dfir-lock':
        await withActionLock(actEl, async () => {
          const next = !(S.dfirLast && S.dfirLast.forensicLock);
          const r = await apiPost('/api/dfir/forensic-lock', { locked: next });
          toast(r.data.Message || 'Lock updated', r.ok ? 'ok' : 'err');
          apiGet('/api/dfir/snapshot', { noDedup: true }).then((x) => x.ok && renderDfirSnapshot(x.data));
        });
        break;
      case 'dfir-diff':
        await withActionLock(actEl, async () => {
          const b1 = $('dfir-case-base') ? $('dfir-case-base').value : '';
          const b2 = $('dfir-case-target') ? $('dfir-case-target').value : '';
          const r = await apiPost('/api/dfir/cases/diff', { baseCaseId: b1, targetCaseId: b2 });
          if (r.ok && r.data.OK) setHtml('dfir-diff-result', `New observations in ${esc(b2)}: <b>${esc(r.data.addedCount)}</b>`);
          else toast(r.data.Message || 'Diff failed', 'err');
        });
        break;
      case 'dfir-rollback':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/dfir/rollback', { id: actEl.dataset.id });
          toast(r.data.Message || 'Rolled back', r.ok ? 'ok' : 'err');
          apiGet('/api/dfir/snapshot', { noDedup: true }).then((x) => x.ok && renderDfirSnapshot(x.data));
        });
        break;
      case 'dfir-approve':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/dfir/approvals/review', { id: actEl.dataset.id, decision: actEl.dataset.dec });
          toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
          apiGet('/api/dfir/snapshot', { noDedup: true }).then((x) => x.ok && renderDfirSnapshot(x.data));
        });
        break;
      case 'dfir-restore':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/dfir/quarantine/restore', { id: actEl.dataset.id });
          toast(r.data.Message || 'Restored', r.ok ? 'ok' : 'err');
          apiGet('/api/dfir/snapshot', { noDedup: true }).then((x) => x.ok && renderDfirSnapshot(x.data));
        });
        break;
      case 'vault-snap':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/vault/snapshot', { label: 'Manual' });
          toast(r.data.Message || 'Snapshot created', r.ok ? 'ok' : 'err');
          apiGet('/api/vault', { noDedup: true }).then((x) => x.ok && renderVault(x.data));
        });
        break;
      case 'vault-rp':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/vault/restore-point', {}, 180000);
          toast(r.data.Message || 'Restore point created', r.ok ? 'ok' : 'err');
        });
        break;
      case 'vault-restore': {
        const sid = actEl.dataset.sid;
        showModal({
          title: `${t('btnRestore')}: ${sid}`, body: sid, danger: true,
          onConfirm: async () => {
            const r = await apiPost('/api/vault/restore', { snapshotId: sid });
            toast(r.data.Message || 'Restored', r.ok ? 'ok' : 'err');
            loadSlice('tweaks', renderTweaks);
          }
        });
        break;
      }
      case 'vault-undo':
        await withActionLock(actEl, async () => {
          const r = await apiPost('/api/vault/undo', { entryId: actEl.dataset.eid });
          toast(r.data.Message || 'Undone', r.ok ? 'ok' : 'err');
          apiGet('/api/vault', { noDedup: true }).then((x) => x.ok && renderVault(x.data));
          loadSlice('tweaks', renderTweaks);
        });
        break;
      case 'export-json': {
        const r = await apiGet('/api/config/export', { noDedup: true });
        if (r.ok) { downloadBlob('WinPulse_Config.json', JSON.stringify(r.data, null, 2), 'application/json;charset=utf-8'); toast('Exported WinPulse_Config.json', 'ok'); }
        break;
      }
    }
  });

  // Delegated Change Events (Switches & Selects with Automatic Revert on Failure!)
  document.addEventListener('change', async (ev) => {
    const el = ev.target.closest('[data-change]');
    if (!el) return;
    const ch = el.dataset.change;
    switch (ch) {
      case 'filter-space-size': {
        const minMb = Number(($('space-size-filter') && $('space-size-filter').value) || 50);
        const tb = $('space-files-body');
        if (tb) {
          let vis = 0;
          tb.querySelectorAll('tr').forEach((tr) => {
            const m = tr.textContent.match(/(\d+(?:\.\d+)?)\s*(GB|MB)/i);
            let mb = 0;
            if (m) mb = m[2].toUpperCase() === 'GB' ? parseFloat(m[1]) * 1024 : parseFloat(m[1]);
            const show = !m || mb >= minMb;
            tr.style.display = show ? '' : 'none';
            if (show) vis++;
          });
          setText('space-total-badge', vis);
        }
        break;
      }
      case 'filter-doctor':
        if (S.doctor) renderDoctor(S.doctor);
        break;
      case 'set-theme': applyTheme(el.value); break;
      case 'toggle-probalance': {
        const r = await apiPost('/api/cpu/probalance', { enable: el.checked });
        if (!r.ok) el.checked = !el.checked;
        toast(r.data.Message || 'ProBalance updated', r.ok ? 'ok' : 'err');
        break;
      }
      case 'toggle-ram-guard': {
        const th = Number($('ram-guard-thresh')?.value || 82);
        const r = await apiPost('/api/ram/guardian', { enable: el.checked, threshold: th });
        if (!r.ok) el.checked = !el.checked;
        toast(r.data.Message || 'RAM Guardian updated', r.ok ? 'ok' : 'err');
        break;
      }
      case 'storage-override': {
        const r = await apiPost('/api/system/storage-override', { mode: el.value });
        toast(r.data.Message || 'Override applied', r.ok ? 'ok' : 'err');
        setTimeout(() => loadSlice('profile', renderProfile), 600);
        break;
      }
      case 'toggle-tweak': {
        const r = await apiPost('/api/tweaks/set', { id: el.dataset.tid, enable: el.checked });
        if (!r.ok) el.checked = !el.checked;
        toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
        refreshConsole();
        break;
      }
      case 'toggle-startup': {
        const r = await apiPost('/api/startup/toggle', { source: el.dataset.src, name: el.dataset.name, enable: el.checked });
        if (!r.ok) el.checked = !el.checked;
        toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
        break;
      }
      case 'toggle-task': {
        const r = await apiPost('/api/tasks/toggle', { taskPath: el.dataset.tpath, taskName: el.dataset.tname, enable: el.checked });
        if (!r.ok) el.checked = !el.checked;
        toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
        break;
      }
      case 'toggle-ctxmenu': {
        const r = await apiPost('/api/pro/contextmenu/set', { clsid: el.dataset.clsid, enable: el.checked });
        if (!r.ok) el.checked = !el.checked;
        toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
        break;
      }
      case 'toggle-feature': {
        const r = await apiPost('/api/features/set', { feature: el.dataset.feat, enable: el.checked });
        if (!r.ok) el.checked = !el.checked; else $('reboot-banner')?.classList.remove('hidden');
        toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
        break;
      }
      case 'toggle-ai': {
        const r = await apiPost('/api/sovereign/ai/set', { id: el.dataset.id, disable: el.checked });
        if (!r.ok) el.checked = !el.checked;
        toast(r.data.Message || 'Updated', r.ok ? 'ok' : 'err');
        loadSlice('ai', renderAiPolicies);
        break;
      }
      case 'toggle-msi': {
        const r = await apiPost('/api/pro/msi/set', { instancePath: el.dataset.path, enable: el.checked });
        if (!r.ok) el.checked = !el.checked; else $('reboot-banner')?.classList.remove('hidden');
        toast(r.data.Message || 'MSI updated', r.ok ? 'ok' : 'err');
        break;
      }
      case 'save-gamemode': {
        const r = await apiPost('/api/automation/gamemode', { enabled: el.checked, trimRam: true, boostPower: true });
        if (!r.ok) el.checked = !el.checked;
        toast(r.data.Message || 'Game Mode updated', r.ok ? 'ok' : 'err');
        break;
      }
    }
  });

  // Delegated Search / Filter Input Events
  document.addEventListener('input', (ev) => {
    const el = ev.target.closest('[data-input]');
    if (!el) return;
    switch (el.dataset.input) {
      case 'filter-winget': renderWinGet(); break;
      case 'filter-apps': renderApps(); break;
      case 'filter-svcs': renderServices(); break;
      case 'filter-procs': if (S.monitor) renderMonitor(S.monitor); break;
      case 'filter-tweak-cat': {
        const cat = el.getAttribute('data-cat');
        const q = (el.value || '').toLowerCase();
        const box = $(`tweaks-${cat}`);
        if (box) {
          let vis = 0;
          box.querySelectorAll('.tweak-row').forEach((row) => {
            const match = !q || row.textContent.toLowerCase().includes(q);
            row.style.display = match ? '' : 'none';
            if (match) vis++;
          });
          if (cat === 'CPU') setText('cpu-tweaks-count', vis);
        }
        break;
      }
      case 'filter-ctx': {
        const q = (el.value || '').toLowerCase();
        const tb = $('ctxmenu-body');
        if (tb) tb.querySelectorAll('tr').forEach((tr) => { tr.style.display = (!q || tr.textContent.toLowerCase().includes(q)) ? '' : 'none'; });
        break;
      }
      case 'filter-wifi': {
        const q = (el.value || '').toLowerCase();
        const tb = $('wifi-profiles-body');
        if (tb) tb.querySelectorAll('tr').forEach((tr) => { tr.style.display = (!q || tr.textContent.toLowerCase().includes(q)) ? '' : 'none'; });
        break;
      }
      case 'filter-boot': {
        const q = (el.value || '').toLowerCase();
        let count = 0;
        ['startup-body', 'tasks-body'].forEach((bid) => {
          const tb = $(bid);
          if (!tb) return;
          tb.querySelectorAll('tr').forEach((tr) => {
            const match = !q || tr.textContent.toLowerCase().includes(q);
            tr.style.display = match ? '' : 'none';
            if (match) count++;
          });
        });
        setText('boot-counts-badge', count);
        break;
      }
      case 'cmdk-search': S.cmdkIdx = 0; renderCmdkList(el.value); break;
    }
  });

  // Global Keyboard Shortcuts (Ctrl+K, Esc, ↑/↓/Enter in Command Palette)
  document.addEventListener('keydown', (ev) => {
    if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === 'k') {
      ev.preventDefault();
      if ($('cmdk-modal').classList.contains('open')) closeCmdk(); else openCmdk();
      return;
    }
    if (ev.key === 'Escape') {
      closeCmdk(); closeModal();
      return;
    }
    if ($('cmdk-modal').classList.contains('open')) {
      const len = (S._cmdkFiltered || []).length;
      if (!len) return;
      if (ev.key === 'ArrowDown') { ev.preventDefault(); S.cmdkIdx = (S.cmdkIdx + 1) % len; renderCmdkList($('cmdk-input')?.value || ''); }
      else if (ev.key === 'ArrowUp') { ev.preventDefault(); S.cmdkIdx = (S.cmdkIdx - 1 + len) % len; renderCmdkList($('cmdk-input')?.value || ''); }
      else if (ev.key === 'Enter') { ev.preventDefault(); execCmdk(S.cmdkIdx); }
    }
  });

  // 20. Self-Scheduling Live Telemetry Poller (Zero Overlapping Requests, Pauses When Tab Hidden)
  async function pollTelemetry() {
    if (S.stopped) return;
    if (!document.hidden) {
      try {
        const r = await apiGet('/api/telemetry', { noDedup: true, timeoutMs: 8000 });
        if (r.status === 200 && r.data && r.data.CpuPercent !== undefined) {
          S.telFails = 0;
          $('offline-banner')?.classList.add('hidden');
          $('srv-dot').className = 'dot dot-ok';
          setText('srv-meta', t('srvConnected'));
          renderTelemetry(r.data);
        }
      } catch {
        S.telFails++;
        if (S.telFails >= 2) {
          $('offline-banner')?.classList.remove('hidden');
          $('srv-dot').className = 'dot dot-err';
          setText('srv-meta', t('srvOffline'));
        }
      }
    }
    if (!S.stopped) S.telTimer = setTimeout(pollTelemetry, 2000);
  }

  document.addEventListener('visibilitychange', () => {
    if (!document.hidden && !S.stopped) {
      clearTimeout(S.telTimer);
      pollTelemetry();
    }
  });

  // 21. Bootstrap Sequence (Frame-1 Instant Hydration!)
  async function init() {
    applyTheme(S.theme);
    applyRail(S.rail);
    if (localStorage.getItem('winpulse_mission_dismissed') === '1') $('mission-strip')?.classList.add('hidden');
    applyI18n();

    try {
      const r = await apiGet('/api/bootstrap', { noDedup: true, timeoutMs: 12000 });
      if (r.ok && r.data) {
        const b = r.data;
        S.health = b.Health;
        S.baseline = b.Baseline;
        const badge = $('mode-badge');
        if (badge && b.Health) {
          badge.textContent = b.Health.DryRun ? `v${b.Health.Version} · DRY-RUN` : `v${b.Health.Version} · LIVE`;
          badge.className = `mode-badge ${b.Health.DryRun ? 'mode-dry' : 'mode-live'}`;
        }
        if (b.Health && b.Health.IsAdministrator === false) $('noadmin-banner')?.classList.remove('hidden');
        if (b.RebootRequired) $('reboot-banner')?.classList.remove('hidden');
        if (b.StorageOverride && $('storage-override-sel')) $('storage-override-sel').value = b.StorageOverride;
        if (b.RamGuard) {
          if ($('cb-ram-guard')) $('cb-ram-guard').checked = !!b.RamGuard.Enabled;
          if ($('ram-guard-thresh')) $('ram-guard-thresh').value = b.RamGuard.Threshold || 82;
        }
        if (b.ProBalance) {
          if ($('cb-probalance')) $('cb-probalance').checked = !!b.ProBalance.Enabled;
          setText('pb-hits-badge', `Hits: ${b.ProBalance.Hits || 0}`);
        }
        if (b.Telemetry) renderTelemetry(b.Telemetry);
        if (b.Profile) renderProfile(b.Profile);
        if (b.Tweaks) renderTweaks(b.Tweaks);
        if (b.WinGet) { S.winget = b.WinGet; renderWinGet(); }
        if (b.CmdLog) renderConsole(b.CmdLog);
        $('srv-dot').className = 'dot dot-ok';
        setText('srv-meta', t('srvConnected'));
      }
    } catch {
      $('offline-banner')?.classList.remove('hidden');
    }

    // Warm Mission Control companion pillars cleanly in background
    if (!S.profile) loadSlice('profile', renderProfile);
    if (!S.tweaksData) loadSlice('tweaks', renderTweaks);
    loadSlice('security', renderSecurity);
    loadSlice('recommendations', renderRecs);
    loadSlice('detox', renderDetox);
    loadSlice('services', (d) => { S.services = d; setText('pill-svcs', (d.Services || []).filter((x) => x.NeedsOptimization).length); });
    pollTelemetry();
  }

  ensureSession().then(init, init);

  // v9.1 Compact Mode Restore & WebView2 NET8 Bridge Detection
  try {
    if (localStorage.getItem('wp_compact') === '1') {
      document.body.classList.add('compact-mode');
      const cb = $('btn-compact');
      if (cb) cb.classList.add('active');
    }
    const savedTheme = localStorage.getItem('wp_theme');
    if (savedTheme === 'light') document.body.classList.add('theme-light');
  } catch {}
  (function detectNet8Bridge() {
    const pill = $('bridge-pill');
    if (!pill) return;
    const hasBridge = !!(window.chrome && window.chrome.webview && window.chrome.webview.hostObjects && window.chrome.webview.hostObjects.winpulseBridge);
    if (hasBridge) {
      pill.textContent = 'NET8 Bridge';
      pill.classList.add('bridge-native');
    } else {
      pill.textContent = 'Web Core';
    }
  })();
})();


function renderCommandPalette(q) {
  const list = $('cmd-palette-list');
  if (!list) return;
  const term = (q || '').trim().toLowerCase();
  const btns = Array.from(document.querySelectorAll('[data-action], [data-hub]')).slice(0, 60);
  const items = [];
  btns.forEach((el, idx) => {
    const label = (el.textContent || '').trim();
    if (!label || label.length > 60) return;
    if (!term || label.toLowerCase().includes(term)) {
      items.push({ label, idx, el });
    }
  });
  list.innerHTML = '';
  items.slice(0, 12).forEach((it) => {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'cmd-palette-item';
    b.textContent = it.label;
    b.addEventListener('click', () => {
      const pal = $('cmd-palette');
      if (pal) pal.classList.remove('open');
      it.el.click();
    });
    list.appendChild(b);
  });
}

document.addEventListener('keydown', (e) => {
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
    e.preventDefault();
    const pal = $('cmd-palette');
    if (pal) {
      pal.classList.toggle('open');
      if (pal.classList.contains('open')) {
        const inp = $('cmd-palette-input');
        if (inp) { inp.value = ''; inp.focus(); renderCommandPalette(''); }
      }
    }
  } else if (e.key === 'Escape') {
    const pal = $('cmd-palette');
    if (pal) pal.classList.remove('open');
  }
});

const palInput = $('cmd-palette-input');
if (palInput) {
  palInput.addEventListener('input', (e) => renderCommandPalette(e.target.value));
}
