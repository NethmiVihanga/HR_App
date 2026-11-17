import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../data/services/realtime_service.dart';
import 'kit.dart';

/// Loads data, shows loading / error states, supports pull-to-refresh and
/// re-fetches automatically when a matching live event arrives.
///
/// Give it a `key` that changes with its parameters (e.g. ValueKey(month)) so
/// it reloads when they change.
class LiveLoader<T> extends StatefulWidget {
  const LiveLoader({
    super.key,
    required this.load,
    required this.builder,
    this.topics = const {},
    this.header,
  });

  final Future<T> Function() load;
  final Widget Function(
    BuildContext context,
    T data,
    Future<void> Function() reload,
  )
  builder;

  /// Realtime event types that make this view stale.
  final Set<String> topics;

  /// Shown above the spinner / error while there is no data yet.
  final Widget? header;

  @override
  State<LiveLoader<T>> createState() => _LiveLoaderState<T>();
}

class _LiveLoaderState<T> extends State<LiveLoader<T>> {
  T? _data;
  Object? _error;
  StreamSubscription<RealtimeEvent>? _sub;
  Timer? _debounce;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _reload();
    _sub = context.read<RealtimeService>().events.listen((e) {
      if (e.type == 'reconnected' || widget.topics.contains(e.type)) {
        // Coalesce bursts of events into one refresh.
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 250), _reload);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    final gen = ++_generation;
    try {
      final data = await widget.load();
      if (!mounted || gen != _generation) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() => _error = e);
      // Keep showing stale data, but tell the user the refresh failed.
      if (_data != null) showSnack(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          ?widget.header,
          Padding(
            padding: const EdgeInsets.only(top: 80),
            child: _error == null
                ? const Center(
                    child: SizedBox.square(
                      dimension: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: AppColors.blue,
                      ),
                    ),
                  )
                : ErrorView(message: _error.toString(), onRetry: _reload),
          ),
        ],
      );
    }
    return RefreshIndicator(
      color: AppColors.blue,
      onRefresh: _reload,
      child: widget.builder(context, data, _reload),
    );
  }
}
