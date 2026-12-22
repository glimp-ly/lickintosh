(function () {
  "use strict";

  var SUPPORTED_LANGS = ["en", "fr", "es"];
  var currentLang = "en";
  var currentWaterStyle = "calm";
  var currentLevel = "top";
  var currentCodeTab = "qml";
  var waterEngineApi = null;

  var WATER_STYLES = {
    calm: {
      nameKey: "poseidon.styleCalm",
      descKey: "poseidon.descCalm",
      swell: "0.45",
      causticGain: "0",
      tintMode: "0",
      streak: "0",
      fallSpeed: "0",
      vortexAmount: "0",
      spin: "0"
    },
    rain: {
      nameKey: "poseidon.styleRain",
      descKey: "poseidon.descRain",
      swell: "0.3",
      causticGain: "1",
      tintMode: "0",
      streak: "0",
      fallSpeed: "0",
      vortexAmount: "0",
      spin: "0"
    },
    cascade: {
      nameKey: "poseidon.styleCascade",
      descKey: "poseidon.descCascade",
      swell: "0.25",
      causticGain: "0",
      tintMode: "0",
      streak: "1",
      fallSpeed: "0.9",
      vortexAmount: "0",
      spin: "0"
    },
    whirlpool: {
      nameKey: "poseidon.styleWhirlpool",
      descKey: "poseidon.descWhirlpool",
      swell: "0.2",
      causticGain: "0.5",
      tintMode: "0",
      streak: "0",
      fallSpeed: "0",
      vortexAmount: "1",
      spin: "1"
    },
    lagoon: {
      nameKey: "poseidon.styleLagoon",
      descKey: "poseidon.descLagoon",
      swell: "0.8",
      causticGain: "2.5",
      tintMode: "2",
      streak: "0",
      fallSpeed: "0",
      vortexAmount: "0",
      spin: "0"
    }
  };

  var PLUGIN_LEVELS = {
    bottom: {
      hook: "RENDER_POST_WALLPAPER",
      sceneKey: "plugin.levelBottomScene"
    },
    top: {
      hook: "RENDER_POST_WINDOWS",
      sceneKey: "plugin.levelTopScene"
    },
    overlay: {
      hook: "renderLayer (fallback: RENDER_LAST_MOMENT)",
      sceneKey: "plugin.levelOverlayScene"
    }
  };

  var PLUGIN_SNIPPETS = {
    qml: [
      "import Lickintosh.Blur",
      "",
      "BlurScene {",
      "    anchors.fill: parent",
      "    output: \"DP-1\"",
      "    level: \"top\"",
      "}"
    ].join("\n"),
    build: [
      "cd plugin",
      "cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release",
      "cmake --build build",
      "hyprctl plugin load (realpath build/lickintosh_blur.so)"
    ].join("\n"),
    lua: [
      "hl.plugin.load(\"/path/to/lickintosh_blur.so\")",
      "hl.plugin.lickintosh_blur.allow(\"quickshell\")",
      "hl.plugin.lickintosh_blur.sync(\"finish\")",
      "hl.config({ debug = { disable_logs = false } })"
    ].join("\n"),
    poseidon: [
      "git clone --depth 1 --filter=blob:none --sparse https://github.com/kelian-4/lickintosh",
      "cd lickintosh; and git sparse-checkout set plugin/demo/eau"
    ].join("\n")
  };

  function safeStorageGet(key) {
    try {
      return window.localStorage.getItem(key);
    } catch (err) {
      return null;
    }
  }

  function safeStorageSet(key, value) {
    try {
      window.localStorage.setItem(key, value);
    } catch (err) {
      return;
    }
  }

  function resolvePath(obj, path) {
    var parts = path.split(".");
    var cursor = obj;
    for (var i = 0; i < parts.length; i += 1) {
      if (!cursor || typeof cursor !== "object") {
        return "";
      }
      cursor = cursor[parts[i]];
    }
    return cursor === undefined ? "" : cursor;
  }

  function t(path) {
    var dict = window.LICKINTOSH_I18N && window.LICKINTOSH_I18N[currentLang];
    var value = resolvePath(dict, path);
    if (value) {
      return value;
    }
    var fallback = window.LICKINTOSH_I18N && window.LICKINTOSH_I18N.en;
    return resolvePath(fallback, path) || "";
  }

  function detectInitialLang() {
    var saved = safeStorageGet("lickintosh-lang");
    if (saved && SUPPORTED_LANGS.indexOf(saved) !== -1) {
      return saved;
    }
    var candidates = [];
    if (Array.isArray(navigator.languages)) {
      candidates = navigator.languages;
    } else if (navigator.language) {
      candidates = [navigator.language];
    }
    for (var i = 0; i < candidates.length; i += 1) {
      var code = String(candidates[i] || "").toLowerCase().slice(0, 2);
      if (SUPPORTED_LANGS.indexOf(code) !== -1) {
        return code;
      }
    }
    return "en";
  }

  function applyTheme(theme) {
    var valid = theme === "dark" ? "dark" : "light";
    document.documentElement.setAttribute("data-theme", valid);
    safeStorageSet("lickintosh-theme", valid);
  }

  function initTheme() {
    var saved = safeStorageGet("lickintosh-theme");
    applyTheme(saved === "dark" ? "dark" : "light");
    window.requestAnimationFrame(function () {
      document.documentElement.classList.remove("is-preload");
    });
    var toggle = document.getElementById("themeToggle");
    if (toggle) {
      toggle.addEventListener("click", function () {
        var next = document.documentElement.getAttribute("data-theme") === "dark" ? "light" : "dark";
        applyTheme(next);
      });
    }
  }

  function pulseClass(el, cls) {
    if (!el) {
      return;
    }
    el.classList.remove(cls);
    void el.offsetWidth;
    el.classList.add(cls);
  }

  function renderPills(containerId, items, className) {
    var el = document.getElementById(containerId);
    if (!el || !Array.isArray(items)) {
      return;
    }
    el.innerHTML = "";
    items.forEach(function (label) {
      var span = document.createElement("span");
      span.className = className;
      span.textContent = label;
      el.appendChild(span);
    });
  }

  function renderSpecRows(containerId, rows) {
    var el = document.getElementById(containerId);
    if (!el || !Array.isArray(rows)) {
      return;
    }
    el.innerHTML = "";
    rows.forEach(function (pair) {
      var row = document.createElement("div");
      row.className = "spec-row";
      var key = document.createElement("div");
      key.className = "spec-key";
      key.textContent = pair[0];
      var val = document.createElement("div");
      val.className = "spec-val";
      val.textContent = pair[1];
      row.appendChild(key);
      row.appendChild(val);
      el.appendChild(row);
    });
  }

  function renderKeybinds(filterText) {
    var grid = document.getElementById("keybindGrid");
    if (!grid) {
      return;
    }
    var list = t("specs.keybinds");
    if (!Array.isArray(list)) {
      return;
    }
    var q = String(filterText || "").trim().toLowerCase();
    grid.innerHTML = "";
    list.forEach(function (entry) {
      var keys = entry[0];
      var action = entry[1];
      var haystack = (keys.join(" ") + " " + action).toLowerCase();
      if (q && haystack.indexOf(q) === -1) {
        return;
      }
      var item = document.createElement("div");
      item.className = "keybind-item";

      var keyWrap = document.createElement("div");
      keyWrap.className = "keybind-keys";
      keys.forEach(function (k) {
        var cap = document.createElement("kbd");
        cap.className = "keycap";
        cap.textContent = k;
        keyWrap.appendChild(cap);
      });

      var desc = document.createElement("span");
      desc.className = "keybind-action";
      desc.textContent = action;

      item.appendChild(keyWrap);
      item.appendChild(desc);
      grid.appendChild(item);
    });
  }

  function renderFaq() {
    var listEl = document.getElementById("faqList");
    if (!listEl) {
      return;
    }
    var items = t("faq.items");
    if (!Array.isArray(items)) {
      return;
    }
    listEl.innerHTML = "";
    items.forEach(function (entry, idx) {
      var item = document.createElement("div");
      item.className = "faq-item";
      if (idx === 0) {
        item.classList.add("is-open");
      }

      var btn = document.createElement("button");
      btn.type = "button";
      btn.className = "faq-trigger";
      btn.setAttribute("aria-expanded", idx === 0 ? "true" : "false");

      var qSpan = document.createElement("span");
      qSpan.className = "faq-question";
      qSpan.textContent = entry.q;

      var plus = document.createElement("span");
      plus.className = "faq-plus";
      plus.setAttribute("aria-hidden", "true");

      btn.appendChild(qSpan);
      btn.appendChild(plus);

      var wrap = document.createElement("div");
      wrap.className = "faq-answer-wrap";
      var ans = document.createElement("div");
      ans.className = "faq-answer";
      var inner = document.createElement("div");
      inner.className = "faq-answer-inner";
      inner.textContent = entry.a;
      ans.appendChild(inner);
      wrap.appendChild(ans);

      btn.addEventListener("click", function () {
        var open = item.classList.toggle("is-open");
        btn.setAttribute("aria-expanded", open ? "true" : "false");
      });

      item.appendChild(btn);
      item.appendChild(wrap);
      listEl.appendChild(item);
    });
  }

  function updateWaterStyleUI(styleName) {
    var cfg = WATER_STYLES[styleName] || WATER_STYLES.calm;
    currentWaterStyle = styleName in WATER_STYLES ? styleName : "calm";

    var nameEl = document.getElementById("waterActiveName");
    var descEl = document.getElementById("waterActiveDesc");
    if (nameEl) {
      nameEl.textContent = t(cfg.nameKey);
    }
    if (descEl) {
      descEl.textContent = t(cfg.descKey);
    }

    var map = {
      uSwell: cfg.swell,
      uCaustic: cfg.causticGain,
      uTint: cfg.tintMode,
      uStreak: cfg.streak,
      uFall: cfg.fallSpeed,
      uVortex: cfg.vortexAmount,
      uSpin: cfg.spin
    };
    Object.keys(map).forEach(function (id) {
      var node = document.getElementById(id);
      if (node) {
        node.textContent = map[id];
      }
    });

    var buttons = document.querySelectorAll("#waterStyleTabs .style-pill");
    buttons.forEach(function (btn) {
      var active = btn.getAttribute("data-style") === currentWaterStyle;
      btn.classList.toggle("active", active);
      btn.setAttribute("aria-selected", active ? "true" : "false");
    });

    if (waterEngineApi) {
      waterEngineApi.onStyleChange(currentWaterStyle);
    }
  }

  function updateLevelUI(levelName, animate) {
    var cfg = PLUGIN_LEVELS[levelName] || PLUGIN_LEVELS.top;
    currentLevel = levelName in PLUGIN_LEVELS ? levelName : "top";
    var hookEl = document.getElementById("levelHook");
    var sceneEl = document.getElementById("levelScene");
    if (hookEl) {
      hookEl.textContent = cfg.hook;
    }
    if (sceneEl) {
      sceneEl.textContent = t(cfg.sceneKey);
    }
    var buttons = document.querySelectorAll("#levelTabs .style-pill");
    buttons.forEach(function (btn) {
      var active = btn.getAttribute("data-level") === currentLevel;
      btn.classList.toggle("active", active);
      btn.setAttribute("aria-selected", active ? "true" : "false");
    });
    if (animate) {
      pulseClass(document.querySelector(".level-detail"), "is-switching");
    }
  }

  function updateVideoLabel() {
    var video = document.getElementById("poseidonVideo");
    var btn = document.getElementById("videoPlayBtn");
    var label = document.getElementById("videoPlayLabel");
    if (!video || !btn || !label) {
      return;
    }
    var playing = !video.paused && !video.ended;
    btn.classList.toggle("is-playing", playing);
    label.textContent = playing ? t("poseidon.pause") : t("poseidon.play");
  }

  function applyLanguage(lang, persist) {
    currentLang = SUPPORTED_LANGS.indexOf(lang) !== -1 ? lang : "en";
    if (persist) {
      safeStorageSet("lickintosh-lang", currentLang);
    }

    document.documentElement.lang = currentLang;
    document.title = t("meta.title");
    var metaDesc = document.querySelector("meta[name=\"description\"]");
    if (metaDesc) {
      metaDesc.setAttribute("content", t("meta.description"));
    }

    document.querySelectorAll("[data-i18n]").forEach(function (el) {
      var val = t(el.getAttribute("data-i18n"));
      if (val) {
        el.textContent = val;
      }
    });

    document.querySelectorAll("[data-i18n-alt]").forEach(function (el) {
      var val = t(el.getAttribute("data-i18n-alt"));
      if (val) {
        el.setAttribute("alt", val);
      }
    });

    document.querySelectorAll("[data-i18n-placeholder]").forEach(function (el) {
      var val = t(el.getAttribute("data-i18n-placeholder"));
      if (val) {
        el.setAttribute("placeholder", val);
      }
    });

    document.querySelectorAll(".lang-btn").forEach(function (btn) {
      var active = btn.getAttribute("data-lang") === currentLang;
      btn.setAttribute("aria-pressed", active ? "true" : "false");
    });

    document.querySelectorAll(".footer-lang-btn").forEach(function (btn) {
      btn.classList.toggle("is-active", btn.getAttribute("data-lang") === currentLang);
    });

    renderPills("widgetPills", t("widgets"), "widget-chip");
    renderPills("settingsChips", t("settingsPanels"), "settings-chip");
    renderSpecRows("optionsTable", t("specs.options"));
    renderSpecRows("requirementsTable", t("specs.requirements"));
    renderSpecRows("layoutTable", t("specs.layout"));

    var filterInput = document.getElementById("keybindFilter");
    renderKeybinds(filterInput ? filterInput.value : "");
    renderFaq();
    updateWaterStyleUI(currentWaterStyle);
    updateLevelUI(currentLevel, false);
    updateVideoLabel();
  }

  function initImageFallbacks() {
    document.querySelectorAll("img[data-fallback]").forEach(function (img) {
      var applyFallback = function () {
        if (img.dataset.fallbackApplied === "1") {
          return;
        }
        img.dataset.fallbackApplied = "1";
        img.src = img.getAttribute("data-fallback");
      };
      img.addEventListener("error", applyFallback);
      if (img.complete && img.naturalWidth === 0) {
        applyFallback();
      }
    });
  }

  function initLocalNav() {
    var menu = document.getElementById("localnavMenu");
    var prevBtn = document.getElementById("localnavPrev");
    var nextBtn = document.getElementById("localnavNext");
    var links = Array.prototype.slice.call(document.querySelectorAll(".localnav-link"));

    function updateArrows() {
      if (!menu || !prevBtn || !nextBtn) {
        return;
      }
      var maxScroll = menu.scrollWidth - menu.clientWidth;
      prevBtn.classList.toggle("is-hidden", menu.scrollLeft <= 4);
      nextBtn.classList.toggle("is-hidden", maxScroll <= 4 || menu.scrollLeft >= maxScroll - 4);
    }

    function centerPill(link) {
      if (!menu || !link || menu.scrollWidth <= menu.clientWidth) {
        return;
      }
      var targetLeft = link.offsetLeft - (menu.clientWidth - link.offsetWidth) / 2;
      menu.scrollTo({ left: Math.max(0, targetLeft), behavior: "smooth" });
    }

    if (prevBtn && menu) {
      prevBtn.addEventListener("click", function () {
        menu.scrollBy({ left: -160, behavior: "smooth" });
      });
    }

    if (nextBtn && menu) {
      nextBtn.addEventListener("click", function () {
        menu.scrollBy({ left: 160, behavior: "smooth" });
      });
    }

    if (menu) {
      menu.addEventListener("scroll", updateArrows, { passive: true });
      window.addEventListener("resize", updateArrows, { passive: true });
      updateArrows();
    }

    links.forEach(function (link) {
      link.addEventListener("click", function () {
        links.forEach(function (l) {
          l.classList.remove("is-active");
        });
        link.classList.add("is-active");
        centerPill(link);
      });
    });

    if ("IntersectionObserver" in window && links.length) {
      var sectionMap = {};
      links.forEach(function (link) {
        var id = link.getAttribute("href").slice(1);
        var section = document.getElementById(id);
        if (section) {
          sectionMap[id] = { link: link, section: section };
        }
      });

      var observer = new IntersectionObserver(function (entries) {
        entries.forEach(function (entry) {
          if (entry.isIntersecting) {
            var id = entry.target.id;
            links.forEach(function (l) {
              l.classList.remove("is-active");
            });
            if (sectionMap[id]) {
              sectionMap[id].link.classList.add("is-active");
              centerPill(sectionMap[id].link);
            }
          }
        });
      }, { rootMargin: "-30% 0px -55% 0px", threshold: 0 });

      Object.keys(sectionMap).forEach(function (id) {
        observer.observe(sectionMap[id].section);
      });
    }
  }

  function initGallery() {
    var track = document.getElementById("galleryTrack");
    var dotsWrap = document.getElementById("galleryDots");
    var prevBtn = document.getElementById("galleryPrev");
    var nextBtn = document.getElementById("galleryNext");
    if (!track || !dotsWrap) {
      return;
    }

    var cards = Array.prototype.slice.call(track.querySelectorAll(".gallery-card"));
    var dots = [];

    cards.forEach(function (card, idx) {
      var dot = document.createElement("button");
      dot.type = "button";
      dot.className = "gallery-dot";
      dot.setAttribute("role", "tab");
      dot.setAttribute("aria-selected", idx === 0 ? "true" : "false");
      dot.setAttribute("aria-label", "Slide " + (idx + 1));
      dot.addEventListener("click", function () {
        scrollToCard(idx);
      });
      dotsWrap.appendChild(dot);
      dots.push(dot);
    });

    function getActiveIndex() {
      var trackRect = track.getBoundingClientRect();
      var closest = 0;
      var bestDist = Infinity;
      cards.forEach(function (card, idx) {
        var dist = Math.abs(card.getBoundingClientRect().left - trackRect.left);
        if (dist < bestDist) {
          bestDist = dist;
          closest = idx;
        }
      });
      return closest;
    }

    function setActiveDot(index) {
      dots.forEach(function (dot, i) {
        dot.setAttribute("aria-selected", i === index ? "true" : "false");
      });
    }

    function scrollToCard(index) {
      var clamped = Math.max(0, Math.min(cards.length - 1, index));
      var card = cards[clamped];
      if (!card) {
        return;
      }
      var pad = parseFloat(window.getComputedStyle(track).paddingLeft) || 0;
      track.scrollTo({ left: card.offsetLeft - pad, behavior: "smooth" });
      setActiveDot(clamped);
    }

    if (prevBtn) {
      prevBtn.addEventListener("click", function () {
        scrollToCard(getActiveIndex() - 1);
      });
    }
    if (nextBtn) {
      nextBtn.addEventListener("click", function () {
        scrollToCard(getActiveIndex() + 1);
      });
    }

    var scrollTimer = null;
    track.addEventListener("scroll", function () {
      if (scrollTimer) {
        window.clearTimeout(scrollTimer);
      }
      scrollTimer = window.setTimeout(function () {
        setActiveDot(getActiveIndex());
      }, 60);
    }, { passive: true });
  }

  function initWidgetWaterCanvas(card) {
    var canvas = document.getElementById("widgetWaterCanvas");
    if (!canvas || !card) {
      return { setActive: function () {} };
    }

    var reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    var simW = 128;
    var simH = 76;
    var simLen = simW * simH;
    var curH = new Float32Array(simLen);
    var prevH = new Float32Array(simLen);
    var nextH = new Float32Array(simLen);
    var heightBytes = new Uint8Array(simLen * 4);
    var active = false;
    var visible = true;
    var rafId = null;
    var startTime = performance.now();
    var tick = 0;

    function splat(nx, ny, radius, force) {
      var cx = nx * (simW - 1);
      var cy = ny * (simH - 1);
      var aspect = simW / simH;
      var rx = Math.max(2, Math.ceil((radius / aspect) * simW * 2.2));
      var ry = Math.max(2, Math.ceil(radius * simH * 2.2));
      var x0 = Math.max(1, Math.floor(cx - rx));
      var x1 = Math.min(simW - 2, Math.ceil(cx + rx));
      var y0 = Math.max(1, Math.floor(cy - ry));
      var y1 = Math.min(simH - 2, Math.ceil(cy + ry));
      var invR2 = 1 / Math.max(radius * radius, 0.0001);
      for (var y = y0; y <= y1; y += 1) {
        var dy = (y / (simH - 1)) - ny;
        for (var x = x0; x <= x1; x += 1) {
          var dx = ((x / (simW - 1)) - nx) * aspect;
          curH[y * simW + x] += force * Math.exp(-(dx * dx + dy * dy) * invR2);
        }
      }
    }

    function stepSim() {
      for (var y = 1; y < simH - 1; y += 1) {
        var row = y * simW;
        for (var x = 1; x < simW - 1; x += 1) {
          var idx = row + x;
          var c = curH[idx];
          var sum = curH[idx - 1] + curH[idx + 1] + curH[idx - simW] + curH[idx + simW];
          var n = (2.0 * c + 0.14 * (sum - 4.0 * c) - prevH[idx]) * 0.986;
          nextH[idx] = n > 1.1 ? 1.1 : (n < -1.1 ? -1.1 : n);
        }
      }
      var tmp = prevH;
      prevH = curH;
      curH = nextH;
      nextH = tmp;

      tick += 1;
      if (tick % 26 === 0) {
        splat(0.12 + Math.random() * 0.76, 0.2 + Math.random() * 0.68, 0.055, 0.16);
      }

      for (var i = 0; i < simLen; i += 1) {
        var v = Math.max(0, Math.min(255, Math.round((curH[i] * 0.5 + 0.5) * 255)));
        var o = i * 4;
        heightBytes[o] = v;
        heightBytes[o + 1] = v;
        heightBytes[o + 2] = v;
        heightBytes[o + 3] = 255;
      }
    }

    var bgCanvas = document.createElement("canvas");
    bgCanvas.width = 512;
    bgCanvas.height = 300;
    var bctx = bgCanvas.getContext("2d");
    var grad = bctx.createLinearGradient(0, 0, 512, 300);
    grad.addColorStop(0, "#041222");
    grad.addColorStop(0.42, "#0a3354");
    grad.addColorStop(0.78, "#0e5a78");
    grad.addColorStop(1, "#07253d");
    bctx.fillStyle = grad;
    bctx.fillRect(0, 0, 512, 300);
    var lights = [
      [110, 190, 150, "rgba(42, 198, 224, 0.42)"],
      [340, 210, 165, "rgba(56, 152, 240, 0.36)"],
      [250, 90, 130, "rgba(84, 226, 212, 0.28)"]
    ];
    lights.forEach(function (l) {
      var rg = bctx.createRadialGradient(l[0], l[1], 6, l[0], l[1], l[2]);
      rg.addColorStop(0, l[3]);
      rg.addColorStop(1, "rgba(0,0,0,0)");
      bctx.fillStyle = rg;
      bctx.fillRect(0, 0, 512, 300);
    });

    var gl = null;
    try {
      gl = canvas.getContext("webgl", { alpha: false, antialias: true });
    } catch (err) {
      gl = null;
    }

    var drawFrame = null;

    if (gl) {
      var vs = gl.createShader(gl.VERTEX_SHADER);
      gl.shaderSource(vs, [
        "attribute vec2 a_p;",
        "varying vec2 v_u;",
        "void main(){ v_u = a_p * 0.5 + 0.5; v_u.y = 1.0 - v_u.y; gl_Position = vec4(a_p,0.0,1.0); }"
      ].join("\n"));
      gl.compileShader(vs);

      var fs = gl.createShader(gl.FRAGMENT_SHADER);
      gl.shaderSource(fs, [
        "precision highp float;",
        "varying vec2 v_u;",
        "uniform sampler2D u_bg;",
        "uniform sampler2D u_h;",
        "uniform vec2 u_res;",
        "uniform vec2 u_tx;",
        "uniform float u_t;",
        "float sh(vec2 u){ return (texture2D(u_h, clamp(u,0.0,1.0)).r - 0.5) * 2.0; }",
        "float cnet(vec2 sp, float t){",
        "  vec2 p = sp * 0.011; vec2 i = p; float c = 0.0;",
        "  for(int n=0;n<3;n++){ float tt = t*0.38*(1.0-3.0/float(n+1)); i = p + vec2(cos(tt-i.x)+sin(tt+i.y), sin(tt-i.y)+cos(tt+i.x)); c += 1.0/length(vec2(p.x/(sin(i.x+tt)+0.0001), p.y/(cos(i.y+tt)+0.0001))); }",
        "  c = 1.15 - pow(c * 0.33, 1.35); return pow(clamp(abs(c), 0.0, 1.0), 7.0);",
        "}",
        "void main(){",
        "  vec2 uv = v_u;",
        "  float h = sh(uv);",
        "  float hl = sh(uv - vec2(u_tx.x, 0.0)); float hr = sh(uv + vec2(u_tx.x, 0.0));",
        "  float hu = sh(uv - vec2(0.0, u_tx.y)); float hd = sh(uv + vec2(0.0, u_tx.y));",
        "  vec2 g = vec2(hr - hl, hd - hu) * 0.5;",
        "  float lap = hl + hr + hu + hd - 4.0 * h;",
        "  vec2 sw = 0.018 * vec2(sin(uv.x*9.0 + u_t*0.9) + sin(uv.y*12.0 - u_t*0.75), cos(uv.y*8.0 - u_t*0.85) + cos(uv.x*11.0 + u_t*0.8));",
        "  vec2 off = -g * 1.6 - sw;",
        "  vec3 col = vec3(texture2D(u_bg, clamp(uv + off*0.9, 0.0, 1.0)).r, texture2D(u_bg, clamp(uv + off, 0.0, 1.0)).g, texture2D(u_bg, clamp(uv + off*1.12, 0.0, 1.0)).b);",
        "  vec3 N = normalize(vec3(-(g*3.2 + sw*8.0), 1.0));",
        "  vec3 L = normalize(vec3(0.3, -0.5, 0.8));",
        "  vec3 Rf = reflect(vec3(0.0, 0.0, -1.0), N);",
        "  float spec = pow(max(dot(Rf, L), 0.0), 72.0) * 0.45;",
        "  float net = cnet(uv * u_res, u_t);",
        "  float rings = pow(clamp(-lap * 26.0, 0.0, 1.0), 1.5);",
        "  col += vec3(0.36, 0.84, 0.92) * net * 0.22;",
        "  col += vec3(0.78, 0.94, 1.0) * (rings * 0.18 + spec);",
        "  gl_FragColor = vec4(col, 1.0);",
        "}"
      ].join("\n"));
      gl.compileShader(fs);

      var prog = gl.createProgram();
      gl.attachShader(prog, vs);
      gl.attachShader(prog, fs);
      gl.linkProgram(prog);

      if (gl.getProgramParameter(prog, gl.LINK_STATUS)) {
        gl.useProgram(prog);
        var vb = gl.createBuffer();
        gl.bindBuffer(gl.ARRAY_BUFFER, vb);
        gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, -1, 1, 1, -1, 1, 1]), gl.STATIC_DRAW);
        var ap = gl.getAttribLocation(prog, "a_p");
        gl.enableVertexAttribArray(ap);
        gl.vertexAttribPointer(ap, 2, gl.FLOAT, false, 0, 0);

        var bgTex = gl.createTexture();
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, bgTex);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, bgCanvas);

        var hTex = gl.createTexture();
        gl.activeTexture(gl.TEXTURE1);
        gl.bindTexture(gl.TEXTURE_2D, hTex);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, simW, simH, 0, gl.RGBA, gl.UNSIGNED_BYTE, heightBytes);

        gl.uniform1i(gl.getUniformLocation(prog, "u_bg"), 0);
        gl.uniform1i(gl.getUniformLocation(prog, "u_h"), 1);
        var uRes = gl.getUniformLocation(prog, "u_res");
        var uTx = gl.getUniformLocation(prog, "u_tx");
        var uT = gl.getUniformLocation(prog, "u_t");

        drawFrame = function (tSec) {
          var rect = card.getBoundingClientRect();
          var dpr = Math.min(window.devicePixelRatio || 1, 2);
          var cw = Math.max(240, Math.round(rect.width * dpr));
          var ch = Math.max(180, Math.round(rect.height * dpr));
          if (canvas.width !== cw || canvas.height !== ch) {
            canvas.width = cw;
            canvas.height = ch;
            gl.viewport(0, 0, cw, ch);
          }
          gl.activeTexture(gl.TEXTURE1);
          gl.bindTexture(gl.TEXTURE_2D, hTex);
          gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, simW, simH, gl.RGBA, gl.UNSIGNED_BYTE, heightBytes);
          gl.uniform2f(uRes, cw, ch);
          gl.uniform2f(uTx, 1 / simW, 1 / simH);
          gl.uniform1f(uT, tSec);
          gl.drawArrays(gl.TRIANGLES, 0, 6);
        };
      }
    }

    if (!drawFrame) {
      var ctx = canvas.getContext("2d");
      if (!ctx) {
        return { setActive: function () {} };
      }
      var rw = 260;
      var rh = 156;
      var off = document.createElement("canvas");
      off.width = rw;
      off.height = rh;
      var octx = off.getContext("2d");
      octx.drawImage(bgCanvas, 0, 0, rw, rh);
      var src = octx.getImageData(0, 0, rw, rh).data;
      var out = octx.createImageData(rw, rh);
      var dst = out.data;

      drawFrame = function (tSec) {
        for (var y = 0; y < rh; y += 1) {
          var sy = Math.min(simH - 2, Math.max(1, Math.floor((y / rh) * simH)));
          for (var x = 0; x < rw; x += 1) {
            var sx = Math.min(simW - 2, Math.max(1, Math.floor((x / rw) * simW)));
            var sidx = sy * simW + sx;
            var gx = (curH[sidx + 1] - curH[sidx - 1]) * 18 + Math.sin(y * 0.09 + tSec * 1.3) * 2.2;
            var gy = (curH[sidx + simW] - curH[sidx - simW]) * 18 + Math.cos(x * 0.08 - tSec * 1.1) * 2.2;
            var nx = Math.min(rw - 1, Math.max(0, Math.round(x + gx)));
            var ny = Math.min(rh - 1, Math.max(0, Math.round(y + gy)));
            var si = (ny * rw + nx) * 4;
            var di = (y * rw + x) * 4;
            var caustic = Math.pow(0.5 + 0.5 * Math.sin(x * 0.08 + Math.cos(y * 0.07 + tSec) * 2.0 + tSec * 0.8), 6) * 34;
            var spec = Math.max(0, (gx * -0.5 + gy * -0.8) * 5.5);
            dst[di] = Math.min(255, src[si] + spec * 0.7 + caustic * 0.45);
            dst[di + 1] = Math.min(255, src[si + 1] + spec + caustic * 0.9);
            dst[di + 2] = Math.min(255, src[si + 2] + spec + caustic);
            dst[di + 3] = 255;
          }
        }
        octx.putImageData(out, 0, 0);
        var rect = card.getBoundingClientRect();
        var cw = Math.max(240, Math.round(rect.width));
        var ch = Math.max(180, Math.round(rect.height));
        if (canvas.width !== cw || canvas.height !== ch) {
          canvas.width = cw;
          canvas.height = ch;
        }
        ctx.imageSmoothingEnabled = true;
        ctx.drawImage(off, 0, 0, cw, ch);
      };
    }

    function loop(now) {
      if (!active || !visible) {
        rafId = null;
        return;
      }
      var tSec = (now - startTime) * 0.001;
      stepSim();
      drawFrame(tSec);
      if (!reduced) {
        rafId = window.requestAnimationFrame(loop);
      } else {
        rafId = null;
      }
    }

    function ensureRunning() {
      if (active && visible && rafId === null) {
        rafId = window.requestAnimationFrame(loop);
      }
    }

    card.addEventListener("pointermove", function (ev) {
      if (!active) {
        return;
      }
      var rect = card.getBoundingClientRect();
      var nx = Math.max(0.02, Math.min(0.98, (ev.clientX - rect.left) / rect.width));
      var ny = Math.max(0.02, Math.min(0.98, (ev.clientY - rect.top) / rect.height));
      splat(nx, ny, 0.05, 0.24);
    }, { passive: true });

    card.addEventListener("pointerdown", function (ev) {
      if (!active) {
        return;
      }
      var rect = card.getBoundingClientRect();
      var nx = Math.max(0.02, Math.min(0.98, (ev.clientX - rect.left) / rect.width));
      var ny = Math.max(0.02, Math.min(0.98, (ev.clientY - rect.top) / rect.height));
      splat(nx, ny, 0.08, 0.45);
    }, { passive: true });

    if ("IntersectionObserver" in window) {
      var obs = new IntersectionObserver(function (entries) {
        visible = entries[0].isIntersecting;
        ensureRunning();
      }, { threshold: 0.02 });
      obs.observe(card);
    }

    return {
      setActive: function (isOn) {
        active = Boolean(isOn);
        if (active) {
          splat(0.35, 0.62, 0.08, 0.32);
          splat(0.68, 0.56, 0.07, 0.28);
          ensureRunning();
        }
      }
    };
  }

  function initWidgetThemePreview() {
    var card = document.getElementById("widgetCard");
    if (!card) {
      return;
    }
    var waterCtrl = initWidgetWaterCanvas(card);
    card.querySelectorAll(".seg-mini").forEach(function (btn) {
      btn.addEventListener("click", function () {
        var mode = btn.getAttribute("data-wtheme");
        card.setAttribute("data-widget-theme", mode);
        waterCtrl.setActive(mode === "water");
        card.querySelectorAll(".seg-mini").forEach(function (b) {
          b.classList.toggle("active", b === btn);
        });
      });
    });
  }

  function initPoseidonVideo() {
    var video = document.getElementById("poseidonVideo");
    var btn = document.getElementById("videoPlayBtn");
    if (!video || !btn) {
      return;
    }

    function togglePlay() {
      if (video.paused || video.ended) {
        var p = video.play();
        if (p && typeof p.catch === "function") {
          p.catch(function () {
            updateVideoLabel();
          });
        }
      } else {
        video.pause();
      }
    }

    btn.addEventListener("click", togglePlay);
    video.addEventListener("click", togglePlay);
    video.addEventListener("play", updateVideoLabel);
    video.addEventListener("pause", updateVideoLabel);
    video.addEventListener("ended", updateVideoLabel);
  }

  function buildProceduralDesktopScene(w, h) {
    var scene = document.createElement("canvas");
    scene.width = w;
    scene.height = h;
    var sctx = scene.getContext("2d");

    var sky = sctx.createLinearGradient(0, 0, w, h);
    sky.addColorStop(0, "#0b1a36");
    sky.addColorStop(0.35, "#153d6e");
    sky.addColorStop(0.68, "#1e6e8c");
    sky.addColorStop(1, "#0d2038");
    sctx.fillStyle = sky;
    sctx.fillRect(0, 0, w, h);

    var orbs = [
      [w * 0.2, h * 0.26, w * 0.28, "rgba(76, 217, 255, 0.55)"],
      [w * 0.78, h * 0.28, w * 0.26, "rgba(130, 120, 255, 0.52)"],
      [w * 0.52, h * 0.52, w * 0.25, "rgba(255, 132, 185, 0.42)"],
      [w * 0.34, h * 0.72, w * 0.24, "rgba(50, 232, 200, 0.48)"],
      [w * 0.74, h * 0.72, w * 0.22, "rgba(255, 198, 92, 0.38)"]
    ];
    orbs.forEach(function (o) {
      var g = sctx.createRadialGradient(o[0], o[1], 4, o[0], o[1], o[2]);
      g.addColorStop(0, o[3]);
      g.addColorStop(1, "rgba(0,0,0,0)");
      sctx.fillStyle = g;
      sctx.fillRect(0, 0, w, h);
    });

    sctx.fillStyle = "rgba(255, 255, 255, 0.78)";
    for (var s = 0; s < 55; s += 1) {
      var sx = ((s * 173.7) % w);
      var sy = ((s * 89.3) % (h * 0.55));
      var sr = (s % 3) * 0.55 + 0.7;
      sctx.beginPath();
      sctx.arc(sx, sy, sr, 0, Math.PI * 2);
      sctx.fill();
    }

    var m1 = sctx.createLinearGradient(0, h * 0.38, 0, h);
    m1.addColorStop(0, "#4ea8de");
    m1.addColorStop(0.35, "#193556");
    m1.addColorStop(1, "#081220");
    sctx.fillStyle = m1;
    sctx.beginPath();
    sctx.moveTo(0, h);
    sctx.lineTo(0, h * 0.68);
    sctx.lineTo(w * 0.19, h * 0.46);
    sctx.lineTo(w * 0.36, h * 0.6);
    sctx.lineTo(w * 0.54, h * 0.34);
    sctx.lineTo(w * 0.72, h * 0.56);
    sctx.lineTo(w * 0.88, h * 0.42);
    sctx.lineTo(w, h * 0.58);
    sctx.lineTo(w, h);
    sctx.closePath();
    sctx.fill();

    sctx.fillStyle = "rgba(225, 245, 255, 0.5)";
    sctx.beginPath();
    sctx.moveTo(w * 0.54, h * 0.34);
    sctx.lineTo(w * 0.48, h * 0.45);
    sctx.lineTo(w * 0.53, h * 0.43);
    sctx.lineTo(w * 0.59, h * 0.46);
    sctx.closePath();
    sctx.fill();

    var tiles = [
      [w * 0.14, h * 0.18, 52, "#34d399", "#059669"],
      [w * 0.25, h * 0.22, 46, "#fbbf24", "#ea580c"],
      [w * 0.78, h * 0.19, 54, "#60a5fa", "#4f46e5"],
      [w * 0.84, h * 0.38, 44, "#f472b6", "#db2777"]
    ];
    tiles.forEach(function (tile) {
      var tg = sctx.createLinearGradient(tile[0], tile[1], tile[0] + tile[2], tile[1] + tile[2]);
      tg.addColorStop(0, tile[3]);
      tg.addColorStop(1, tile[4]);
      sctx.fillStyle = tg;
      sctx.beginPath();
      if (sctx.roundRect) {
        sctx.roundRect(tile[0], tile[1], tile[2], tile[2], 13);
      } else {
        sctx.rect(tile[0], tile[1], tile[2], tile[2]);
      }
      sctx.fill();
    });

    sctx.strokeStyle = "rgba(255, 255, 255, 0.22)";
    sctx.lineWidth = 1.5;
    for (var row = 0; row < 5; row += 1) {
      var gy = h * (0.2 + row * 0.15);
      sctx.beginPath();
      sctx.moveTo(w * 0.08, gy);
      sctx.lineTo(w * 0.92, gy);
      sctx.stroke();
    }

    sctx.fillStyle = "rgba(255, 255, 255, 0.88)";
    sctx.font = "600 44px -apple-system, BlinkMacSystemFont, sans-serif";
    sctx.fillText("19°", w * 0.22, h * 0.43);
    sctx.font = "500 18px -apple-system, BlinkMacSystemFont, sans-serif";
    sctx.fillStyle = "rgba(220, 244, 255, 0.82)";
    sctx.fillText("Tahoe · Liquid Glass", w * 0.22, h * 0.49);

    sctx.fillStyle = "rgba(255, 255, 255, 0.92)";
    sctx.font = "700 48px -apple-system, BlinkMacSystemFont, sans-serif";
    sctx.fillText("22", w * 0.61, h * 0.46);
    sctx.font = "600 14px -apple-system, BlinkMacSystemFont, sans-serif";
    sctx.fillStyle = "rgba(130, 228, 255, 0.9)";
    sctx.fillText("POSEIDON", w * 0.61, h * 0.36);

    var blur = document.createElement("canvas");
    blur.width = w;
    blur.height = h;
    var bctx = blur.getContext("2d");
    bctx.filter = "blur(10px) saturate(135%)";
    bctx.drawImage(scene, 0, 0);
    bctx.filter = "none";

    return { scene: scene, blur: blur };
  }

  function initWaterCanvas() {
    var canvas = document.getElementById("waterCanvas");
    var box = document.getElementById("waterPlayground");
    var badge = document.getElementById("waterEngineBadge");
    if (!canvas || !box) {
      return;
    }

    var reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    var simW = 160;
    var simH = 92;
    var simLen = simW * simH;
    var curH = new Float32Array(simLen);
    var prevH = new Float32Array(simLen);
    var nextH = new Float32Array(simLen);
    var heightBytes = new Uint8Array(simLen * 4);
    var visible = true;
    var rafId = null;
    var startTime = performance.now();
    var frameCount = 0;

    function splat(nx, ny, radius, force) {
      var cx = nx * (simW - 1);
      var cy = ny * (simH - 1);
      var aspect = simW / simH;
      var rx = Math.max(2, Math.ceil((radius / aspect) * simW * 2.4));
      var ry = Math.max(2, Math.ceil(radius * simH * 2.4));
      var x0 = Math.max(1, Math.floor(cx - rx));
      var x1 = Math.min(simW - 2, Math.ceil(cx + rx));
      var y0 = Math.max(1, Math.floor(cy - ry));
      var y1 = Math.min(simH - 2, Math.ceil(cy + ry));
      var invR2 = 1 / Math.max(radius * radius, 0.0001);
      for (var y = y0; y <= y1; y += 1) {
        var dy = (y / (simH - 1)) - ny;
        for (var x = x0; x <= x1; x += 1) {
          var dx = ((x / (simW - 1)) - nx) * aspect;
          var dist2 = dx * dx + dy * dy;
          curH[y * simW + x] += force * Math.exp(-dist2 * invR2);
        }
      }
    }

    function stepSimulation(tSec) {
      var damping = 0.985;
      var flowY = currentWaterStyle === "cascade" ? 0.42 : 0;

      for (var y = 1; y < simH - 1; y += 1) {
        var sy = flowY > 0 ? Math.max(1, Math.min(simH - 2, Math.round(y - flowY))) : y;
        var row = y * simW;
        var srow = sy * simW;
        for (var x = 1; x < simW - 1; x += 1) {
          var idx = srow + x;
          var c = curH[idx];
          var sum = curH[idx - 1] + curH[idx + 1] + curH[idx - simW] + curH[idx + simW];
          var n = (2.0 * c + 0.14 * (sum - 4.0 * c) - prevH[idx]) * damping;
          if (n > 1.2) {
            n = 1.2;
          } else if (n < -1.2) {
            n = -1.2;
          }
          nextH[row + x] = n;
        }
      }

      var tmp = prevH;
      prevH = curH;
      curH = nextH;
      nextH = tmp;

      frameCount += 1;
      if (currentWaterStyle === "rain" && frameCount % 5 === 0) {
        splat(0.08 + Math.random() * 0.84, 0.08 + Math.random() * 0.84, 0.036 + Math.random() * 0.02, 0.24 + Math.random() * 0.18);
      } else if (currentWaterStyle === "cascade" && frameCount % 7 === 0) {
        splat(0.1 + Math.random() * 0.8, 0.08, 0.045, 0.22);
      } else if (currentWaterStyle === "whirlpool" && frameCount % 6 === 0) {
        var ang = tSec * 1.65;
        splat(0.5 + Math.cos(ang) * 0.2, 0.44 + Math.sin(ang) * 0.2, 0.048, 0.16);
      } else if (currentWaterStyle === "lagoon" && frameCount % 22 === 0) {
        splat(0.12 + Math.random() * 0.76, 0.14 + Math.random() * 0.72, 0.07, 0.18);
      }

      for (var i = 0; i < simLen; i += 1) {
        var v = Math.max(0, Math.min(255, Math.round((curH[i] * 0.5 + 0.5) * 255)));
        var o = i * 4;
        heightBytes[o] = v;
        heightBytes[o + 1] = v;
        heightBytes[o + 2] = v;
        heightBytes[o + 3] = 255;
      }
    }

    var textures = buildProceduralDesktopScene(768, 448);
    var gl = null;
    try {
      gl = canvas.getContext("webgl", { alpha: false, antialias: true, preserveDrawingBuffer: false });
    } catch (err) {
      gl = null;
    }

    var renderFrame = null;

    if (gl) {
      var vsSrc = [
        "attribute vec2 a_pos;",
        "varying vec2 v_uv;",
        "void main() {",
        "  v_uv = a_pos * 0.5 + 0.5;",
        "  v_uv.y = 1.0 - v_uv.y;",
        "  gl_Position = vec4(a_pos, 0.0, 1.0);",
        "}"
      ].join("\n");

      var fsSrc = [
        "precision highp float;",
        "varying vec2 v_uv;",
        "uniform sampler2D u_scene;",
        "uniform sampler2D u_blur;",
        "uniform sampler2D u_height;",
        "uniform vec2 u_res;",
        "uniform vec2 u_simTexel;",
        "uniform float u_time;",
        "uniform float u_swell;",
        "uniform float u_caustic;",
        "uniform float u_tint;",
        "uniform float u_streak;",
        "uniform float u_fall;",
        "uniform float u_vortex;",
        "uniform float u_spin;",
        "float rrDistance(vec2 p, vec2 hs, float r) {",
        "  vec2 q = abs(p) - hs + r;",
        "  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;",
        "}",
        "vec2 rrNormal(vec2 p, vec2 hs, float r) {",
        "  vec2 q = abs(p) - hs + r;",
        "  vec2 qc = max(q, 0.0);",
        "  float ql = length(qc);",
        "  vec2 n = ql > 0.001 ? qc / ql : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));",
        "  return n * sign(p + 0.0001);",
        "}",
        "vec2 rot2(vec2 d, float a) {",
        "  float c = cos(a); float s = sin(a);",
        "  return vec2(c * d.x - s * d.y, s * d.x + c * d.y);",
        "}",
        "float hash21(vec2 p) {",
        "  p = fract(p * vec2(123.34, 456.21));",
        "  p += dot(p, p + 45.32);",
        "  return fract(p.x * p.y);",
        "}",
        "float vn(vec2 x) {",
        "  vec2 i = floor(x); vec2 f = fract(x);",
        "  f = f * f * (3.0 - 2.0 * f);",
        "  float a = hash21(i);",
        "  float b = hash21(i + vec2(1.0, 0.0));",
        "  float c = hash21(i + vec2(0.0, 1.0));",
        "  float d = hash21(i + vec2(1.0, 1.0));",
        "  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);",
        "}",
        "float curtain(vec2 sp, float t) {",
        "  float a = vn(vec2(sp.x * 0.11, sp.y * 0.012 - t * 1.0));",
        "  float b = vn(vec2(sp.x * 0.23 + 7.0, sp.y * 0.018 - t * 1.5));",
        "  float c = vn(vec2(sp.x * 0.47 + 3.0, sp.y * 0.03 - t * 2.2));",
        "  return a * 0.5 + b * 0.32 + c * 0.18;",
        "}",
        "float causticNet(vec2 sp, float t) {",
        "  vec2 p = sp * 0.012;",
        "  vec2 i = p;",
        "  float c = 0.0;",
        "  for (int n = 0; n < 4; n++) {",
        "    float tt = t * 0.45 * (1.0 - 3.5 / float(n + 1));",
        "    i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));",
        "    c += 1.0 / length(vec2(p.x / (sin(i.x + tt) + 0.0001), p.y / (cos(i.y + tt) + 0.0001)));",
        "  }",
        "  c = 1.17 - pow(c * 0.25, 1.4);",
        "  return pow(clamp(abs(c), 0.0, 1.0), 8.0);",
        "}",
        "float sampleH(vec2 u) {",
        "  return (texture2D(u_height, clamp(u, 0.0, 1.0)).r - 0.5) * 2.0;",
        "}",
        "vec3 sceneAt(vec2 u) {",
        "  vec2 c = clamp(u, 0.0, 1.0);",
        "  return mix(texture2D(u_blur, c).rgb, texture2D(u_scene, c).rgb, 0.55);",
        "}",
        "vec3 dispersed(vec2 u, vec2 off) {",
        "  return vec3(sceneAt(u + off * 0.90).r, sceneAt(u + off).g, sceneAt(u + off * 1.12).b);",
        "}",
        "void main() {",
        "  vec2 uv = v_uv;",
        "  vec3 bg = texture2D(u_scene, uv).rgb;",
        "  vec2 paneCenter = vec2(0.5, 0.44);",
        "  vec2 paneSize = u_res * vec2(0.76, 0.64);",
        "  vec2 halfSize = paneSize * 0.5;",
        "  vec2 pos = (uv - paneCenter) * u_res;",
        "  float d = rrDistance(pos, halfSize, 26.0);",
        "  float mask = 1.0 - smoothstep(-1.2, 1.2, d);",
        "  float shadow = smoothstep(26.0, -4.0, d) * 0.34;",
        "  vec3 outCol = bg * (1.0 - shadow * (1.0 - mask));",
        "  if (mask <= 0.001) { gl_FragColor = vec4(outCol, 1.0); return; }",
        "  float aspect = u_res.x / max(u_res.y, 1.0);",
        "  vec2 px = 1.0 / u_res;",
        "  vec2 sp = uv * u_res;",
        "  vec2 outN = rrNormal(pos, halfSize, 26.0);",
        "  float h = sampleH(uv);",
        "  float hl = sampleH(uv - vec2(u_simTexel.x, 0.0));",
        "  float hr = sampleH(uv + vec2(u_simTexel.x, 0.0));",
        "  float hu = sampleH(uv - vec2(0.0, u_simTexel.y));",
        "  float hd = sampleH(uv + vec2(0.0, u_simTexel.y));",
        "  vec2 g = vec2(hr - hl, hd - hu) * 0.5;",
        "  float lap = hl + hr + hu + hd - 4.0 * h;",
        "  vec2 p = (uv - 0.5) * vec2(aspect, 1.0);",
        "  vec2 sw = u_swell * vec2(",
        "    sin(p.x * 7.0 + u_time * 0.9) * 0.5 + sin(p.y * 11.0 - u_time * 1.1 + p.x * 3.0) * 0.4,",
        "    cos(p.y * 6.0 - u_time * 0.85) * 0.5 + cos(p.x * 12.0 + u_time * 1.15) * 0.35);",
        "  vec2 gg = g * 3.6 + sw * 0.035;",
        "  float fall = u_time * u_fall;",
        "  float foam = 0.0; float glint = 0.0; float shade = 1.0;",
        "  vec2 extra = vec2(0.0);",
        "  if (u_streak > 0.0) {",
        "    float fy = clamp((pos.y + halfSize.y) / paneSize.y, 0.0, 1.0);",
        "    float lip = smoothstep(0.0, 0.16, fy);",
        "    float tl = fall * mix(0.45, 1.0, lip);",
        "    float c0 = curtain(sp, tl);",
        "    float cx = curtain(sp + vec2(1.6, 0.0), tl) - curtain(sp - vec2(1.6, 0.0), tl);",
        "    float cy = curtain(sp + vec2(0.0, 6.4), tl) - curtain(sp - vec2(0.0, 6.4), tl);",
        "    float env = smoothstep(0.1, 0.38, fy) * (1.0 - 0.45 * smoothstep(0.72, 1.0, fy));",
        "    extra += vec2(cx * mix(16.0, 9.0, lip), cy * 3.0) * px;",
        "    shade = 0.92 + 0.14 * c0;",
        "    float strandA = smoothstep(0.68 - 0.2 * env, 0.88 - 0.1 * env, c0);",
        "    float strandB = smoothstep(0.55, 0.85, vn(vec2(sp.x * 0.36 + 21.0, sp.y * 0.02 - tl * 3.1)) * 0.7 + vn(vec2(sp.x * 0.8, sp.y * 0.05 - tl * 4.0)) * 0.3);",
        "    foam = (strandA * 0.8 + strandB * 0.45) * env;",
        "    glint = max(cx, 0.0) * 9.0 * (0.3 + env);",
        "    float mist = smoothstep(0.68, 1.0, fy);",
        "    float cloud = vn(vec2(sp.x * 0.035, sp.y * 0.035 + fall * 0.5)) * 0.55 + vn(vec2(sp.x * 0.09 + 5.0, sp.y * 0.08 + fall * 0.9)) * 0.45;",
        "    foam = max(foam, mist * smoothstep(0.3, 0.8, cloud) * 0.75);",
        "  }",
        "  float edge = smoothstep(-28.0, 0.0, d);",
        "  vec2 bevelOff = -outN * edge * 12.0 * px;",
        "  float funnel = 0.0; float arms = 0.0; float eyeRim = 0.0;",
        "  vec2 off = -gg * 0.5 * vec2(1.0 / aspect, 1.0) + bevelOff + extra;",
        "  vec3 refracted;",
        "  if (u_vortex > 0.0) {",
        "    vec2 cp = sp - paneCenter * u_res;",
        "    float R = min(paneSize.x, paneSize.y) * 0.55;",
        "    float r = length(cp);",
        "    float rn = r / max(R, 1.0);",
        "    float fade = smoothstep(1.0, 0.65, rn);",
        "    float rate = u_spin * 1.3 / (0.12 + pow(rn, 1.4));",
        "    float period = 5.0;",
        "    float ph0 = fract(u_time / period);",
        "    float ph1 = fract(u_time / period + 0.5);",
        "    float w0 = 1.0 - abs(2.0 * ph0 - 1.0);",
        "    vec2 q0 = rot2(cp, -rate * ph0 * period);",
        "    vec2 q1 = rot2(cp, -rate * ph1 * period);",
        "    vec3 c0 = dispersed(uv + (q0 - cp) * px, off);",
        "    vec3 c1 = dispersed(uv + (q1 - cp) * px, off);",
        "    refracted = mix(c1, c0, w0);",
        "    float th0 = atan(q0.y, q0.x); float th1 = atan(q1.y, q1.x);",
        "    float lr = log(rn + 0.04);",
        "    float a0 = 0.5 + 0.5 * sin(5.0 * th0 - lr * 5.0 + 1.5 * sin(3.0 * th0 - lr * 2.5));",
        "    float a1 = 0.5 + 0.5 * sin(5.0 * th1 - lr * 5.0 + 1.5 * sin(3.0 * th1 - lr * 2.5));",
        "    float aa = mix(a1, a0, w0);",
        "    arms = fade * pow(aa, 3.2) * 0.65 * smoothstep(0.08, 0.3, rn);",
        "    funnel = exp(-pow(rn / 0.42, 2.0));",
        "    eyeRim = exp(-pow((rn - 0.17) / 0.05, 2.0)) * fade;",
        "    vec2 radial = r > 0.5 ? cp / r : vec2(0.0);",
        "    gg += radial * (rn * exp(-pow(rn / 0.6, 2.0))) * 0.65 * fade;",
        "  } else {",
        "    refracted = dispersed(uv, off);",
        "  }",
        "  vec3 col = refracted * shade;",
        "  col = mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, 1.06);",
        "  if (u_tint > 1.5) col = col * vec3(0.58, 0.88, 0.96) + vec3(0.0, 0.015, 0.025);",
        "  col *= 1.0 - 0.46 * funnel * u_vortex;",
        "  vec3 N = normalize(vec3(-gg, 1.0));",
        "  vec3 L = normalize(vec3(0.35, -0.5, 0.8));",
        "  vec3 Rf = reflect(vec3(0.0, 0.0, -1.0), N);",
        "  vec3 sky = mix(vec3(0.74, 0.8, 0.88), vec3(0.92, 0.95, 0.98), 0.5 + 0.5 * Rf.y);",
        "  float F = 0.02 + 0.98 * pow(1.0 - clamp(N.z, 0.0, 1.0), 3.4);",
        "  float spec = pow(max(dot(Rf, L), 0.0), 96.0) * 0.52 + pow(max(dot(Rf, L), 0.0), 18.0) * 0.05;",
        "  col = mix(col, sky, clamp(F * 1.7, 0.0, 0.14));",
        "  col += vec3(0.96, 0.97, 1.0) * spec;",
        "  float slope = clamp(dot(g, vec2(-0.55, -0.83)) * 12.0, -1.0, 1.0);",
        "  col = col * (1.0 + 0.16 * slope) + vec3(0.06) * max(slope, 0.0);",
        "  float rings = pow(clamp(-lap * 30.0, 0.0, 1.0), 1.6);",
        "  col += vec3(0.86, 0.94, 1.0) * rings * 0.16 * clamp(u_caustic, 0.25, 1.15);",
        "  col = mix(col, vec3(0.93, 0.97, 1.0), clamp(foam, 0.0, 1.0) * 0.45 * u_streak);",
        "  col += vec3(0.95) * glint * 0.06 * u_streak;",
        "  col = mix(col, vec3(0.9, 0.95, 1.0), clamp(arms, 0.0, 1.0) * 0.34 * u_vortex);",
        "  col += vec3(0.92, 0.96, 1.0) * eyeRim * 0.18 * u_vortex;",
        "  if (u_tint > 1.5) {",
        "    float net = causticNet(sp, u_time);",
        "    float df = 0.55 + 0.45 * sin(sp.y * 0.008 - u_time * 0.3);",
        "    col += vec3(0.42, 0.88, 0.86) * net * 0.24 * df;",
        "  }",
        "  float inside = max(-d, 0.0);",
        "  float rim = 1.45 * exp(-inside * 0.17);",
        "  float wTop = 0.55 + 0.45 * clamp(-outN.y * 0.5 + 0.5, 0.0, 1.0);",
        "  col = mix(col, vec3(0.88, 0.93, 1.0), clamp(rim * 0.26 * wTop, 0.0, 0.58));",
        "  gl_FragColor = vec4(mix(outCol, col, mask), 1.0);",
        "}"
      ].join("\n");

      function compile(type, src) {
        var sh = gl.createShader(type);
        gl.shaderSource(sh, src);
        gl.compileShader(sh);
        if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) {
          return null;
        }
        return sh;
      }

      var vs = compile(gl.VERTEX_SHADER, vsSrc);
      var fs = compile(gl.FRAGMENT_SHADER, fsSrc);
      var prog = null;
      if (vs && fs) {
        prog = gl.createProgram();
        gl.attachShader(prog, vs);
        gl.attachShader(prog, fs);
        gl.linkProgram(prog);
        if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) {
          prog = null;
        }
      }

      if (prog) {
        if (badge) {
          badge.textContent = "WaterSim · WebGL GLSL";
        }
        gl.useProgram(prog);
        var buf = gl.createBuffer();
        gl.bindBuffer(gl.ARRAY_BUFFER, buf);
        gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, -1, 1, 1, -1, 1, 1]), gl.STATIC_DRAW);
        var aPos = gl.getAttribLocation(prog, "a_pos");
        gl.enableVertexAttribArray(aPos);
        gl.vertexAttribPointer(aPos, 2, gl.FLOAT, false, 0, 0);

        function createTex(unit, source, isRaw) {
          var tex = gl.createTexture();
          gl.activeTexture(gl.TEXTURE0 + unit);
          gl.bindTexture(gl.TEXTURE_2D, tex);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
          if (isRaw) {
            gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, simW, simH, 0, gl.RGBA, gl.UNSIGNED_BYTE, source);
          } else {
            gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, source);
          }
          return tex;
        }

        createTex(0, textures.scene, false);
        createTex(1, textures.blur, false);
        var hTex = createTex(2, heightBytes, true);

        gl.uniform1i(gl.getUniformLocation(prog, "u_scene"), 0);
        gl.uniform1i(gl.getUniformLocation(prog, "u_blur"), 1);
        gl.uniform1i(gl.getUniformLocation(prog, "u_height"), 2);

        var locs = {
          res: gl.getUniformLocation(prog, "u_res"),
          simTexel: gl.getUniformLocation(prog, "u_simTexel"),
          time: gl.getUniformLocation(prog, "u_time"),
          swell: gl.getUniformLocation(prog, "u_swell"),
          caustic: gl.getUniformLocation(prog, "u_caustic"),
          tint: gl.getUniformLocation(prog, "u_tint"),
          streak: gl.getUniformLocation(prog, "u_streak"),
          fall: gl.getUniformLocation(prog, "u_fall"),
          vortex: gl.getUniformLocation(prog, "u_vortex"),
          spin: gl.getUniformLocation(prog, "u_spin")
        };

        renderFrame = function (tSec) {
          var rect = box.getBoundingClientRect();
          var dpr = Math.min(window.devicePixelRatio || 1, 2);
          var cw = Math.max(300, Math.round(rect.width * dpr));
          var ch = Math.max(220, Math.round(rect.height * dpr));
          if (canvas.width !== cw || canvas.height !== ch) {
            canvas.width = cw;
            canvas.height = ch;
            gl.viewport(0, 0, cw, ch);
          }

          var cfg = WATER_STYLES[currentWaterStyle] || WATER_STYLES.calm;
          gl.activeTexture(gl.TEXTURE2);
          gl.bindTexture(gl.TEXTURE_2D, hTex);
          gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, simW, simH, gl.RGBA, gl.UNSIGNED_BYTE, heightBytes);

          gl.uniform2f(locs.res, cw, ch);
          gl.uniform2f(locs.simTexel, 1 / simW, 1 / simH);
          gl.uniform1f(locs.time, tSec);
          gl.uniform1f(locs.swell, currentWaterStyle === "calm" ? 0 : parseFloat(cfg.swell));
          gl.uniform1f(locs.caustic, parseFloat(cfg.causticGain));
          gl.uniform1f(locs.tint, parseFloat(cfg.tintMode));
          gl.uniform1f(locs.streak, parseFloat(cfg.streak));
          gl.uniform1f(locs.fall, parseFloat(cfg.fallSpeed));
          gl.uniform1f(locs.vortex, parseFloat(cfg.vortexAmount));
          gl.uniform1f(locs.spin, parseFloat(cfg.spin));

          gl.drawArrays(gl.TRIANGLES, 0, 6);
        };
      }
    }

    if (!renderFrame) {
      var ctx2d = canvas.getContext("2d");
      if (!ctx2d) {
        return;
      }
      if (badge) {
        badge.textContent = "WaterSim · Refraction 2D";
      }
      var rw = 440;
      var rh = 256;
      var off = document.createElement("canvas");
      off.width = rw;
      off.height = rh;
      var octx = off.getContext("2d");
      octx.drawImage(textures.scene, 0, 0, rw, rh);
      var srcData = octx.getImageData(0, 0, rw, rh).data;
      var outImg = octx.createImageData(rw, rh);
      var dst = outImg.data;

      renderFrame = function (tSec) {
        var cfg = WATER_STYLES[currentWaterStyle] || WATER_STYLES.calm;
        var swell = currentWaterStyle === "calm" ? 0 : parseFloat(cfg.swell);
        var tintLagoon = parseFloat(cfg.tintMode) > 1.5;
        var isCascade = parseFloat(cfg.streak) > 0;
        var isVortex = parseFloat(cfg.vortexAmount) > 0;

        var cx = rw * 0.5;
        var cy = rh * 0.44;
        var hx = rw * 0.38;
        var hy = rh * 0.32;
        var rad = 20;

        for (var y = 0; y < rh; y += 1) {
          var sy = Math.min(simH - 2, Math.max(1, Math.floor((y / rh) * simH)));
          var py = y - cy;
          for (var x = 0; x < rw; x += 1) {
            var di = (y * rw + x) * 4;
            var px = x - cx;
            var qx = Math.abs(px) - hx + rad;
            var qy = Math.abs(py) - hy + rad;
            var dist = Math.min(Math.max(qx, qy), 0) + Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) - rad;
            if (dist > 0) {
              dst[di] = srcData[di];
              dst[di + 1] = srcData[di + 1];
              dst[di + 2] = srcData[di + 2];
              dst[di + 3] = 255;
              continue;
            }
            var sx = Math.min(simW - 2, Math.max(1, Math.floor((x / rw) * simW)));
            var sidx = sy * simW + sx;
            var gx = (curH[sidx + 1] - curH[sidx - 1]) * 20;
            var gy = (curH[sidx + simW] - curH[sidx - simW]) * 20;
            if (swell > 0) {
              gx += Math.sin(y * 0.08 + tSec * 1.4) * swell * 3.2;
              gy += Math.cos(x * 0.07 - tSec * 1.2) * swell * 3.2;
            }
            if (isCascade) {
              gx += Math.sin(x * 0.22 + y * 0.05 - tSec * 5.0) * 3.4;
            }
            if (isVortex) {
              var vr = Math.hypot(px, py) + 1;
              var vf = Math.exp(-vr / 85) * 14;
              gx += (py / vr) * vf;
              gy += (-px / vr) * vf;
            }

            var rx = Math.min(rw - 1, Math.max(0, Math.round(x + gx * 0.86)));
            var ry = Math.min(rh - 1, Math.max(0, Math.round(y + gy * 0.86)));
            var mx = Math.min(rw - 1, Math.max(0, Math.round(x + gx)));
            var my = Math.min(rh - 1, Math.max(0, Math.round(y + gy)));
            var bx = Math.min(rw - 1, Math.max(0, Math.round(x + gx * 1.14)));
            var by = Math.min(rh - 1, Math.max(0, Math.round(y + gy * 1.14)));

            var r = srcData[(ry * rw + rx) * 4];
            var g = srcData[(my * rw + mx) * 4 + 1];
            var b = srcData[(by * rw + bx) * 4 + 2];

            var spec = Math.max(0, (gx * -0.5 + gy * -0.8) * 4.5);
            var rim = Math.exp(dist * 0.28) * 34;
            if (tintLagoon) {
              r = r * 0.58;
              g = Math.min(255, g * 0.92 + 6);
              b = Math.min(255, b * 0.98 + 10);
            }
            dst[di] = Math.min(255, r + spec + rim);
            dst[di + 1] = Math.min(255, g + spec + rim);
            dst[di + 2] = Math.min(255, b + spec + rim);
            dst[di + 3] = 255;
          }
        }
        octx.putImageData(outImg, 0, 0);

        var rect = box.getBoundingClientRect();
        var cw = Math.max(300, Math.round(rect.width));
        var ch = Math.max(220, Math.round(rect.height));
        if (canvas.width !== cw || canvas.height !== ch) {
          canvas.width = cw;
          canvas.height = ch;
        }
        ctx2d.imageSmoothingEnabled = true;
        ctx2d.drawImage(off, 0, 0, cw, ch);
      };
    }

    function loop(now) {
      if (!visible) {
        rafId = null;
        return;
      }
      var tSec = (now - startTime) * 0.001;
      stepSimulation(tSec);
      renderFrame(tSec);
      if (!reduced) {
        rafId = window.requestAnimationFrame(loop);
      } else {
        rafId = null;
      }
    }

    function start() {
      if (rafId !== null) {
        return;
      }
      rafId = window.requestAnimationFrame(loop);
    }

    waterEngineApi = {
      onStyleChange: function (style) {
        if (style === "calm") {
          curH.fill(0);
          prevH.fill(0);
          nextH.fill(0);
        } else {
          splat(0.5, 0.44, 0.08, 0.3);
        }
        if (reduced) {
          stepSimulation((performance.now() - startTime) * 0.001);
          renderFrame((performance.now() - startTime) * 0.001);
        }
      }
    };

    var lastPx = -1;
    var lastPy = -1;
    box.addEventListener("pointermove", function (ev) {
      var rect = box.getBoundingClientRect();
      var nx = Math.max(0.02, Math.min(0.98, (ev.clientX - rect.left) / rect.width));
      var ny = Math.max(0.02, Math.min(0.98, (ev.clientY - rect.top) / rect.height));
      var dist = lastPx >= 0 ? Math.hypot(nx - lastPx, ny - lastPy) : 0.02;
      lastPx = nx;
      lastPy = ny;
      splat(nx, ny, 0.045, Math.min(0.36, 0.14 + dist * 2.2));
    }, { passive: true });

    box.addEventListener("pointerdown", function (ev) {
      var rect = box.getBoundingClientRect();
      var nx = Math.max(0.02, Math.min(0.98, (ev.clientX - rect.left) / rect.width));
      var ny = Math.max(0.02, Math.min(0.98, (ev.clientY - rect.top) / rect.height));
      splat(nx, ny, 0.075, 0.55);
    }, { passive: true });

    if ("IntersectionObserver" in window) {
      var obs = new IntersectionObserver(function (entries) {
        visible = entries[0].isIntersecting;
        if (visible) {
          start();
        }
      }, { threshold: 0.02 });
      obs.observe(box);
    }
    start();
  }

  function initTabsAndCode() {
    document.querySelectorAll("#waterStyleTabs .style-pill").forEach(function (btn) {
      btn.addEventListener("click", function () {
        updateWaterStyleUI(btn.getAttribute("data-style"));
      });
    });

    document.querySelectorAll("#levelTabs .style-pill").forEach(function (btn) {
      btn.addEventListener("click", function () {
        updateLevelUI(btn.getAttribute("data-level"), true);
      });
    });

    var codeTarget = document.getElementById("pluginCodeContent");
    var codeBlock = document.querySelector(".code-block");
    function setCodeTab(key, animate) {
      currentCodeTab = key in PLUGIN_SNIPPETS ? key : "qml";
      if (codeTarget) {
        codeTarget.textContent = PLUGIN_SNIPPETS[currentCodeTab];
      }
      document.querySelectorAll(".code-tab").forEach(function (btn) {
        var active = btn.getAttribute("data-code") === currentCodeTab;
        btn.classList.toggle("active", active);
        btn.setAttribute("aria-selected", active ? "true" : "false");
      });
      if (animate) {
        pulseClass(codeBlock, "is-switching");
      }
    }

    document.querySelectorAll(".code-tab").forEach(function (btn) {
      btn.addEventListener("click", function () {
        setCodeTab(btn.getAttribute("data-code"), true);
      });
    });
    setCodeTab("qml", false);

    document.querySelectorAll(".segmented-btn").forEach(function (btn) {
      btn.addEventListener("click", function () {
        var key = btn.getAttribute("data-spec");
        document.querySelectorAll(".segmented-btn").forEach(function (b) {
          var active = b === btn;
          b.classList.toggle("active", active);
          b.setAttribute("aria-selected", active ? "true" : "false");
        });
        document.querySelectorAll(".spec-panel").forEach(function (panel) {
          var match = panel.id === "panel-" + key;
          panel.classList.toggle("active", match);
          panel.hidden = !match;
        });
      });
    });

    var filterInput = document.getElementById("keybindFilter");
    if (filterInput) {
      filterInput.addEventListener("input", function () {
        renderKeybinds(filterInput.value);
      });
    }
  }

  function copyText(text, button) {
    var finish = function () {
      var prev = button.textContent;
      button.textContent = t("common.copied");
      window.setTimeout(function () {
        button.textContent = prev || t("common.copy");
      }, 1500);
    };

    if (navigator.clipboard && typeof navigator.clipboard.writeText === "function") {
      navigator.clipboard.writeText(text).then(finish).catch(function () {
        fallbackCopy(text, finish);
      });
    } else {
      fallbackCopy(text, finish);
    }
  }

  function fallbackCopy(text, done) {
    var area = document.createElement("textarea");
    area.value = text;
    area.setAttribute("readonly", "");
    area.style.position = "fixed";
    area.style.opacity = "0";
    document.body.appendChild(area);
    area.select();
    try {
      document.execCommand("copy");
    } catch (err) {
      document.body.removeChild(area);
      return;
    }
    document.body.removeChild(area);
    done();
  }

  function initCopyButtons() {
    var installBtn = document.getElementById("copyInstallCode");
    var installCode = document.getElementById("installCommand");
    if (installBtn && installCode) {
      installBtn.addEventListener("click", function () {
        copyText(installCode.textContent.trim(), installBtn);
      });
    }

    var pluginBtn = document.getElementById("copyPluginCode");
    var pluginCode = document.getElementById("pluginCodeContent");
    if (pluginBtn && pluginCode) {
      pluginBtn.addEventListener("click", function () {
        copyText(pluginCode.textContent.trim(), pluginBtn);
      });
    }
  }

  function initSpecularSheen() {
    var reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (reduced) {
      return;
    }
    document.querySelectorAll(".sheen-card").forEach(function (card) {
      card.addEventListener("pointermove", function (ev) {
        var rect = card.getBoundingClientRect();
        card.style.setProperty("--mx", (ev.clientX - rect.left).toFixed(0) + "px");
        card.style.setProperty("--my", (ev.clientY - rect.top).toFixed(0) + "px");
      }, { passive: true });
    });
  }

  function initRevealAndParallax() {
    var reveals = Array.prototype.slice.call(document.querySelectorAll(".reveal"));
    var reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;

    if (!reduced && "IntersectionObserver" in window) {
      var observer = new IntersectionObserver(function (entries) {
        entries.forEach(function (entry) {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-visible");
          } else {
            var rect = entry.boundingClientRect;
            if (rect.top > window.innerHeight + 60 || rect.bottom < -60) {
              entry.target.classList.remove("is-visible");
            }
          }
        });
      }, { threshold: 0.08, rootMargin: "0px 0px -24px 0px" });

      reveals.forEach(function (el) {
        observer.observe(el);
      });
    } else {
      reveals.forEach(function (el) {
        el.classList.add("is-visible");
      });
    }

    var stage = document.getElementById("heroStage");
    if (!stage || reduced) {
      return;
    }
    var ticking = false;
    window.addEventListener("scroll", function () {
      if (ticking) {
        return;
      }
      ticking = true;
      window.requestAnimationFrame(function () {
        var y = Math.min(window.scrollY || 0, 560);
        var scale = 1 - (y / 560) * 0.035;
        var shift = (y / 560) * 18;
        stage.style.transform = "translate3d(0," + shift.toFixed(1) + "px,0) scale(" + scale.toFixed(4) + ")";
        ticking = false;
      });
    }, { passive: true });
  }

  function initGitHubStats() {
    if (typeof window.fetch !== "function") {
      return;
    }
    var pill = document.getElementById("githubStatsPill");
    var starsEl = document.getElementById("ghStars");
    var forksEl = document.getElementById("ghForks");
    if (!pill || !starsEl || !forksEl) {
      return;
    }

    var controller = typeof AbortController === "function" ? new AbortController() : null;
    var timer = controller ? window.setTimeout(function () {
      controller.abort();
    }, 4500) : null;

    var opts = { headers: { Accept: "application/vnd.github+json" } };
    if (controller) {
      opts.signal = controller.signal;
    }

    window.fetch("https://api.github.com/repos/kelian-4/lickintosh", opts)
      .then(function (res) {
        if (!res.ok) {
          throw new Error("status");
        }
        return res.json();
      })
      .then(function (data) {
        if (typeof data.stargazers_count === "number" && typeof data.forks_count === "number") {
          starsEl.textContent = String(data.stargazers_count);
          forksEl.textContent = String(data.forks_count);
          pill.hidden = false;
        }
      })
      .catch(function () {
        pill.hidden = true;
      })
      .finally(function () {
        if (timer) {
          window.clearTimeout(timer);
        }
      });
  }

  function initLanguageSwitchers() {
    document.querySelectorAll("[data-lang]").forEach(function (btn) {
      btn.addEventListener("click", function () {
        applyLanguage(btn.getAttribute("data-lang"), true);
      });
    });
  }

  function boot() {
    initTheme();
    initImageFallbacks();
    initLanguageSwitchers();
    initLocalNav();
    initGallery();
    initWidgetThemePreview();
    initPoseidonVideo();
    initWaterCanvas();
    initTabsAndCode();
    initCopyButtons();
    initSpecularSheen();
    initRevealAndParallax();
    applyLanguage(detectInitialLang(), false);
    initGitHubStats();
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", boot);
  } else {
    boot();
  }
})();
