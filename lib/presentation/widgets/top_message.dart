import 'dart:async';

import 'package:flutter/material.dart';
import '../../data/api_response.dart';

OverlayEntry? _activeServerConnectionMessage;
Timer? _activeServerConnectionMessageTimer;

void showControlError(BuildContext context, Object error) {
  if (error is ApiException && error.kind == ApiFailureKind.cancelled) return;
  final message = error is ApiException ? error.message : '控制失败：$error';
  _activeServerConnectionMessageTimer?.cancel();
  final previous = _activeServerConnectionMessage;
  if (previous?.mounted ?? false) previous!.remove();

  final overlay = Overlay.of(context);
  late final OverlayEntry entry;

  void dismiss() {
    if (_activeServerConnectionMessage == entry) {
      _activeServerConnectionMessage = null;
    }
    if (entry.mounted) entry.remove();
  }

  entry = OverlayEntry(
    builder: (overlayContext) {
      final top = MediaQuery.paddingOf(overlayContext).top + 58;
      return Positioned(
        top: top,
        left: 16,
        right: 16,
        child: IgnorePointer(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xD96D2525),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.redAccent),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 14,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          message,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  _activeServerConnectionMessage = entry;
  overlay.insert(entry);
  _activeServerConnectionMessageTimer = Timer(
    const Duration(seconds: 2),
    dismiss,
  );
}
