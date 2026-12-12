(function () {
  var STORE = null;
  var shots = null;
  var busy = false;
  var overlay = null;

  function store() {
    if (!STORE && window.__telaDraftStore) STORE = window.__telaDraftStore;
    return STORE;
  }

  function specState() {
    var s = store();
    if (!s || !s.getState) return null;
    var st = s.getState();
    return st && st.spec ? st : null;
  }

  function onGenerate() {
    return /^#\/generate/.test(location.hash || '');
  }

  function toast(msg, ms) {
    var el = document.getElementById('tse-toast');
    if (!el) {
      el = document.createElement('div');
      el.id = 'tse-toast';
      document.body.appendChild(el);
    }
    el.textContent = msg;
    el.className = 'tse-toast show';
    clearTimeout(el.__t);
    el.__t = setTimeout(function () { el.className = 'tse-toast'; }, ms || 2600);
  }

  function num(v, d) {
    var n = Number(v);
    return isFinite(n) && n > 0 ? n : d;
  }

  function snap(seconds) {
    var f = Math.round(num(seconds, 5) * 24);
    if (f < 22) f = 22;
    if (f > 651) f = 651;
    var k = Math.max(1, Math.round((f - 5) / 17));
    f = 17 * k + 5;
    if (f > 651) f = 651;
    return { frames: f, seconds: f / 24 };
  }

  function normalize(list) {
    return (list || []).map(function (s, i) {
      s = s || {};
      var sec = num(s.seconds, s.frames ? num(s.frames, 120) / 24 : 5);
      return {
        seconds: Math.round(sec * 100) / 100,
        prompt: String(s.prompt || ''),
        chain: i === 0 ? false : s.chain !== false
      };
    });
  }

  function splitPromptText(text) {
    var re = /镜头\s*(\d+)\s*[（(]\s*([\d.]+)\s*s\s*[）)]\s*[：:]\s*/g;
    var hits = [];
    var m;
    while ((m = re.exec(text)) !== null) hits.push({ index: m.index, len: m[0].length, seconds: Number(m[2]) });
    if (!hits.length) return null;
    var out = [];
    for (var i = 0; i < hits.length; i++) {
      var start = hits[i].index + hits[i].len;
      var end = i + 1 < hits.length ? hits[i + 1].index : text.length;
      var body = text.slice(start, end).trim();
      if (!body) continue;
      out.push({ seconds: hits[i].seconds || 5, prompt: body, chain: out.length > 0 });
    }
    return out.length ? out : null;
  }

  async function readFile(path) {
    var r = await fetch('/api/files/stream?' + new URLSearchParams({ path: path }));
    if (!r.ok) throw new Error('HTTP ' + r.status);
    return await r.text();
  }

  async function loadShots() {
    var st = specState();
    var spec = st.spec;
    var sb = spec.storyboard || {};
    if (Array.isArray(sb.shots) && sb.shots.length) return normalize(sb.shots);
    if (sb.filePath) {
      try {
        var raw = await readFile(sb.filePath);
        var obj = JSON.parse(raw);
        var arr = obj && obj.shots ? obj.shots : obj;
        if (Array.isArray(arr) && arr.length) return normalize(arr);
      } catch (e) { /* fall through */ }
    }
    var fromText = splitPromptText(String((spec.prompt && spec.prompt.text) || ''));
    if (fromText) return fromText;
    return [{ seconds: 5, prompt: '', chain: false }];
  }

  function joinedText(list) {
    return list.map(function (s, i) {
      var sec = snap(s.seconds).seconds;
      return '镜头' + (i + 1) + '（' + (Math.round(sec * 10) / 10).toString().replace(/\.0$/, '') + 's）：' + s.prompt.trim();
    }).join('\n\n');
  }

  function buildSpec(list) {
    var st = specState();
    var spec = JSON.parse(JSON.stringify(st.spec));
    var clean = list.map(function (s, i) {
      return { seconds: snap(s.seconds).seconds, prompt: s.prompt.trim(), chain: i === 0 ? false : !!s.chain };
    });
    spec.storyboard = { source: 'inline', filePath: '', shots: clean };
    spec.prompt = spec.prompt || { text: '', negative: '', fileMode: true };
    spec.prompt.text = joinedText(clean);
    spec.prompt.fileMode = true;
    spec.mode = 'storyboard';
    return spec;
  }

  async function saveDraft(list) {
    var st = specState();
    var spec = buildSpec(list);
    st.setSpec(spec);
    if (st.draftId) {
      await fetch('/api/specs/' + encodeURIComponent(st.draftId), {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ spec: spec, title: st.title || '故事板' })
      });
    }
    return spec;
  }

  function titleFor(list) {
    var first = (list[0] && list[0].prompt || '').replace(/\s+/g, ' ').slice(0, 12);
    return '故事板 ' + list.length + '镜' + (first ? ' · ' + first : '');
  }

  async function submit(list) {
    var spec = await saveDraft(list);
    var st = specState();
    var r = await fetch('/api/jobs', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ spec: spec, title: titleFor(list) })
    });
    var data = await r.json().catch(function () { return null; });
    if (!r.ok) throw new Error((data && (data.detail || data.error && data.error.message)) || ('提交失败 ' + r.status));
    var id = data && data.job ? data.job.id : null;
    toast('已提交 ' + list.length + ' 镜，正在进入队列…', 3000);
    close();
    if (id) setTimeout(function () { location.hash = '#/queue/' + id; }, 250);
  }

  function validate(list) {
    for (var i = 0; i < list.length; i++) {
      if (!list[i].prompt.trim()) return '镜头' + (i + 1) + ' 还是空的';
      var s = num(list[i].seconds, 0);
      if (s <= 0) return '镜头' + (i + 1) + ' 的时长要大于 0';
    }
    return '';
  }

  function updateMeta() {
    if (!overlay) return;
    var total = 0;
    shots.forEach(function (s) { total += snap(s.seconds).seconds; });
    var n = overlay.querySelector('[data-meta]');
    if (n) n.textContent = '共 ' + shots.length + ' 镜 · 约 ' + (Math.round(total * 10) / 10) + ' 秒';
    var note = overlay.querySelector('[data-dirty]');
    if (note) note.textContent = shots.length ? '提交时自动写入任务目录 assets\\storyboard.json' : '';
  }

  function renderList() {
    var body = overlay.querySelector('[data-list]');
    body.innerHTML = '';
    shots.forEach(function (s, i) {
      var card = document.createElement('div');
      card.className = 'tse-shot';

      var head = document.createElement('div');
      head.className = 'tse-shot-head';

      var badge = document.createElement('span');
      badge.className = 'tse-badge';
      badge.textContent = '镜头 ' + (i + 1);
      head.appendChild(badge);

      var dur = document.createElement('label');
      dur.className = 'tse-dur';
      dur.innerHTML = '<span>时长</span>';
      var input = document.createElement('input');
      input.type = 'number';
      input.min = '0.9';
      input.max = '27.1';
      input.step = '0.5';
      input.value = Math.round(snap(s.seconds).seconds * 100) / 100;
      input.addEventListener('input', function () {
        s.seconds = num(input.value, s.seconds);
        var f = snap(s.seconds).frames;
        frames.textContent = f + ' 帧 / ' + (Math.round(f / 24 * 100) / 100) + 's';
        updateMeta();
      });
      dur.appendChild(input);
      dur.appendChild(document.createTextNode(' s'));
      head.appendChild(dur);

      var frames = document.createElement('span');
      frames.className = 'tse-frames';
      var ff = snap(s.seconds).frames;
      frames.textContent = ff + ' 帧 / ' + (Math.round(ff / 24 * 100) / 100) + 's';
      head.appendChild(frames);

      var chain = document.createElement('label');
      chain.className = 'tse-chain';
      var cb = document.createElement('input');
      cb.type = 'checkbox';
      cb.checked = !!s.chain;
      cb.disabled = i === 0;
      cb.addEventListener('change', function () { s.chain = cb.checked; });
      chain.appendChild(cb);
      chain.appendChild(document.createTextNode(' 接续上一镜'));
      head.appendChild(chain);

      var acts = document.createElement('div');
      acts.className = 'tse-acts';
      [['↑', -1], ['↓', 1]].forEach(function (p) {
        var b = document.createElement('button');
        b.type = 'button';
        b.textContent = p[0];
        b.title = p[1] < 0 ? '上移' : '下移';
        b.disabled = (p[1] < 0 && i === 0) || (p[1] > 0 && i === shots.length - 1);
        b.addEventListener('click', function () {
          var j = i + p[1];
          var t = shots[i];
          shots[i] = shots[j];
          shots[j] = t;
          renderList();
        });
        acts.appendChild(b);
      });
      var del = document.createElement('button');
      del.type = 'button';
      del.textContent = '✕';
      del.title = '删除这一镜';
      del.addEventListener('click', function () {
        if (shots.length <= 1) return toast('至少要保留一个镜头');
        shots.splice(i, 1);
        shots.forEach(function (x, k) { if (k === 0) x.chain = false; });
        renderList();
      });
      acts.appendChild(del);
      head.appendChild(acts);

      card.appendChild(head);

      var ta = document.createElement('textarea');
      ta.rows = 4;
      ta.value = s.prompt;
      ta.placeholder = '【主体】…【场景】…【动作】…【镜头】…【光线与风格】…【声音】…（要声音就加【声音】段，并在全局里把音频设为生成）';
      ta.addEventListener('input', function () { s.prompt = ta.value; });
      card.appendChild(ta);

      body.appendChild(card);
    });
    updateMeta();
  }

  function ensureOverlay() {
    if (overlay) return overlay;
    overlay = document.createElement('div');
    overlay.className = 'tse-overlay';
    overlay.innerHTML =
      '<div class="tse-panel" role="dialog" aria-modal="true">' +
      '  <div class="tse-head">' +
      '    <div class="tse-title">分镜编辑器<span data-meta></span></div>' +
      '    <div class="tse-sub">在这里逐镜改提示词和时长；保存后会回填工作台的提示词框，并可直接提交生成。</div>' +
      '  </div>' +
      '  <div class="tse-body"><div class="tse-list" data-list></div>' +
      '    <div class="tse-addrow"><button type="button" class="tse-btn tse-ghost" data-add>＋ 添加镜头</button>' +
      '      <span class="tse-note">单镜上限 651 帧（27.1 秒）；秒数会吸附到 17k+5 帧</span></div>' +
      '  </div>' +
      '  <div class="tse-foot">' +
      '    <span class="tse-note" data-dirty></span>' +
      '    <div class="tse-foot-btns">' +
      '      <button type="button" class="tse-btn tse-ghost" data-close>取消</button>' +
      '      <button type="button" class="tse-btn tse-secondary" data-save>保存草稿</button>' +
      '      <button type="button" class="tse-btn tse-primary" data-submit>保存并提交生成</button>' +
      '    </div>' +
      '  </div>' +
      '</div>';
    document.body.appendChild(overlay);
    overlay.addEventListener('mousedown', function (e) { if (e.target === overlay) close(); });
    overlay.querySelector('[data-close]').addEventListener('click', close);
    overlay.querySelector('[data-add]').addEventListener('click', function () {
      shots.push({ seconds: 5, prompt: '', chain: shots.length > 0 });
      renderList();
      var body = overlay.querySelector('[data-list]');
      body.scrollTop = body.scrollHeight;
    });
    overlay.querySelector('[data-save]').addEventListener('click', function () {
      var err = validate(shots);
      if (err) return toast(err);
      if (busy) return;
      busy = true;
      saveDraft(shots).then(function () {
        toast('已保存分镜（' + shots.length + ' 镜），提示词框已同步');
      }).catch(function (e) {
        toast('保存失败：' + (e && e.message ? e.message : e), 4000);
      }).then(function () { busy = false; });
    });
    overlay.querySelector('[data-submit]').addEventListener('click', function () {
      var err = validate(shots);
      if (err) return toast(err);
      if (busy) return;
      busy = true;
      var btn = overlay.querySelector('[data-submit]');
      btn.disabled = true;
      btn.textContent = '提交中…';
      submit(shots).catch(function (e) {
        toast('提交失败：' + (e && e.message ? e.message : e), 5000);
      }).then(function () {
        busy = false;
        btn.disabled = false;
        btn.textContent = '保存并提交生成';
      });
    });
    return overlay;
  }

  async function open() {
    if (!specState()) return toast('工作台还没准备好，稍等一下再点');
    ensureOverlay();
    overlay.classList.add('show');
    busy = true;
    overlay.querySelector('[data-list]').innerHTML = '<div class="tse-loading">读取当前分镜…</div>';
    try {
      shots = await loadShots();
      if (!shots.length) shots = [{ seconds: 5, prompt: '', chain: false }];
      renderList();
    } catch (e) {
      shots = [{ seconds: 5, prompt: '', chain: false }];
      renderList();
    }
    busy = false;
  }

  function close() {
    if (overlay) overlay.classList.remove('show');
  }

  function pillButton() {
    var b = document.getElementById('tse-open');
    if (!b) {
      b = document.createElement('button');
      b.id = 'tse-open';
      b.type = 'button';
      b.className = 'tse-fab';
      b.addEventListener('click', function (e) { e.preventDefault(); open(); });
      document.body.appendChild(b);
    }
    return b;
  }

  function refresh() {
    var btn = pillButton();
    var st = specState();
    var visible = !!(st && onGenerate() && st.spec && st.spec.mode === 'storyboard');
    btn.style.display = visible ? 'inline-flex' : 'none';
    if (!visible || !st.spec.storyboard) return;
    var sb = st.spec.storyboard || {};
    var n = Array.isArray(sb.shots) ? sb.shots.length : 0;
    btn.textContent = n ? '✎ 分镜编辑器 · ' + n + ' 镜' : '✎ 分镜编辑器';
  }

  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && overlay && overlay.classList.contains('show')) close();
  });
  window.addEventListener('hashchange', function () { setTimeout(refresh, 120); });
  setInterval(refresh, 900);

  var tries = 0;
  (function wait() {
    if (store() && store().getState && store().getState().spec) {
      store().subscribe(refresh);
      refresh();
      return;
    }
    if (tries++ < 60) setTimeout(wait, 400);
  })();
})();
