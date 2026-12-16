/*
 * tela-0110-enhance.js — portable bundle UI helper for Tela Desktop 0.11.x
 *
 * Adds one thing upstream 0.11.0 does not have: a "复用参数到工作台" button on the
 * 队列 (queue) task detail page. It reads the task's own parameter spec from the
 * 作品库 record (same source as the library's native 一键复现), saves it into the
 * main draft, and reloads the 生成 page so every parameter — prompt text, storyboard
 * shots, model, LoRA, sampler/steps, size, frames/duration, seed, refs — is restored
 * for editing before submitting again.
 *
 * Notes:
 *  - Tasks that were never indexed in 作品库 (e.g. failed jobs with no output file)
 *    have no saved spec; the button then reports that and suggests retrying instead.
 *  - For storyboard tasks the workbench prompt box shows the "镜头N（5s）：..." text;
 *    the bundle's tela.exe shim re-parses that text into shots at render time, so
 *    editing the prompt text / durations there and pressing 开始生成 takes effect.
 */
(function () {
  if (window.__telaBundleEnhance0110) return;
  window.__telaBundleEnhance0110 = true;

  function toast(msg) {
    try {
      var el = document.createElement('div');
      el.textContent = msg;
      el.style.cssText = 'position:fixed;right:20px;bottom:20px;z-index:2147483000;max-width:420px;padding:10px 14px;border-radius:10px;background:#1c2333;color:#e8edf5;border:1px solid #3a4660;box-shadow:0 8px 24px rgba(0,0,0,.45);font-size:13px;line-height:1.5;white-space:pre-wrap;';
      document.body.appendChild(el);
      setTimeout(function () { try { el.remove(); } catch (e) {} }, 4200);
    } catch (e) {}
  }

  async function apiJson(path, opts) {
    var r = await fetch(path, opts);
    if (!r.ok) throw new Error('HTTP ' + r.status);
    return await r.json();
  }

  async function reuseJob(jobId, btn) {
    var oldText = btn.textContent;
    btn.disabled = true;
    btn.textContent = '正在载入参数…';
    try {
      var lib = await apiJson('/api/library?limit=500&offset=0');
      var items = (lib && lib.items) || [];
      var item = null;
      for (var i = 0; i < items.length; i++) {
        if (items[i] && items[i].jobId === jobId) { item = items[i]; break; }
      }
      if (!item) throw new Error('作品库里没有这条任务的记录（失败或没有产出的任务不保留参数快照，可直接用「重试」）');
      var sp = await apiJson('/api/library/' + encodeURIComponent(item.id) + '/spec');
      if (!sp || !sp.spec) throw new Error('没有拿到参数');
      var title = '复现 · ' + (item.name || jobId);
      var put = await fetch('/api/specs/main', {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ spec: sp.spec, title: title })
      });
      if (!put.ok) throw new Error('保存草稿失败 HTTP ' + put.status);
      try { localStorage.setItem('tela-bundle-reuse-toast', '已把参数载入工作台：' + title + '（可修改后重新生成）'); } catch (e) {}
      location.hash = '#/generate';
      location.reload();
    } catch (e) {
      btn.disabled = false;
      btn.textContent = oldText;
      toast('复用失败：' + (e && e.message ? e.message : String(e)));
    }
  }

  function injectQueueReuse() {
    var m = (location.hash || '').match(/^#\/queue\/([^/?#]+)/);
    if (!m) return;
    var jobId = decodeURIComponent(m[1]);
    var detail = document.querySelector('.job-detail');
    if (!detail) return;
    var head = detail.querySelector('.job-detail-head');
    if (!head) return;
    if (detail.querySelector('#tela-bundle-reuse-row')) return;
    var titleEl = head.querySelector('.job-detail-title h2');
    var row = document.createElement('div');
    row.id = 'tela-bundle-reuse-row';
    row.className = 'row gap-2 wrap';
    row.style.cssText = 'margin:10px 0 2px;align-items:center;';
    var btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'btn btn-secondary btn-sm';
    btn.textContent = '↺ 复用参数到工作台';
    btn.title = '把这条任务的参数（提示词/分镜、模型、LoRA、采样步数、画幅、时长、种子、参考素材）载入生成工作台，可修改后重新提交';
    btn.addEventListener('click', function () { reuseJob(jobId, btn); });
    var hint = document.createElement('span');
    hint.className = 'muted small';
    hint.textContent = '载入工作台后可改提示词、时长等参数再提交';
    row.appendChild(btn);
    row.appendChild(hint);
    head.parentElement.insertBefore(row, head.nextSibling);
    // guard against React re-render removing the node
    if (titleEl) row.setAttribute('data-job', jobId);
  }

  function pendingToast() {
    try {
      var t = localStorage.getItem('tela-bundle-reuse-toast');
      if (t) { localStorage.removeItem('tela-bundle-reuse-toast'); toast(t); }
    } catch (e) {}
  }

  function start() {
    injectQueueReuse();
    pendingToast();
    try {
      new MutationObserver(function () { injectQueueReuse(); }).observe(document.body, { childList: true, subtree: true });
    } catch (e) {}
    window.addEventListener('hashchange', function () { setTimeout(injectQueueReuse, 30); setTimeout(injectQueueReuse, 400); setTimeout(injectQueueReuse, 1200); });
    setInterval(injectQueueReuse, 900);
  }

  if (document.body) start();
  else document.addEventListener('DOMContentLoaded', start);
})();