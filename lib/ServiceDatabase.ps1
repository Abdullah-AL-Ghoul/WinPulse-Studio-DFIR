#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 — Hardened Bilingual Windows Services Advisor & Controller.
    Fixes:
      - Hard server-side Critical service block (RpcSs, Dhcp, ProfSvc, NgcSvc/Windows Hello, Appinfo, Winmgmt, etc.)
      - Rejects registry path traversal ('..')
      - Safe OEM classification (NEVER auto-disables Corsair AIO pumps, Asus/Lenovo/HP Fn hotkeys, or fan services!)
      - Protects Boot Analyzer (dps/Wdi*), Xbox/GamePass (Manual instead of Disabled), and Start Search on Win11
      - Proper per-user (*_xxxx) template service handling, NEVER stops running service on 'Manual', bounded Stop timeout
      - Fast registry DependOnService reverse-map (eliminates 250+ slow SCM RPC queries)
#>

Set-StrictMode -Version Latest

function Get-WPServiceKnowledgeBase {
    return @{
        # === CRITICAL CORE WINDOWS (HARD-PROTECTED SERVER-SIDE) ===
        'rpcss'                  = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='نواة الاتصال بين عمليات ويندوز (RPC) — تعطيلها يوقف النظام بالكامل.'; En='Core Windows RPC communication backbone — disabling breaks Windows.' }
        'rpceptmapper'           = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='موجّه نقاط RPC الأساسية — حيوية لتشغيل النظام.'; En='RPC Endpoint Mapper — essential for OS boot and operation.' }
        'dcomlaunch'             = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='مشغّل خدمات DCOM و Plug-and-Play — حيوية جداً.'; En='DCOM Server Process Launcher — essential core OS service.' }
        'plugplay'               = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='التعرف على الأجهزة والقطع المتصلة تلقائياً (USB/صوت/شاشة).'; En='Detects hardware changes (USB, audio, display). Do not disable.' }
        'samss'                  = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='مدير حسابات الأمان وتسجيل الدخول للنظام.'; En='Security Accounts Manager — required for Windows sign-in.' }
        'bfe'                    = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='محرك الفلترة الأساسي لجدار الحماية والشبكة.'; En='Base Filtering Engine — required for Windows Firewall & networking.' }
        'mpssvc'                 = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='جدار حماية Windows Defender الأساسي.'; En='Windows Defender Firewall — protects network traffic.' }
        'dhcp'                   = @{ Tier='Critical'; Rec='Keep'; Cat='Network'; Ar='الحصول على عنوان IP والاتصال بالإنترنت تلقائياً.'; En='DHCP Client — required to obtain IP address and internet access.' }
        'dnscache'               = @{ Tier='Critical'; Rec='Keep'; Cat='Network'; Ar='عميل DNS لفتح المواقع وترجمة أسماء النطاقات.'; En='DNS Client — resolves website domain names.' }
        'nsi'                    = @{ Tier='Critical'; Rec='Keep'; Cat='Network'; Ar='واجهة تخزين الشبكة — ضرورية للإنترنت.'; En='Network Store Interface — required for network connectivity.' }
        'netprofm'               = @{ Tier='Critical'; Rec='Keep'; Cat='Network'; Ar='تحديد شبكات Wi-Fi و Ethernet الحالية.'; En='Network List Service — identifies connected networks.' }
        'nlasvc'                 = @{ Tier='Critical'; Rec='Keep'; Cat='Network'; Ar='استكشاف حالة الاتصال بالشبكة.'; En='Network Location Awareness — detects online/offline state.' }
        'eventlog'               = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='سجل أحداث ويندوز — مطلوب لأدوات التشخيص ومعظم الخدمات.'; En='Windows Event Log — required by many Windows components.' }
        'cryptsvc'               = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='خدمات التشفير والتواقيع الرقمية للتعريفات والتحديثات.'; En='Cryptographic Services — verifies driver/update signatures.' }
        'power'                  = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='إدارة الطاقة والمعالج وإيقاف التشغيل.'; En='Manages CPU power policies, sleep, and shutdown.' }
        'profsvc'                = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='تحميل ملف المستخدم وسطح المكتب عند تسجيل الدخول.'; En='User Profile Service — loads your desktop and settings.' }
        'schedule'               = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='مجدول المهام الأساسي لويندوز.'; En='Task Scheduler — required for core OS maintenance.' }
        'lsm'                    = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='مدير جلسات تسجيل الدخول المحلية.'; En='Local Session Manager — required for Windows desktop sessions.' }
        'brokerinfrastructure'   = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='بنية مهام الخلفية الأساسية لتطبيقات ويندوز.'; En='Background Tasks Infrastructure — required for Windows UI/Apps.' }
        'systemeventsbroker'     = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='منسّق أحداث النظام الأساسية.'; En='System Events Broker — coordinates core OS events.' }
        'staterepository'        = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='قاعدة بيانات قائمة ابدأ وتطبيقات النظام.'; En='State Repository — required for Start Menu & UWP apps.' }
        'coremessagingregistrar' = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='نظام الرسائل الداخلي لواجهة ويندوز.'; En='CoreMessaging — essential for modern Windows shell.' }
        'audiosrv'               = @{ Tier='Critical'; Rec='Keep'; Cat='Audio'; Ar='خدمة الصوت الرئيسية في ويندوز — تعطيلها يقطع الصوت.'; En='Windows Audio — required for sound output and microphone.' }
        'audioendpointbuilder'   = @{ Tier='Critical'; Rec='Keep'; Cat='Audio'; Ar='إدارة أجهزة الصوت (السماعات والمايكروفون).'; En='Windows Audio Endpoint Builder — required for audio devices.' }
        'appinfo'                = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='خدمة تشغيل البرامج كمسؤول (UAC) — تعطيلها يمنع نوافذ الصلاحيات.'; En='Application Information — required for UAC Admin elevation.' }
        'winmgmt'                = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='مستودع إدارة ويندوز (WMI/CIM) — أساسي للنظام والتشخيص.'; En='Windows Management Instrumentation — core OS telemetry & management.' }
        'ngcsvc'                 = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='خدمة رمز الدخول PIN و Windows Hello — تعطيلها يمنع تسجيل الدخول!'; En='Microsoft Passport (Windows Hello PIN) — disabling can lock you out!' }
        'ngcctnrsvc'             = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='حاوية مفاتيح Windows Hello و Passkeys.'; En='Microsoft Passport Container — required for PIN/Passkeys.' }
        'vaultsvc'               = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='مدير بيانات الاعتماد المحفوظة في ويندوز.'; En='Credential Manager — stores Windows & browser credentials.' }
        'keyiso'                 = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='عزل مفاتيح التشفير CNG — ضروري للاتصالات الآمنة و TLS.'; En='CNG Key Isolation — required for TLS & system auth.' }
        'tokenbroker'            = @{ Tier='Critical'; Rec='Keep'; Cat='Security'; Ar='مدير رموز تسجيل الدخول لحسابات مايكروسوفت والمتجر.'; En='Web Account Manager — required for MS Account, Store & Xbox sign-in.' }
        'trustedinstaller'       = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='مثبّت مكونات وتحديثات ويندوز (SFC/DISM).'; En='Windows Modules Installer — required for SFC, DISM & updates.' }
        'clipsvc'                = @{ Tier='Critical'; Rec='Keep'; Cat='Store'; Ar='خدمة تراخيص تطبيقات متجر مايكروسوفت.'; En='Client License Service — required for Store/UWP apps.' }
        'gpsvc'                  = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='عميل نهج المجموعة (Group Policy) — ضروري لإقلاع ويندوز.'; En='Group Policy Client — core Windows login service.' }
        'usermanager'            = @{ Tier='Critical'; Rec='Keep'; Cat='Core'; Ar='مدير جلسات وملفات المستخدمين.'; En='User Manager — essential for interactive Windows sessions.' }

        # === CONDITIONAL & HARDWARE-AWARE ===
        'wlansvc'                = @{ Tier='Conditional'; Rec='Keep'; Cat='Network'; Ar='خدمة الواي فاي (Wi-Fi) — ضرورية للابتوب؛ يمكن تعطيلها فقط في مكتبي بكيبل Ethernet.'; En='WLAN AutoConfig — required for Wi-Fi; disable only on wired-only desktops.' }
        'windefend'              = @{ Tier='Conditional'; Rec='Keep'; Cat='Security'; Ar='مضاد الفيروسات Windows Defender — يُنصح بإبقائه مفعلاً.'; En='Microsoft Defender Antivirus — keep enabled unless another AV is installed.' }
        'wdnissvc'               = @{ Tier='Conditional'; Rec='Keep'; Cat='Security'; Ar='فحص الشبكة لـ Windows Defender.'; En='Defender Network Inspection Service.' }
        'securityhealthservice'  = @{ Tier='Conditional'; Rec='Keep'; Cat='Security'; Ar='واجهة أمن ويندوز (Windows Security).'; En='Windows Security Center status monitor.' }
        'sysmain'                = @{ Tier='Conditional'; Rec='DisableOnHDDorLowRAM'; Cat='Performance'; Ar='خدمة Superfetch للتحميل المسبق — قد ترفع استهلاك القرص على HDD/الأجهزة الضعيفة، أما على SSD+16GB فأثرها شبه معدوم.'; En='Superfetch preloader — optional on Low-RAM PCs; leave enabled on modern NVMe/16GB+.' }
        'wsearch'                = @{ Tier='Conditional'; Rec='Keep'; Cat='Performance'; Ar='فهرسة Windows Search — مطلوبة لسرعة البحث في قائمة ابدأ وملفات ويندوز 11؛ عطّلها فقط على أجهزة HDD البطيئة جداً.'; En='Windows Search Indexer — powers Win11 Start & Settings search; only disable on slow HDDs.' }
        'spooler'                = @{ Tier='Conditional'; Rec='KeepIfPrinter'; Cat='Hardware'; Ar='خدمة الطباعة (Print Spooler) — ضرورية للطابعات و Print to PDF.'; En='Print Spooler — needed for physical printers and Print to PDF.' }
        'bthserv'                = @{ Tier='Conditional'; Rec='KeepIfBluetooth'; Cat='Hardware'; Ar='خدمة البلوتوث — آمنة للتعطيل إن لم يكن لديك بلوتوث.'; En='Bluetooth Support Service — safe to disable if no Bluetooth hardware.' }
        'btagservice'            = @{ Tier='Conditional'; Rec='KeepIfBluetooth'; Cat='Hardware'; Ar='بوابة الصوت عبر البلوتوث (سماعات Bluetooth).'; En='Bluetooth Audio Gateway — needed for Bluetooth headsets.' }
        'tabletinputservice'     = @{ Tier='Conditional'; Rec='KeepIfTouch'; Cat='Hardware'; Ar='لوحة المفاتيح اللمسية والكتابة بالقلم.'; En='Touch Keyboard & Handwriting — unnecessary on non-touch displays.' }
        'wbiosrvc'               = @{ Tier='Conditional'; Rec='KeepIfBiometric'; Cat='Hardware'; Ar='خدمة البصمة والتعرف على الوجه (Windows Hello).'; En='Windows Biometric Service — needed for Fingerprint / IR Face Unlock.' }
        'dps'                    = @{ Tier='Conditional'; Rec='Keep'; Cat='Diagnostics'; Ar='خدمة سياسة التشخيص — ضرورية لعمل محلل الإقلاع (Boot Analyzer) وتشخيص النظام.'; En='Diagnostic Policy Service — required for Windows Boot Performance logging.' }
        'wdiservicehost'         = @{ Tier='Manual'; Rec='Manual'; Cat='Diagnostics'; Ar='مضيف خدمة التشخيص — يعمل عند الطلب.'; En='Diagnostic Service Host — safe as Manual.' }
        'wdisystemhost'          = @{ Tier='Manual'; Rec='Manual'; Cat='Diagnostics'; Ar='مضيف تشخيص النظام — يعمل عند الطلب.'; En='Diagnostic System Host — safe as Manual.' }
        'pcasvc'                 = @{ Tier='Manual'; Rec='Manual'; Cat='System'; Ar='مساعد توافق البرامج — مطلوب لبعض المثبتات ومضادات الغش؛ يفضّل إبقاءه يدوي.'; En='Program Compatibility Assistant — keep Manual for installers & anti-cheats.' }
        'lfsvc'                  = @{ Tier='Conditional'; Rec='Keep'; Cat='Privacy'; Ar='خدمة الموقع الجغرافي — مطلوبة للوضع الليلي والمنطقة الزمنية التلقائية.'; En='Geolocation Service — used by Auto-Timezone & Night Light.' }
        'icssvc'                 = @{ Tier='Manual'; Rec='Manual'; Cat='Network'; Ar='نقطة اتصال الواي فاي المتنقلة (Mobile Hotspot) — يدوي عند الطلب.'; En='Windows Mobile Hotspot — runs on demand when Manual.' }
        'sharedaccess'           = @{ Tier='Manual'; Rec='Manual'; Cat='Network'; Ar='مشاركة اتصال الإنترنت (ICS) — يدوي عند الطلب.'; En='Internet Connection Sharing — runs on demand when Manual.' }
        'wuauserv'               = @{ Tier='Manual'; Rec='Manual'; Cat='Updates'; Ar='تحديثات ويندوز — يدوي يمنع التشغيل المفاجئ دون تعطيل المتجر.'; En='Windows Update — Manual prevents background spikes while keeping Store working.' }
        'usosvc'                 = @{ Tier='Manual'; Rec='Manual'; Cat='Updates'; Ar='منسّق تحديثات ويندوز (Update Orchestrator).'; En='Update Orchestrator Service.' }
        'bits'                   = @{ Tier='Manual'; Rec='Manual'; Cat='Updates'; Ar='النقل الذكي بالخلفية للتحديثات والمتجر.'; En='Background Intelligent Transfer — runs on demand.' }
        'dosvc'                  = @{ Tier='Manual'; Rec='Manual'; Cat='Updates'; Ar='تحسين التسليم (Delivery Optimization) — يفضّل يدوي.'; En='Delivery Optimization — set Manual to curb P2P overhead.' }
        'themes'                 = @{ Tier='Conditional'; Rec='Keep'; Cat='UI'; Ar='ثيمات وألوان ويندوز الحديثة.'; En='Windows Themes — keep enabled for modern UI.' }
        'fontcache'              = @{ Tier='Conditional'; Rec='Keep'; Cat='UI'; Ar='مخبأ الخطوط لتسريع عرض النصوص.'; En='Windows Font Cache — speeds up text rendering.' }
        'lanmanworkstation'      = @{ Tier='Conditional'; Rec='Keep'; Cat='Network'; Ar='مشاركة الملفات عبر الشبكة المحلية (SMB Client).'; En='Workstation — needed for LAN shared folders.' }
        'lanmanserver'           = @{ Tier='Manual'; Rec='Manual'; Cat='Network'; Ar='مشاركة مجلدات جهازك مع الشبكة المحلية.'; En='Server — needed only if sharing folders/printers from this PC.' }
        'vss'                    = @{ Tier='Manual'; Rec='Manual'; Cat='System'; Ar='خدمة نقاط الاستعادة (Volume Shadow Copy) — أبقها يدوي.'; En='Volume Shadow Copy — keep Manual for Restore Points.' }

        # === SAFE TO MANUAL (ON-DEMAND / XBOX / UPDATERS / SYNC) ===
        'xblauthmanager'         = @{ Tier='Manual'; Rec='Manual'; Cat='Xbox'; Ar='تسجيل دخول Xbox Live — يدوي يستهلك 0 MB ويعمل تلقائياً عند تشغيل ألعاب المتجر/Minecraft.'; En='Xbox Live Auth — Manual uses 0 MB idle and preserves Game Pass/Minecraft.' }
        'xblgamesave'            = @{ Tier='Manual'; Rec='Manual'; Cat='Xbox'; Ar='حفظ ألعاب Xbox السحابي — يدوي عند الطلب.'; En='Xbox Live Game Save — runs on demand when Manual.' }
        'xboxnetapisvc'          = @{ Tier='Manual'; Rec='Manual'; Cat='Xbox'; Ar='شبكات Xbox Live — يدوي عند الطلب.'; En='Xbox Live Networking — runs on demand when Manual.' }
        'xboxgipsvc'             = @{ Tier='Manual'; Rec='Manual'; Cat='Xbox'; Ar='ملحقات وأذرع Xbox — يدوي عند الطلب.'; En='Xbox Accessory Management — runs on demand when Manual.' }
        'edgeupdate'             = @{ Tier='Manual'; Rec='Manual'; Cat='Updater'; Ar='محدّث Microsoft Edge الخلفي — يدوي يخفف الإقلاع.'; En='Microsoft Edge Updater — safe as Manual.' }
        'edgeupdatem'            = @{ Tier='Manual'; Rec='Manual'; Cat='Updater'; Ar='محدّث Edge الثانوي — يدوي.'; En='Microsoft Edge Updater (secondary) — safe as Manual.' }
        'onesyncsvc'             = @{ Tier='Manual'; Rec='Manual'; Cat='Sync'; Ar='مزامنة تطبيقات البريد والتقويم — يدوي.'; En='Sync Host for Mail/Calendar apps — safe as Manual.' }
        'cdpusersvc'             = @{ Tier='Manual'; Rec='Manual'; Cat='Sync'; Ar='منصة الأجهزة المتصلة ومشاركة الملفات القريبة.'; En='Connected Devices Platform — safe as Manual.' }
        'pimindexmaintenancesvc' = @{ Tier='Manual'; Rec='Manual'; Cat='Sync'; Ar='فهرسة جهات الاتصال.'; En='Contact Data indexing — safe as Manual.' }
        'unistoresvc'            = @{ Tier='Manual'; Rec='Manual'; Cat='Sync'; Ar='تخزين بيانات البريد والتقويم.'; En='User Data Storage — safe as Manual.' }
        'userdatasvc'            = @{ Tier='Manual'; Rec='Manual'; Cat='Sync'; Ar='الوصول لبيانات جهات الاتصال.'; En='User Data Access — safe as Manual.' }
        'installservice'         = @{ Tier='Manual'; Rec='Manual'; Cat='Store'; Ar='خدمة تثبيت تطبيقات المتجر — تعمل عند الطلب.'; En='Microsoft Store Install Service — runs on demand.' }
        'wpcmonsvc'              = @{ Tier='Manual'; Rec='Manual'; Cat='Optional'; Ar='الرقابة الأبوية (Parental Controls).'; En='Parental Controls — safe as Manual.' }
        'stisvc'                 = @{ Tier='Manual'; Rec='Manual'; Cat='Hardware'; Ar='الماسح الضوئي (Scanner).'; En='Windows Image Acquisition — only needed for scanners.' }
        'termservice'            = @{ Tier='Manual'; Rec='Manual'; Cat='Remote'; Ar='سطح المكتب البعيد (RDP).'; En='Remote Desktop Services — safe as Manual if unused.' }
        'sessionenv'             = @{ Tier='Manual'; Rec='Manual'; Cat='Remote'; Ar='إعدادات سطح المكتب البعيد.'; En='Remote Desktop Configuration — safe as Manual.' }
        'umrdpservice'           = @{ Tier='Manual'; Rec='Manual'; Cat='Remote'; Ar='توجيه أجهزة سطح المكتب البعيد.'; En='Remote Desktop Port Redirector — safe as Manual.' }
        'rtkaudioservice'        = @{ Tier='Conditional'; Rec='Keep'; Cat='Audio'; Ar='خدمة صوت Realtek — أبقها مفعّلة للحفاظ على المنافذ والصوت.'; En='Realtek Audio Service — keep enabled.' }
        'syntpenhservice'        = @{ Tier='Conditional'; Rec='Keep'; Cat='Hardware'; Ar='خدمة لوحة اللمس Synaptics — أبقها مفعّلة على اللابتوب.'; En='Synaptics Touchpad Service — keep enabled on laptops.' }

        # === SAFE TO DISABLE (VETTED TELEMETRY, BLOAT, LEGACY, VETTED OEM TELEMETRY ONLY) ===
        'diagtrack'              = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Telemetry'; Ar='خدمة التتبع والقياس الرئيسية لمايكروسوفت — آمنة 100% للتعطيل.'; En='Connected User Experiences & Telemetry — safe to disable.' }
        'dmwappushservice'       = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Telemetry'; Ar='خدمة توجيه رسائل تتبع WAP Push — آمنة للتعطيل.'; En='WAP Push Telemetry routing — safe to disable.' }
        'diagsvc'                = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Telemetry'; Ar='خدمة تنفيذ التشخيصات الخلفية — آمنة للتعطيل.'; En='Diagnostic Execution Service — safe to disable.' }
        'wersvc'                 = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Telemetry'; Ar='إرسال تقارير أخطاء ويندوز لمايكروسوفت — آمنة للتعطيل.'; En='Windows Error Reporting — uploads crash logs; safe to disable.' }
        'trkwks'                 = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Legacy'; Ar='تتبّع الاختصارات عبر الشبكات المؤسسية — غير مفيد للأجهزة المنزلية.'; En='Distributed Link Tracking Client — enterprise-only.' }
        'mapsbroker'             = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Bloat'; Ar='مدير الخرائط المحمّلة — غير ضروري مع استخدام خرائط المتصفح.'; En='Downloaded Maps Manager — unnecessary if not using Windows Maps.' }
        'retaildemo'             = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Bloat'; Ar='وضع العرض للمتاجر والمحلات — آمن 100% للتعطيل.'; En='Retail Demo Service — store display mode only.' }
        'fax'                    = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Legacy'; Ar='خدمة الفاكس القديمة — آمنة للتعطيل.'; En='Legacy Fax service — safe to disable.' }
        'remoteregistry'         = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Security'; Ar='تعديل الريجستري عن بُعد — تعطيلها يرفع الأمان أيضاً!'; En='Remote Registry — disabling improves security too.' }
        'wmpnetworksvc'          = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Legacy'; Ar='مشاركة مكتبة Windows Media Player على الشبكة.'; En='Windows Media Player Network Sharing — safe to disable.' }
        'phonesvc'               = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Bloat'; Ar='خدمة الهاتف والمكالمات المدمجة.'; En='Phone Service — safe to disable on standard PCs.' }
        'walletservice'          = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Bloat'; Ar='محفظة مايكروسوفت القديمة المتوقفة.'; En='Microsoft Wallet Service — deprecated.' }
        'semgrsvc'               = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Bloat'; Ar='إدارة الدفع عبر NFC.'; En='Payments & NFC Manager — safe to disable.' }
        'sensorservice'          = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Hardware'; Ar='خدمة حساسات الدوران للأجهزة اللوحية.'; En='Sensor Service — mainly for tablets/2-in-1s.' }
        'sensordataservice'      = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Hardware'; Ar='بيانات حساسات الأجهزة اللوحية.'; En='Sensor Data Service — safe to disable on standard PCs.' }
        'sensrsvc'               = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Hardware'; Ar='مراقبة حساس الإضاءة التلقائي.'; En='Sensor Monitoring Service — safe to disable.' }
        'scardsvr'               = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Enterprise'; Ar='خدمة البطاقات الذكية للمؤسسات.'; En='Smart Card service — enterprise only.' }
        'scdeviceenum'           = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='Enterprise'; Ar='تعداد قارئات البطاقات الذكية.'; En='Smart Card Device Enumeration — enterprise only.' }
        'hpsysinfocap'           = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='OEM Bloat'; Ar='خدمة تتبع وتشخيص HP (~25 MB رام) — آمنة للتعطيل.'; En='HP System Info HSA telemetry — safe to disable.' }
        'hpnetworkcap'           = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='OEM Bloat'; Ar='خدمة تتبع شبكة HP — آمنة للتعطيل.'; En='HP Network HSA telemetry — safe to disable.' }
        'hpdiagscap'             = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='OEM Bloat'; Ar='خدمة تشخيص HP الخلفية — آمنة للتعطيل.'; En='HP Diagnostics HSA — safe to disable.' }
        'hpapphelpercap'         = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='OEM Bloat'; Ar='مساعد تطبيقات HP — آمنة للتعطيل.'; En='HP App Helper HSA — safe to disable.' }
        'delldatavaultwizsvc'    = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='OEM Bloat'; Ar='خدمة تتبع Dell Data Vault — آمنة للتعطيل.'; En='Dell Data Vault telemetry — safe to disable.' }
        'ddvdatacollector'       = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='OEM Bloat'; Ar='جامع بيانات Dell Data Vault — آمنة للتعطيل.'; En='Dell Data Vault Collector — safe to disable.' }
        'ddvrulesprocessor'      = @{ Tier='SafeToDisable'; Rec='Disable'; Cat='OEM Bloat'; Ar='معالج قواعد Dell Data Vault — آمنة للتعطيل.'; En='Dell Data Vault Rules Processor — safe to disable.' }
    }
}

function Get-WPServicesAnalysis {
    $kb     = Get-WPServiceKnowledgeBase
    $static = Get-WPStaticHardwareProfile
    $traits = $static.Traits

    # Build fast reverse-dependency map directly from Registry (eliminates 250+ slow SCM RPC queries!)
    $depMap = @{}
    $regSvcInfo = @{}
    $startMap = @{ 0='Boot'; 1='System'; 2='Auto'; 3='Manual'; 4='Disabled' }
    foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction SilentlyContinue)) {
        $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
        if (-not $p) { continue }
        $kn = $k.PSChildName.ToLower()
        if ($p.PSObject.Properties['DependOnService'] -and $p.DependOnService) {
            foreach ($dep in @($p.DependOnService)) {
                $dk = "$dep".ToLower()
                if (-not $depMap.ContainsKey($dk)) { $depMap[$dk] = New-Object System.Collections.ArrayList }
                [void]$depMap[$dk].Add($k.PSChildName)
            }
        }
        if ($p.PSObject.Properties['Type'] -and (([int]$p.Type -band 0x30) -ne 0)) {
            $sc = if ($p.PSObject.Properties['Start']) { [int]$p.Start } else { 3 }
            $regSvcInfo[$kn] = [PSCustomObject]@{
                Name        = $k.PSChildName
                DisplayName = if ($p.PSObject.Properties['DisplayName']) { "$($p.DisplayName)" } else { $k.PSChildName }
                StartMode   = if ($startMap.ContainsKey($sc)) { $startMap[$sc] } else { 'Manual' }
                PathName    = if ($p.PSObject.Properties['ImagePath']) { "$($p.ImagePath)" } else { '' }
            }
        }
    }

    $rawSvcs = @(Get-WPCim 'Win32_Service')
    $list = @()
    if ($rawSvcs.Count -gt 0) {
        foreach ($s in $rawSvcs) {
            $list += [PSCustomObject]@{
                Name        = "$($s.Name)"
                DisplayName = "$($s.DisplayName)"
                State       = "$($s.State)"
                StartMode   = "$($s.StartMode)"
                PathName    = "$($s.PathName)"
            }
        }
    } else {
        foreach ($v in $regSvcInfo.Values) {
            $list += [PSCustomObject]@{ Name = $v.Name; DisplayName = $v.DisplayName; State = 'Unknown'; StartMode = $v.StartMode; PathName = $v.PathName }
        }
    }

    $results = New-Object System.Collections.ArrayList
    $counts = [ordered]@{ Total = 0; Running = 0; Critical = 0; Conditional = 0; Manual = 0; SafeToDisable = 0; RecommendedAction = 0 }

    foreach ($svc in $list) {
        $key = $svc.Name.ToLower()
        $baseKey = $key -replace '_[0-9a-f]{4,}$', ''
        $entry = $null
        if ($kb.ContainsKey($key)) { $entry = $kb[$key] }
        elseif ($kb.ContainsKey($baseKey)) { $entry = $kb[$baseKey] }

        $isCoreWin = ($svc.PathName -match '(?i)\\Windows\\(system32|SysWOW64|servicing|WinSxS|SystemApps)\\|svchost\.exe')
        $tier = 'Conditional'; $rec = 'Keep'; $cat = if ($isCoreWin) { 'Windows' } else { 'ThirdParty' }
        $descAr = ''; $descEn = ''

        if ($entry) {
            $tier = $entry.Tier; $rec = $entry.Rec; $cat = $entry.Cat; $descAr = $entry.Ar; $descEn = $entry.En
            switch ($rec) {
                'DisableOnHDDorLowRAM' {
                    if ($traits.IsLowRAM -or $traits.IsHDD) {
                        $tier = 'Conditional'; $rec = 'Optional'
                        $descAr += ' [ملاحظة: اختياري على الأجهزة ذات الرام المنخفض — على HDD يسرّع الإقلاع أحياناً لكنه قد يرفع نشاط القرص لحظياً]'
                        $descEn += ' [Note: Optional on Low-RAM PCs; review disk activity before disabling on HDD]'
                    } else { $rec = 'Keep' }
                }
                'KeepIfPrinter' {
                    if (-not $traits.HasPrinter) { $rec = 'Optional'; $descAr += ' [لم يتم رصد طابعة فعلية]'; $descEn += ' [No physical printer detected]' } else { $rec = 'Keep' }
                }
                'KeepIfBluetooth' {
                    if (-not $traits.HasBluetooth) { $tier = 'SafeToDisable'; $rec = 'Disable'; $descAr += ' [لا يوجد بلوتوث — آمنة للتعطيل]'; $descEn += ' [No Bluetooth hardware — safe to disable]' } else { $rec = 'Keep' }
                }
                'KeepIfTouch' {
                    if (-not $traits.HasTouch) { $tier = 'SafeToDisable'; $rec = 'Disable'; $descAr += ' [شاشتك ليست لمسية — آمنة للتعطيل]'; $descEn += ' [Non-touch display — safe to disable]' } else { $rec = 'Keep' }
                }
                'KeepIfBiometric' {
                    if (-not $traits.HasBiometric) { $tier = 'Manual'; $rec = 'Manual'; $descAr += ' [لا يوجد مستشعر بصمة/وجه — آمنة كيدوي]'; $descEn += ' [No biometric/IR sensor — safe as Manual]' } else { $rec = 'Keep' }
                }
            }
        } else {
            if ($key -match '^(googleupdater|edgeupdate|adobe|mozilla|brave|opera|steam|epic|origin|uplay).*update') {
                $tier = 'Manual'; $rec = 'Manual'; $cat = 'Updater'
                $descAr = 'خدمة تحديث خلفية لبرنامج خارجي — تحويلها ليدوي يخفف الإقلاع.'
                $descEn = 'Third-party background updater — safe to set Manual.'
            } elseif ($key -match '^(hp|dell|lenovo|asus|acer|razer|corsair|armoury|nahimic)') {
                # SAFE OEM GUARD: NEVER auto-disable unknown OEM hardware/fan/AIO/hotkey services!
                $tier = 'Conditional'; $rec = 'Review'; $cat = 'OEM'
                $descAr = 'خدمة شركة مصنّعة (OEM) — قد تتحكم بالمراوح أو التبريد المائي أو أزرار Fn؛ راجعها يدوياً قبل أي تعديل.'
                $descEn = 'OEM vendor service — may control fan curves, AIO cooler, or Fn hotkeys; review manually.'
            } elseif ($isCoreWin) {
                $tier = 'Conditional'; $rec = 'Keep'; $cat = 'Windows'
                $descAr = 'خدمة نظام ويندوز مدمجة — افحص التبعيات قبل أي تغيير.'
                $descEn = 'Built-in Windows service — inspect dependencies before modifying.'
            } else {
                $tier = 'Conditional'; $rec = 'Review'; $cat = 'ThirdParty'
                $descAr = 'خدمة لبرنامج خارجي مثبّت — يمكنك تحويلها ليدوي إن لم تستخدمه يومياً.'
                $descEn = 'Installed third-party software service — switch to Manual if rarely used.'
            }
        }

        $deps = if ($depMap.ContainsKey($key)) { @($depMap[$key].ToArray()) } else { @() }
        $needsAction = (($rec -eq 'Disable' -and $svc.StartMode -ne 'Disabled') -or ($rec -eq 'Manual' -and $svc.StartMode -eq 'Auto'))

        $counts.Total++
        if ($svc.State -eq 'Running') { $counts.Running++ }
        $counts[$tier]++
        if ($needsAction) { $counts.RecommendedAction++ }

        [void]$results.Add([PSCustomObject]@{
            Name        = $svc.Name
            DisplayName = $svc.DisplayName
            State       = $svc.State
            StartMode   = $svc.StartMode
            Tier        = $tier
            Recommended = $rec
            NeedsAction = $needsAction
            Category    = $cat
            DescAr      = $descAr
            DescEn      = $descEn
            Dependents  = $deps
            IsCoreWin   = $isCoreWin
        })
    }

    $tierWeight = @{ 'SafeToDisable'=1; 'Manual'=2; 'Conditional'=3; 'Critical'=4 }
    $sorted = @($results | Sort-Object @{ Expression = { if ($_.NeedsAction) { 0 } else { 1 } } }, @{ Expression = { $tierWeight[$_.Tier] } }, Name)
    return [PSCustomObject]@{ Counts = $counts; Services = $sorted }
}

function Set-WPServiceControl {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][ValidateSet('Start', 'Stop', 'Auto', 'Manual', 'Disabled')][string]$Action,
        [switch]$DryRun
    )
    # 1. Path traversal & character sanitization
    if ($Name -notmatch '^[A-Za-z0-9_\-\.\$ ]+$' -or $Name.Contains('..') -or $Name -match '^\.+$') {
        return [PSCustomObject]@{ OK = $false; Message = "Invalid service name: '$Name'" }
    }

    if ($Action -in @('Stop','Disabled') -and (Get-Command Test-DFIRProtectedTarget -ErrorAction SilentlyContinue) -and (Test-DFIRProtectedTarget -TargetName $Name)) {
        return [PSCustomObject]@{ OK = $false; Message = "Blocked by Protected Boot Allowlist: '$Name' cannot be stopped or disabled." }
    }
    # 2. Hard server-side Critical service guardrail!
    $kb = Get-WPServiceKnowledgeBase
    $key = $Name.ToLower()
    $baseKey = $key -replace '_[0-9a-f]{4,}$', ''
    $entry = if ($kb.ContainsKey($key)) { $kb[$key] } elseif ($kb.ContainsKey($baseKey)) { $kb[$baseKey] } else { $null }
    if ($entry -and $entry.Tier -eq 'Critical' -and $Action -in @('Stop', 'Manual', 'Disabled')) {
        return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = "BLOCKED: '$Name' is a Critical core Windows service and cannot be stopped or disabled." }
    }

    # Per-user service (*_xxxx) template resolution for StartMode config
    $isPerUser = ($Name -match '^(.+)_[0-9a-fA-F]{4,}$')
    $configTarget = if ($isPerUser -and $Action -in @('Auto','Manual','Disabled')) { $Matches[1] } else { $Name }
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$configTarget"
    if (-not (Test-Path -LiteralPath $regPath)) {
        $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
        $configTarget = $Name
        if (-not (Test-Path -LiteralPath $regPath)) {
            return [PSCustomObject]@{ OK = $false; Message = "Service '$Name' not found." }
        }
    }

    Ensure-WPAutoBaseline -DryRun:$DryRun
    $beforeStart   = Get-WPRegValue $regPath 'Start' 3
    $beforeDelayed = Get-WPRegValue $regPath 'DelayedAutostart' $null
    $svcObj = Get-Service -Name $Name -ErrorAction SilentlyContinue
    $wasRunning = ($null -ne $svcObj -and $svcObj.Status -eq 'Running')
    $undoPayload = [PSCustomObject]@{ Kind = 'Service'; Name = $configTarget; BeforeStart = $beforeStart; BeforeDelayed = $beforeDelayed; WasRunning = $wasRunning }

    if ($DryRun) {
        $je = Add-WPJournalEntry -Kind 'Service' -Target $configTarget -Action $Action -BeforeValue "Start=$beforeStart,Run=$wasRunning" -AfterValue "DryRun:$Action" -Status 'DryRun' -UndoPayload $undoPayload -Verified $true
        return [PSCustomObject]@{ OK = $true; Verified = $true; EntryId = $je.Id; Message = "DryRun: Would execute '$Action' on service '$configTarget' (Undo Ready)" }
    }

    try {
        switch ($Action) {
            'Start' {
                $sc = New-Object System.ServiceProcess.ServiceController($Name)
                try {
                    if ($sc.Status -ne [System.ServiceProcess.ServiceControllerStatus]::Running) {
                        $sc.Start()
                        $sc.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Running, [TimeSpan]::FromSeconds(10))
                    }
                } finally { $sc.Dispose() }
            }
            'Stop' {
                $sc = New-Object System.ServiceProcess.ServiceController($Name)
                try {
                    if ($sc.Status -ne [System.ServiceProcess.ServiceControllerStatus]::Stopped) {
                        $sc.Stop()
                        $sc.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Stopped, [TimeSpan]::FromSeconds(10))
                    }
                } finally { $sc.Dispose() }
            }
            'Auto' {
                & sc.exe config $configTarget start= auto 2>$null | Out-Null
                Set-ItemProperty -LiteralPath $regPath -Name 'Start' -Value 2 -ErrorAction SilentlyContinue
            }
            'Manual' {
                # NEVER forcibly stop active sessions/RDP/updates when switching to Manual!
                & sc.exe config $configTarget start= demand 2>$null | Out-Null
                Set-ItemProperty -LiteralPath $regPath -Name 'Start' -Value 3 -ErrorAction SilentlyContinue
            }
            'Disabled' {
                try {
                    $sc = New-Object System.ServiceProcess.ServiceController($Name)
                    try {
                        if ($sc.Status -eq [System.ServiceProcess.ServiceControllerStatus]::Running -and $sc.CanStop) {
                            $sc.Stop()
                            $sc.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Stopped, [TimeSpan]::FromSeconds(8))
                        }
                    } finally { $sc.Dispose() }
                } catch { }
                & sc.exe config $configTarget start= disabled 2>$null | Out-Null
                Set-ItemProperty -LiteralPath $regPath -Name 'Start' -Value 4 -ErrorAction SilentlyContinue
            }
        }
        $afterStart = Get-WPRegValue $regPath 'Start' $beforeStart
        $svcAfter = Get-Service -Name $Name -ErrorAction SilentlyContinue
        $verified = $true
        switch ($Action) {
            'Start'    { $verified = ($null -ne $svcAfter -and $svcAfter.Status -eq 'Running') }
            'Stop'     { $verified = ($null -ne $svcAfter -and $svcAfter.Status -eq 'Stopped') }
            'Auto'     { $verified = ($afterStart -eq 2) }
            'Manual'   { $verified = ($afterStart -eq 3) }
            'Disabled' { $verified = ($afterStart -eq 4) }
        }
        $je = Add-WPJournalEntry -Kind 'Service' -Target $configTarget -Action $Action -BeforeValue "Start=$beforeStart" -AfterValue "Start=$afterStart,$Action" -Status $(if($verified){'OK'}else{'Error'}) -UndoPayload $undoPayload -Verified $verified
        if (-not $verified) {
            return [PSCustomObject]@{ OK = $false; Verified = $false; EntryId = $je.Id; Message = "Verification failed on service '$configTarget' after '$Action' (Start=$afterStart)." }
        }
        return [PSCustomObject]@{ OK = $true; Verified = $true; EntryId = $je.Id; Message = "Verified OK: Service '$configTarget' -> $Action" }
    } catch {
        [void](Add-WPJournalEntry -Kind 'Service' -Target $configTarget -Action $Action -BeforeValue "Start=$beforeStart" -AfterValue $_.Exception.Message -Status 'Error' -Verified $false)
        return [PSCustomObject]@{ OK = $false; Verified = $false; Message = $_.Exception.Message }
    }
}

function Invoke-WPServiceSmartClean {
    param(
        [ValidateSet('Safe', 'Revival')][string]$Mode = 'Safe',
        [switch]$DryRun
    )
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $analysis = Get-WPServicesAnalysis
    $applied = 0
    foreach ($s in $analysis.Services) {
        if (-not $s.NeedsAction) { continue }
        if ($s.Tier -eq 'Critical') { continue }
        if ($Mode -eq 'Safe' -and $s.Tier -notin @('SafeToDisable', 'Manual')) { continue }
        $act = if ($s.Recommended -eq 'Disable') { 'Disabled' } elseif ($s.Recommended -eq 'Manual') { 'Manual' } else { '' }
        if ($act) {
            $r = Set-WPServiceControl -Name $s.Name -Action $act -DryRun:$DryRun
            if ($r.OK) { $applied++ }
        }
    }
    return [PSCustomObject]@{ OK = $true; Applied = $applied; Message = "Smart Services ($Mode): safely optimized $applied services." }
}
