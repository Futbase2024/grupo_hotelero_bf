import 'dart:async';

import 'package:bf_stay/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/booking_access_guard.dart';
import '../../core/theme/app_colors.dart';

/// Envuelve la vista de error de una pantalla del huésped.
///
/// Si [error] indica que la reserva ya no es accesible desde esta sesión
/// (código canjeado en otro dispositivo, ver [BookingAccessGuard]), no se
/// muestra [child] —que enseñaría el error técnico—, sino una carga mientras se
/// revalida la sesión: la app cierra sesión y vuelve a la pantalla del código
/// con el aviso. Si a los [fallbackDelay] la sesión sigue abierta (la reserva sí
/// era accesible y el fallo era otro), se muestra un mensaje genérico, nunca el
/// detalle técnico.
///
/// Con cualquier otro error muestra [child] tal cual.
class BookingAccessLostGate extends StatefulWidget {
  const BookingAccessLostGate({super.key, required this.error, required this.child});

  /// Error o mensaje de error que mostraría la pantalla.
  final Object? error;

  /// Vista de error normal de la pantalla.
  final Widget child;

  static const Duration fallbackDelay = Duration(seconds: 10);

  @override
  State<BookingAccessLostGate> createState() => _BookingAccessLostGateState();
}

class _BookingAccessLostGateState extends State<BookingAccessLostGate> {
  Timer? _fallbackTimer;
  bool _showFallback = false;

  bool get _isAccessLost => BookingAccessGuard.isAccessLostError(widget.error);

  @override
  void initState() {
    super.initState();
    _handleError();
  }

  @override
  void didUpdateWidget(covariant BookingAccessLostGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.error != widget.error) {
      _fallbackTimer?.cancel();
      _showFallback = false;
      _handleError();
    }
  }

  void _handleError() {
    if (!_isAccessLost) return;
    BookingAccessGuard.instance.report(widget.error);
    _fallbackTimer = Timer(BookingAccessLostGate.fallbackDelay, () {
      if (mounted) setState(() => _showFallback = true);
    });
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAccessLost) return widget.child;
    if (_showFallback) return const _AccessLostFallbackView();
    return const _AccessLostLoadingView();
  }
}

class _AccessLostLoadingView extends StatelessWidget {
  const _AccessLostLoadingView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: AppColors.gold),
          const SizedBox(height: 16),
          Text(S.of(context).common_loading, style: const TextStyle(color: AppColors.gray500)),
        ],
      ),
    );
  }
}

class _AccessLostFallbackView extends StatelessWidget {
  const _AccessLostFallbackView();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.gray500),
            const SizedBox(height: 16),
            Text(
              s.common_error,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: AppColors.gray500),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => context.go('/guest'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.black),
              child: Text(s.common_back_to_home),
            ),
          ],
        ),
      ),
    );
  }
}
