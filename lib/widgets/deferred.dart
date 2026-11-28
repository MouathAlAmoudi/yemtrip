import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import 'buttons.dart';

/// Loads a part of the app on demand (`import '...' deferred as x;`): on the web
/// that part is a separate JS file, so the first screen downloads less.
typedef DeferredLoad = Future<void> Function();

final Map<DeferredLoad, Future<void>> _loading = {};
final Set<DeferredLoad> _loaded = {};

/// Loads [load] once; a failed load is forgotten so a retry can try again.
Future<void> loadDeferred(DeferredLoad load) {
  if (_loaded.contains(load)) return Future.value();
  return _loading.putIfAbsent(load, () async {
    try {
      await load();
      _loaded.add(load);
    } catch (_) {
      _loading.remove(load);
      rethrow;
    }
  });
}

/// Starts loading [loads] in the background (errors are ignored: the screen
/// loads again, with a retry, when it is opened).
void prefetchDeferred(Iterable<DeferredLoad> loads) {
  for (final l in loads) {
    loadDeferred(l).catchError((Object _) {});
  }
}

/// Shows [builder] once [load] has finished. Until then: a spinner (a full page
/// when [page], else [placeholder]); on failure a clear Arabic message + retry.
/// [builder] may use the deferred library: it only runs after the load.
class DeferredWidget extends StatefulWidget {
  const DeferredWidget({super.key, required this.load, required this.builder, this.page = true, this.placeholder});

  final DeferredLoad load;
  final WidgetBuilder builder;
  final bool page;
  final Widget? placeholder;

  @override
  State<DeferredWidget> createState() => _DeferredWidgetState();
}

class _DeferredWidgetState extends State<DeferredWidget> {
  late Future<void> _future = loadDeferred(widget.load);

  void _retry() {
    final next = loadDeferred(widget.load);
    setState(() {
      _future = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loaded.contains(widget.load)) return widget.builder(context);
    return FutureBuilder<void>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.done && !snap.hasError) return widget.builder(context);
        final failed = snap.hasError;
        if (!widget.page) {
          if (!failed) return widget.placeholder ?? const SizedBox.shrink();
          return Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(context.tr('part_load_failed'), style: context.text.cardLocation),
              TextButton(onPressed: _retry, child: Text(context.tr('retry'))),
            ],
          );
        }
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (failed)
                    Icon(Icons.wifi_off_rounded, size: 48, color: context.palette.hint)
                  else
                    CircularProgressIndicator(color: context.palette.primary),
                  if (failed) ...[
                    const SizedBox(height: 20),
                    Text(context.tr('part_load_failed'), textAlign: TextAlign.center, style: context.text.paragraph),
                    const SizedBox(height: 20),
                    PrimaryButton(label: context.tr('retry'), onPressed: _retry),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
