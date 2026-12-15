/* SNOWATMOSFER: conservative low-end device optimizations.
   No network requests, tracking, or changes to app data. */
(() => {
  'use strict';
  try {
    const root = document.documentElement;
    const reduceMotion = window.matchMedia &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const saveData = !!(navigator.connection && navigator.connection.saveData);
    const memory = Number(navigator.deviceMemory || 0);
    const cores = Number(navigator.hardwareConcurrency || 0);
    const smallScreen = window.matchMedia && window.matchMedia('(max-width: 700px)').matches;
    const lowPower = saveData || (memory > 0 && memory <= 4) ||
      (cores > 0 && cores <= 4) || (smallScreen && memory > 0 && memory <= 6);

    if (reduceMotion) root.classList.add('sa-reduce-motion');
    if (lowPower) root.classList.add('sa-lite-mode');

    const style = document.createElement('style');
    style.id = 'sa-performance-overrides';
    style.textContent = `
      html.sa-lite-mode *, html.sa-lite-mode *::before, html.sa-lite-mode *::after {
        animation-duration: .01ms !important;
        animation-iteration-count: 1 !important;
        scroll-behavior: auto !important;
        transition-duration: .12s !important;
        backdrop-filter: none !important;
        -webkit-backdrop-filter: none !important;
      }
      /* Keep the snow layer visible; the canvas uses a reduced particle count on slower devices. */
      html.sa-lite-mode .floating-card,
      html.sa-lite-mode .orb,
      html.sa-lite-mode .moon { animation: none !important; }
      html.sa-lite-mode .panel,
      html.sa-lite-mode .game,
      html.sa-lite-mode .feature,
      html.sa-lite-mode .floating-card { box-shadow: 0 8px 24px rgba(0,0,0,.16) !important; }
      html.sa-reduce-motion *, html.sa-reduce-motion *::before, html.sa-reduce-motion *::after {
        animation: none !important; scroll-behavior: auto !important; transition: none !important;
      }
      html.sa-tab-hidden .snow,
      html.sa-tab-hidden .orb,
      html.sa-tab-hidden .floating-card { animation-play-state: paused !important; }
    `;
    (document.head || root).appendChild(style);

    document.addEventListener('visibilitychange', () => {
      root.classList.toggle('sa-tab-hidden', document.hidden);
    }, { passive: true });
  } catch (_) {
    // Performance enhancements must never prevent the main page from loading.
  }
})();
