(function () {
  var TOAST = 'tela-reuse-toast';

  function toast(msg, ms) {
    var el = document.getElementById(TOAST);
    if (!el) {
      el = document.createElement('div');
      el.id = TOAST;
      el.style.cssText = 'position:fixed;left:50%;transform:translateX(-50%);bottom:26px;z-index:9999;' +
        'background:#111827;color:#e8edf5;border:1px solid #2b3448;border-radius:10px;' +
        'padding:10px 16px;font-size:13px;box-shadow:0 8px 26px rgba(0,0,0,.45);max-width:80vw;';
      document.body.appendChild(el);
    }
    el.textContent = msg;
    el.style.opacity = '1';
    clearTimeout(el.__t);
    el.__t = setTimeout(function () { el.style.opacity = '0'; }, ms || 2400);
  }

  function route() {
    var h = location.hash || '';
    var q = h.match(/#\/queue\/([^\/?#]+)/);
    if (q) return { kind: 'queue', id: decodeURIComponent(q[1]) };
    return null;
  }

  async function jobFor(t) {
    var r = await fetch('/api/jobs/' + encodeURIComponent(t.id));
    if (!r.ok) throw new Error('读取任务失败 ' + r.status);
    return (await r.json()).job;
  }

  async function readText(path) {
    try {
      var r = await fetch('/api/files/stream?' + new URLSearchParams({ path: path }));
      if (!r.ok) return '';
      return await r.text();
    } catch (e) {
      return '';
    }
  }

  function shotsToText(shots) {
    var out = [];
    for (var i = 0; i < shots.length; i++) {
      var s = shots[i] || {};
      var head = '镜头' + (i + 1) + (s.seconds ? '（' + s.seconds + 's）' : (s.frames ? '（' + s.frames + '帧）' : ''));
      out.push(head + '：' + (s.prompt || ''));
    }
    return out.join('\n\n');
  }

  async function hydrate(job) {
    var spec = job.spec;
    var argv = job.argv || [];
    if (!spec.prompt) spec.prompt = { text: '', negative: '', fileMode: true };
    if (!spec.prompt.text) {
      var promptArg = null;
      for (var i = 0; i < argv.length; i++) {
        var a = argv[i];
        if (typeof a === 'string' && a.charAt(0) === '@' && /prompt\.txt$/i.test(a)) { promptArg = a.slice(1); break; }
      }
      if (promptArg) {
        var txt = await readText(promptArg);
        if (txt && txt.trim()) { spec.prompt.text = txt.trim(); spec.prompt.fileMode = true; }
      }
    }
    var sb = spec.storyboard;
    if (sb && Array.isArray(sb.shots) && sb.shots.length && !spec.prompt.text) {
      spec.prompt.text = shotsToText(sb.shots);
      spec.prompt.fileMode = true;
    }
    if (sb && sb.source === 'file' && sb.filePath) {
      var raw = await readText(sb.filePath);
      if (raw) {
        try {
          var obj = JSON.parse(raw);
          var shots = obj && obj.shots ? obj.shots : obj;
          if (Array.isArray(shots) && shots.length) {
            sb.shots = shots;
            if (!spec.prompt.text) {
              spec.prompt.text = shotsToText(shots);
              spec.prompt.fileMode = true;
            }
          }
        } catch (e) { /* ignore malformed board */ }
      }
    }
    return spec;
  }

  async function reuse(t, btn) {
    var old = btn.textContent;
    btn.textContent = '复用中…';
    btn.disabled = true;
    try {
      var job = await jobFor(t);
      if (!job || !job.spec) throw new Error('该任务没有保存参数');
      var spec = await hydrate(job);
      var title = '复用 · ' + (job.title || job.id);
      var draftId = ('reuse-' + job.id).replace(/[^A-Za-z0-9_\-]/g, '-');
      var put = await fetch('/api/specs/' + encodeURIComponent(draftId), {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ title: title, spec: spec })
      });
      if (!put.ok) throw new Error('保存草稿失败 ' + put.status);
      var store = window.__telaDraftStore;
      if (store && store.getState && store.getState().loadDraft) {
        store.getState().loadDraft({ id: draftId, title: title, spec: spec, updatedAt: null });
      }
      location.hash = '#/generate';
      toast('已复用参数：' + title + '（可直接改参数再提交）', 3200);
    } catch (e) {
      toast('复用失败：' + (e && e.message ? e.message : e), 4000);
    } finally {
      btn.textContent = old;
      btn.disabled = false;
    }
  }

  function makeBtn(t) {
    var b = document.createElement('button');
    b.type = 'button';
    b.setAttribute('data-tela-reuse', '1');
    b.className = 'btn btn-secondary btn-sm';
    b.textContent = '↺ 复用参数';
    b.title = '把这条任务的全部参数载入生成页，可修改后再提交';
    b.style.cssText = 'margin-left:auto;white-space:nowrap;';
    b.addEventListener('click', function (ev) {
      ev.preventDefault();
      ev.stopPropagation();
      reuse(t, b);
    });
    return b;
  }

  function apply() {
    var t = route();
    if (!t) return;
    var targets = document.querySelectorAll('.job-detail-head');
    Array.prototype.forEach.call(targets, function (c) {
      if (c.querySelector('[data-tela-reuse]')) return;
      c.appendChild(makeBtn(t));
    });
  }

  setInterval(apply, 800);
  window.addEventListener('hashchange', function () { setTimeout(apply, 200); });
})();