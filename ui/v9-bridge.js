(function () {
  function bridge() {
    try { return window.chrome && window.chrome.webview && window.chrome.webview.hostObjects && window.chrome.webview.hostObjects.winpulseBridge; }
    catch (e) { return null; }
  }

  async function invoke(action, payload, dryRun) {
    var host = bridge();
    if (!host) return { ok: false, message: 'WebView2 bridge is not attached. Legacy HTTP mode is still active.', data: null };
    var raw = await host.InvokeEngine(action, JSON.stringify(payload || {}), !!dryRun);
    var parsed = JSON.parse(raw);
    var data = {};
    try { data = parsed.dataJson ? JSON.parse(parsed.dataJson) : {}; } catch (e) { data = { raw: parsed.dataJson }; }
    return { ok: !!parsed.ok, message: parsed.message || '', data: data };
  }

  function toast(text) {
    var stack = document.getElementById('toast-stack');
    if (!stack) { window.alert(text); return; }
    var el = document.createElement('div');
    el.className = 'toast';
    el.textContent = text;
    stack.appendChild(el);
    setTimeout(function () { el.remove(); }, 4200);
  }

  document.addEventListener('click', function (ev) {
    var btn = ev.target.closest('[data-action="v9-health"], [data-action="v9-recommend"], [data-action="v9-lock"]');
    if (!btn) return;
    var action = btn.getAttribute('data-action');
    var title = document.getElementById('v9-engine-title');
    if (action === 'v9-health') {
      invoke('health', {}).then(function (r) {
        if (title) title.textContent = r.ok ? ('Online ' + (r.data.version || '9.1.0')) : r.message;
        toast(r.message);
      });
    } else if (action === 'v9-recommend') {
      invoke('recommend', {}).then(function (r) {
        var top = (r.data && r.data[0]) ? (r.data[0].id + ' · ' + r.data[0].score) : r.message;
        if (title) title.textContent = top;
        toast(r.ok ? ('Top tweak ' + top) : r.message);
      });
    } else if (action === 'v9-lock') {
      invoke('lock.get', {}).then(function (cur) {
        var locked = cur.data && cur.data.locked;
        return invoke(locked ? 'lock.off' : 'lock.on', { reason: locked ? 'Released from UI' : 'Active DFIR Investigation' });
      }).then(function (r) {
        var banner = document.getElementById('forensic-lock-banner');
        if (banner && r.data) banner.classList.toggle('active', !!r.data.locked);
        if (title) title.textContent = r.message;
        toast(r.message);
      });
    }
  });

  window.WinPulseV9 = { invoke: invoke };
})();
