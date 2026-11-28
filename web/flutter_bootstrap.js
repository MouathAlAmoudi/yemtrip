{{flutter_js}}
{{flutter_build_config}}

// Same as Flutter's default bootstrap, plus: remove the loading screen
// (#splash in index.html) once the app has drawn its first frame.
_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
  },
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    await appRunner.runApp();
    const splash = document.getElementById('splash');
    if (!splash) return;
    requestAnimationFrame(() => requestAnimationFrame(() => {
      splash.classList.add('hide');
      setTimeout(() => splash.remove(), 300);
    }));
  },
});
