# WinPulse Studio v8.3 — 90-Day Launch & Growth Playbook

## 1. تفعيل صفحة الهبوط (GitHub Pages)
1. افتح مستودعك على GitHub → **Settings** → **Pages**.
2. اختر **Deploy from a branch** → الفرع `master` والمجلد `/docs` ثم **Save**.
3. ستعمل صفحة المنتج فوراً على `https://abdullah-al-ghoul.github.io/WinPulse-Studio-DFIR/`.

## 2. نشر حزمة Winget
1. أنشئ أول إصدار عبر: `git tag v8.3.0 && git push origin master --tags`.
2. انسخ قيمة `WinPulseStudio.exe` من `SHA256SUMS.txt` وضعها في `winget/Abdullah-AL-Ghoul.WinPulseStudio.installer.yaml`.
3. أرسل PR إلى مستودع `microsoft/winget-pkgs` باستخدام مجلد `winget/`.

## 3. نص فيديو تعريفي (60 ثانية)
- **0–10 ث:** "أغلب أدوات تحسين ويندوز تدمر الأدلة الجنائية، وأغلب أدوات DFIR معقدة بدون واجهة."
- **10–35 ث:** عرض وضع `Investigate` + تفعيل `Forensic Lock` التلقائي + `Triage` (DNS/ARP/Process Tree/Prefetch/RWX).
- **35–50 ث:** تصدير حزمة الأدلة مع `SHA-256` وفتح `DFIR_Timeline.csv` في Timeline Explorer.
- **50–60 ث:** التبديل إلى `Optimize` + تطبيق قالب آمن + رابط GitHub.
