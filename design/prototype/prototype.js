"use strict";

const page = id => document.getElementById(id);
const screen = page("screen");
const artwork = JSON.parse(page("prototype-art").textContent);
const routes = {
  home: "首页", photo: "拍照", ready: "待录像", recording: "录像计时",
  "gallery-home": "相册 · 从首页进入", "gallery-photo": "相机 · 照片最后一张",
  "gallery-video": "相机 · 视频最后一张", empty: "空相册",
  "preview-photo": "照片预览", "preview-video": "视频回放",
  calculator: "计算器",
};
const sampleItems = [
  { art: "rabbit", day: "今天" }, { art: "kite", day: "今天", duration: 8 },
  { art: "duck", day: "今天" }, { art: "sun", day: "昨天" },
  { art: "flower", day: "昨天" }, { art: "house", day: "昨天", duration: 6 },
];
const background = name => `url("${artwork[name]}")`;
let items = [...sampleItems];
let active = "home";
let source = "home";
let returnTo = "home";
let currentItem = null;
let isolated = false;
let front = false;
let startedAt = 0;
let playback = null;
let elapsed = 0;
let lastWheelAt = -Infinity;
let wheelDistance = 0;
let wheelSwitched = false;
let calculate = { left: 0, operator: null, display: "0", fresh: true };
let calculatorLast = null;
let calculatorExpression = "";
let leafAudioContext = null;
const localClock = new Intl.DateTimeFormat("zh-CN", { hour: "2-digit", minute: "2-digit", hourCycle: "h23" });

function piece(tag, className, x, y, w, h, parent = screen) {
  const element = document.createElement(tag);
  element.className = className;
  for (const [key, value] of Object.entries({ x, y, w, h })) {
    element.style.setProperty(`--${key}`, value);
  }
  parent.append(element);
  return element;
}

function hotspot(label, x, y, w, h, action, parent) {
  const button = piece("button", "hotspot", x, y, w, h, parent);
  button.type = "button";
  button.setAttribute("aria-label", label);
  button.addEventListener("click", action);
  return button;
}

function image(name, parent, className = "") {
  const img = document.createElement("img");
  img.src = artwork[name];
  img.alt = "";
  img.className = className;
  parent.append(img);
  return img;
}

function clock(seconds) {
  const part = value => String(Math.floor(value)).padStart(2, "0");
  return `${part(seconds / 60)}:${part(seconds % 60)}`;
}

function open(route) {
  clearInterval(playback);
  playback = null;
  active = route;
  render();
}

function jump(route) {
  isolated = route === "empty";
  if (route === "gallery-photo" || route === "gallery-video") {
    const video = route === "gallery-video";
    source = video ? "video" : "photo";
    returnTo = video ? "ready" : "photo";
    currentItem = items.find(item => video ? Boolean(item.duration) : !item.duration);
    open(currentItem?.duration ? "preview-video" : "preview-photo");
    return;
  }
  if (route.startsWith("gallery-")) {
    source = route.slice(8);
    returnTo = `gallery-${source}`;
  }
  if (route === "empty") source = "home";
  if (route.startsWith("preview-")) {
    source = "home";
    elapsed = 0;
    currentItem = route === "preview-video"
      ? items.find(item => item.duration) || sampleItems[1]
      : items.find(item => !item.duration) || sampleItems[0];
  }
  if (route === "recording") startedAt = Date.now();
  open(route);
}

function openGallery(from) {
  source = from;
  returnTo = `gallery-${from}`;
  isolated = false;
  open(`gallery-${from}`);
}

function render() {
  screen.replaceChildren();
  page("current-screen").textContent = routes[active];
  page("screen-hint").textContent =
    active === "home" ? "点击手机里的按钮体验流程。取景和相册使用示例画面。" : " ";
  const highlightedRoute = active === "preview-video" ? "preview-video" :
    (active === "preview-photo" ? "preview-photo" : active);
  for (const button of page("screens").children) {
    const current = button.dataset.route === highlightedRoute;
    button.classList.toggle("is-current", current);
    button.setAttribute("aria-current", current ? "true" : "false");
  }

  if (active === "home") {
    screen.style.backgroundImage = background("home");
    hotspot("相机", 20, 219, 280, 91, () => open("photo"));
    hotspot("相册", 20, 325, 280, 91, () => openGallery("home"));
    hotspot("计算器", 20, 431, 280, 91, () => open("calculator"));
  } else if (["photo", "ready", "recording"].includes(active)) {
    renderCapture();
  } else if (active.startsWith("gallery-") || active === "empty") {
    renderGallery();
  } else if (active === "calculator") {
    renderCalculator();
  } else {
    renderDetail();
  }
  renderStatus();
}

function refreshStatusTime() {
  const time = screen.querySelector(".status-time");
  if (time) time.textContent = localClock.format(new Date());
}

function renderStatus() {
  if (active !== "home") return;
  piece("time", "screen-piece status-time", 14, 7, 68, 22);
  const battery = piece("div", "screen-piece status-battery", 261, 11, 39, 15);
  const filled = 4;
  battery.dataset.level = String(filled);
  battery.setAttribute("role", "img");
  battery.setAttribute("aria-label", `示例电量 ${filled} 格`);
  for (let i = 0; i < 5; i++) {
    const cell = document.createElement("span");
    if (i < filled) cell.classList.add("filled");
    battery.append(cell);
  }
  refreshStatusTime();
}

function tone(frequency, duration = .12) {
  try {
    leafAudioContext ||= new (window.AudioContext || window.webkitAudioContext)();
    const audio = leafAudioContext;
    if (audio.state === "suspended") audio.resume();
    const oscillator = audio.createOscillator();
    const gain = audio.createGain();
    oscillator.frequency.value = frequency;
    gain.gain.setValueAtTime(.08, audio.currentTime);
    gain.gain.exponentialRampToValueAtTime(.001, audio.currentTime + duration);
    oscillator.connect(gain).connect(audio.destination);
    oscillator.start();
    oscillator.stop(audio.currentTime + duration);
  } catch (_) {}
}

function narrate(text) {
  if (!("speechSynthesis" in window)) return;
  speechSynthesis.cancel();
  const voice = new SpeechSynthesisUtterance(String(text));
  voice.lang = "zh-CN";
  voice.rate = .8;
  speechSynthesis.speak(voice);
}

function calculateValue() {
  const right = Number(calculate.display);
  let result = calculate.left;
  if (calculate.operator === "+") result += right;
  if (calculate.operator === "−") result -= right;
  if (calculate.operator === "×") result *= right;
  if (calculate.operator === "÷") {
    if (right === 0) return null;
    result /= right;
  }
  return Math.round(result * 100) / 100;
}

function calculatorKey(key) {
  tone(520);
  if (key === "清空") {
    calculate = { left: 0, operator: null, display: "0", fresh: true };
    calculatorLast = "清空";
    calculatorExpression = "";
    narrate("清空");
    render();
    return;
  }
  if (["+", "−", "×", "÷"].includes(key)) {
    if (calculate.operator && !calculate.fresh) {
      const result = calculateValue();
      if (result !== null) calculate.display = String(result);
    }
    calculate.left = Number(calculate.display);
    calculate.operator = key;
    calculatorExpression = `${calculate.display} ${key}`;
    calculatorLast = calculatorExpression;
    calculate.fresh = true;
    narrate({ "+": "加", "−": "减", "×": "乘", "÷": "除" }[key]);
    render();
    return;
  }
  if (key === "=") {
    if (!calculate.operator) {
      calculatorLast = "先按加、减、乘或除";
      narrate(calculatorLast);
      render();
      return;
    }
    const value = calculateValue();
    if (value === null) {
      calculatorLast = "不能除以零";
      narrate(calculatorLast);
      render();
      return;
    }
    calculatorExpression = `${calculate.left} ${calculate.operator} ${calculate.display}`;
    calculatorLast = calculatorExpression;
    calculate.display = String(value);
    calculate.operator = null;
    calculate.fresh = true;
    narrate(`等于 ${value}`);
    render();
    return;
  }
  calculate.display = calculate.fresh || calculate.display === "0" ? key : calculate.display + key;
  calculate.display = calculate.display.slice(0, 10);
  if (calculate.operator) calculatorLast = `${calculatorExpression} ${calculate.display}`;
  calculate.fresh = false;
  if (!calculate.operator) calculatorLast = key;
  narrate(key);
  render();
}

function renderCalculator() {
  screen.style.backgroundImage = "none";
  screen.style.backgroundColor = "#fff9eb";
  const title = piece("h2", "screen-piece calculator-title", 104, 9, 112, 44);
  title.textContent = "计算器";
  const display = piece("div", "screen-piece calculator-display", 20, 75, 280, 80);
  display.textContent = calculate.display;
  const hint = piece("span", "screen-piece calculator-hint", 20, 160, 280, 24);
  hint.textContent = calculatorLast === null ? "按数字，再按加、减、乘、除" : String(calculatorLast);
  ["7","8","9","÷","4","5","6","×","1","2","3","−","清空","0","=","+"].forEach((key, index) => {
    const button = hotspot(key === "=" ? "等于" : key, 16 + index % 4 * 72, 190 + Math.floor(index / 4) * 91, 64, 82);
    button.classList.add("calculator-key");
    if (key === "=") button.classList.add("equals");
    if (["+","−","×","÷"].includes(key)) button.classList.add("operator");
    button.type = "button";
    const value = document.createElement("i");
    value.textContent = key;
    button.append(value);
    button.addEventListener("click", event => {
      event.preventDefault();
      event.stopPropagation();
      calculatorKey(key);
    });
  });
}

document.addEventListener("pointerdown", () => {
  if (leafAudioContext?.state === "suspended") leafAudioContext.resume();
}, { passive: true });

function renderCapture() {
  const isPhoto = active === "photo";
  const recording = active === "recording";
  screen.style.backgroundImage = background(active + (front ? "-front" : ""));
  const latest = piece("div", "screen-piece latest", 25, 461, 48, 48);
  const item = items[0];
  image(item ? `scene-${item.art}` : "icon-album", latest, "latest-thumb");
  if (item?.duration) {
    const marker = document.createElement("span");
    marker.textContent = "▶";
    marker.className = "video-marker";
    latest.append(marker);
  }
  if (!recording) {
    hotspot(isPhoto ? "去摄像" : "去拍照", 226, 9, 80, 44, () => open(isPhoto ? "ready" : "photo"));
    hotspot("相册", 20, 452, 59, 84, () => {
      source = isPhoto ? "photo" : "video";
      returnTo = isPhoto ? "photo" : "ready";
      currentItem = items[0];
      open(items[0]?.duration ? "preview-video" : "preview-photo");
    });
    hotspot("翻转", 234, 441, 66, 87, () => {
      front = !front;
      render();
    });
  } else {
    const timer = piece("span", "screen-piece timer", 121, 12, 78, 38);
    timer.setAttribute("role", "timer");
    const update = () => { timer.textContent = clock((Date.now() - startedAt) / 1000); };
    update();
    playback = setInterval(update, 250);
  }
  hotspot(isPhoto ? "拍照" : recording ? "停止录像" : "开始录像", 118, 437, 84, 115, () => {
    if (isPhoto) {
      items.unshift({ art: front ? "duck" : "rabbit", day: "今天" });
      tone(680);
      render();
      if (!matchMedia("(prefers-reduced-motion: reduce)").matches) {
        screen.animate([{ opacity: .65 }, { opacity: 1 }], 200);
      }
    } else if (recording) {
      items.unshift({ art: front ? "duck" : "kite", day: "今天", duration: Math.max(1, Math.round((Date.now() - startedAt) / 1000)) });
      open("ready");
    } else {
      startedAt = Date.now();
      open("recording");
    }
  });
}

function renderGallery() {
  const visibleItems = isolated ? [] : items;
  screen.style.backgroundImage = background(`gallery-${source}-${visibleItems.length ? "grid" : "empty"}`);
  if (source !== "home") {
    hotspot(source === "photo" ? "回拍照" : "回录像", 226, 9, 80, 44, () => open(source === "photo" ? "photo" : "ready"));
  } else if (!visibleItems.length) {
    hotspot("去拍照", 82, 395, 156, 56, () => open("photo"));
  }
  if (!visibleItems.length) return;

  const grid = piece("div", "screen-piece gallery-grid", 16, 63, 288, 486);
  for (const day of ["今天", "昨天"]) {
    const group = visibleItems.filter(item => item.day === day);
    if (!group.length) continue;
    const heading = document.createElement("h3");
    heading.textContent = day;
    const tiles = document.createElement("div");
    tiles.className = "tiles";
    grid.append(heading, tiles);
    for (const [index, item] of group.entries()) {
      const tile = document.createElement("button");
      tile.className = "tile";
      tile.type = "button";
      tile.setAttribute("aria-label", `${day}第 ${index + 1} 项 · ${item.duration ? "视频" : "照片"}`);
      image(`scene-${item.art}`, tile);
      if (item.duration) {
        const mark = document.createElement("span");
        mark.className = "video-marker";
        mark.textContent = "▶";
        tile.append(mark);
      }
      tile.addEventListener("click", () => openItem(item));
      tiles.append(tile);
    }
  }
}

function openItem(item) {
  currentItem = item;
  elapsed = 0;
  open(item.duration ? "preview-video" : "preview-photo");
}

function stepMedia(offset) {
  const index = items.indexOf(currentItem);
  const next = items[index + offset];
  if (index >= 0 && next) openItem(next);
}

function enableMediaSwipe(media) {
  let start;
  let swiped = false;
  media.addEventListener("pointerdown", event => {
    if (!event.isPrimary || event.button !== 0) return;
    start = { id: event.pointerId, x: event.clientX, y: event.clientY };
    swiped = false;
    event.target.setPointerCapture(event.pointerId);
  });
  media.addEventListener("pointercancel", () => { start = null; });
  media.addEventListener("pointermove", event => {
    if (!start || start.id !== event.pointerId) return;
    const dx = event.clientX - start.x;
    const dy = event.clientY - start.y;
    if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > 4) {
      event.preventDefault();
      media.style.transform = `translateX(${Math.max(-36, Math.min(36, dx * 0.24))}px)`;
    }
  }, { passive: false });
  media.addEventListener("pointerup", event => {
    if (start?.id !== event.pointerId) return;
    const dx = event.clientX - start.x;
    const dy = event.clientY - start.y;
    start = null;
    media.style.transform = "";
    if (Math.abs(dx) < 26 || Math.abs(dx) <= Math.abs(dy)) return;
    swiped = true;
    stepMedia(dx < 0 ? 1 : -1);
  });
  media.addEventListener("click", event => {
    if (swiped && event.detail > 0) event.stopPropagation();
  }, true);
  media.addEventListener("click", event => {
    if (!swiped && active.startsWith("preview")) tone(440);
  }, true);
  media.addEventListener("wheel", event => {
    if (event.ctrlKey || Math.abs(event.deltaX) <= Math.abs(event.deltaY)) return;
    event.preventDefault();
    if (event.timeStamp - lastWheelAt > 180) {
      wheelDistance = 0;
      wheelSwitched = false;
    }
    lastWheelAt = event.timeStamp;
    if (wheelSwitched) return;
    wheelDistance += event.deltaX * (event.deltaMode === 0 ? 1 : 18);
    if (Math.abs(wheelDistance) >= 26) {
      wheelSwitched = true;
      stepMedia(wheelDistance > 0 ? 1 : -1);
    }
  }, { passive: false });
}

function renderDetail() {
  const video = Boolean(currentItem.duration);
  const returnToGallery = () => open(`gallery-${source}`);
  screen.style.backgroundImage = "none";
  const media = piece("div", "screen-piece detail-media", 0, 0, 320, 568);
  const preview = image(`scene-${currentItem.art}`, media, "detail-image");
  preview.draggable = false;
  enableMediaSwipe(media);
  if (video) {
    const timeline = piece("div", "screen-piece detail-timeline", 12, 510, 296, 44);
    const current = piece("span", "screen-piece detail-time", 10, 0, 40, 44, timeline);
    const end = piece("span", "screen-piece detail-time end", 246, 0, 40, 44, timeline);
    const rangeBox = piece("div", "screen-piece", 53, 0, 190, 44, timeline);
    const range = document.createElement("input");
    range.type = "range";
    range.className = "detail-progress";
    range.max = currentItem.duration;
    range.step = 0.1;
    range.setAttribute("aria-label", "视频进度");
    rangeBox.append(range);
    const audioCue = piece("div", "screen-piece video-audio-cue", 126, 470, 68, 28);
    audioCue.textContent = "🔊";
    end.textContent = clock(currentItem.duration);
    const update = () => {
      current.textContent = clock(elapsed);
      range.value = elapsed;
    };
    update();
    {
      const playButton = hotspot("播放视频", 132, 256, 56, 56, () => {
        if (elapsed >= currentItem.duration) elapsed = 0;
        const start = Date.now() - elapsed * 1000;
        playButton.hidden = true;
        pauseArea.hidden = false;
        if (!matchMedia("(prefers-reduced-motion: reduce)").matches) {
          preview.classList.add("motion");
          preview.style.setProperty("--duration", Math.max(.1, currentItem.duration - elapsed));
          preview.style.animationPlayState = "running";
        }
        playback = setInterval(() => {
          elapsed = Math.min(currentItem.duration, (Date.now() - start) / 1000);
          update();
          if (elapsed === currentItem.duration) stop();
        }, 100);
      }, media);
      playButton.classList.add("detail-play");
      image("icon-play", playButton).draggable = false;
      const pauseArea = hotspot("暂停视频", 0, 0, 320, 568, stop, media);
      pauseArea.classList.add("detail-pause");
      pauseArea.hidden = true;
      function stop() {
        clearInterval(playback);
        playback = null;
        preview.classList.remove("motion");
        playButton.hidden = false;
        pauseArea.hidden = true;
      }
      range.addEventListener("input", () => {
        stop();
        elapsed = Number(range.value);
        update();
      });
    }
  }
  for (const [kind, label, x, action] of [
    ["back", "返回", 12, () => {
      if (returnTo === "photo" || returnTo === "ready") open(returnTo);
      else returnToGallery();
    }],
    ["trash", "删除", 258, () => {
      const index = items.indexOf(currentItem);
      items = items.filter(item => item !== currentItem);
      if (!items.length) {
        if (returnTo === "photo" || returnTo === "ready") open(returnTo);
        else returnToGallery();
      } else {
        openItem(items[Math.min(Math.max(0, index), items.length - 1)]);
      }
    }],
  ]) {
    const button = hotspot(kind === "back" ? "返回相册" : label, x, 9, 49, 49, action);
    button.classList.add("detail-action", `detail-${kind}`);
    image(`icon-${kind}`, button);
    const caption = document.createElement("span");
    caption.textContent = label;
    button.append(caption);
  }
}

for (const [route, title] of Object.entries(routes)) {
  const button = document.createElement("button");
  button.type = "button";
  button.dataset.route = route;
  button.className = "screen-link";
  button.textContent = title;
  button.addEventListener("click", event => {
    event.currentTarget.blur();
    jump(route);
  });
  page("screens").append(button);
}
page("reset").addEventListener("click", () => {
  items = [...sampleItems];
  front = false;
  jump("home");
});
page("physical-home").addEventListener("click", () => {
  if (active === "recording") {
    items.unshift({ art: front ? "duck" : "kite", day: "今天", duration: Math.max(1, Math.round((Date.now() - startedAt) / 1000)) });
  }
  open("home");
});
setInterval(refreshStatusTime, 1000);
render();
