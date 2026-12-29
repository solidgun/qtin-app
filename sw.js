// 껍데기 파일만 보관한다. 묵상 데이터(구글 시트·웹앱)는 저장하지 않는다.
var CACHE = 'qtin-shell-v4';   // 아이콘을 바꾸면 올린다
var SHELL = ['./', 'index.html', 'manifest.webmanifest', 'icon-192-v3.png', 'icon-512-v3.png', 'icon-maskable-512-v3.png', 'apple-touch-icon-v3.png'];

self.addEventListener('install', function (e) {
  e.waitUntil(caches.open(CACHE).then(function (c) { return c.addAll(SHELL); }));
  self.skipWaiting();
});

self.addEventListener('activate', function (e) {
  e.waitUntil(caches.keys().then(function (keys) {
    return Promise.all(keys.filter(function (k) { return k !== CACHE; }).map(function (k) { return caches.delete(k); }));
  }));
  self.clients.claim();
});

// 같은 사이트의 껍데기 파일만: 네트워크 우선, 안 되면 보관본
self.addEventListener('fetch', function (e) {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== location.origin) return;
  e.respondWith(
    fetch(e.request).then(function (res) {
      var copy = res.clone();
      caches.open(CACHE).then(function (c) { c.put(e.request, copy); });
      return res;
    }).catch(function () { return caches.match(e.request); })
  );
});
