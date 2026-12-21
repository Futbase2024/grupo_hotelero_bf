import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'package:bf_stay/l10n/app_localizations.dart';
import 'package:bf_stay/core/di/injection.dart';
import 'package:bf_stay/core/services/notification_refresh_bus.dart';
import 'package:bf_stay/core/theme/app_colors.dart';
import 'package:bf_stay/core/theme/app_theme.dart';
import 'package:bf_stay/core/utils/image_decode_size.dart';
import 'package:bf_stay/core/theme/responsive.dart';
import 'package:bf_stay/features/auth/domain/bloc/auth_bloc.dart';
import 'package:bf_stay/features/admin/domain/repositories/admin_panel_repository.dart';
import 'package:bf_stay/features/guest/alojamientos/domain/entities/unit_entity.dart';
import 'package:bf_stay/shared/utils/unit_image_helper.dart';
import 'package:bf_stay/shared/widgets/logout_confirmation_dialog.dart';
import 'package:bf_stay/shared/widgets/exit_confirmation_dialog.dart';
import '../../domain/bloc/guest_home_bloc.dart';
import '../../domain/bloc/guest_home_event.dart';
import '../../domain/bloc/guest_home_state.dart';
import 'package:bf_stay/shared/widgets/booking_access_lost_gate.dart';

/// Pantalla principal del huesped
class GuestHomeScreen extends StatelessWidget {
  const GuestHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        // Mientras carga la autenticacion, mostrar loading
        if (state is AuthLoading || state is AuthInitial) {
          return Scaffold(
            backgroundColor: AppColors.getSurfaceColor(context),
            body: SafeArea(
              child: Center(
                child: CircularProgressIndicator(color: AppColors.gold),
              ),
            ),
          );
        }

        final user = state is AuthAuthenticated ? state.user : null;
        debugPrint(
          '🏠 [GuestHomeScreen] AuthState: ${state.runtimeType}, user?.bookingId: "${user?.bookingId}"',
        );

        // Si no hay usuario autenticado, no mostrar nada (deberia redirigir a login)
        if (user == null) {
          return Scaffold(
            backgroundColor: AppColors.getSurfaceColor(context),
            body: SafeArea(
              child: Center(
                child: Text(S.of(context).guest_home_not_authenticated),
              ),
            ),
          );
        }

        // Obtener estado del check-in
        final checkinStatus = user.checkinStatus;
        final checkinRejectionReason = user.checkinRejectionReason;
        final isCheckinValidated = checkinStatus == 'validated';
        final isCheckinSubmitted = checkinStatus == 'submitted';

        return BlocProvider(
          // El refresco de sesión ya no reconstruye la pantalla: si cambia la
          // reserva o el usuario, la clave fuerza a recrear el bloc y recargar.
          key: ValueKey('${user.id}_${user.bookingId}'),
          create: (context) =>
              GuestHomeBloc(repository: getIt<AdminPanelRepository>())
                ..add(GuestHomeLoadBooking(user.bookingId ?? ''))
                ..add(GuestHomeLoadNotifications(user.id)),
          child: _CheckinRealtimeRefresher(
            bookingId: user.bookingId,
            userId: user.id,
            child: PopScope(
              canPop: false,
            onPopInvokedWithResult: (didPop, result) async {
              if (didPop) return;
              await ExitConfirmationDialog.show(context);
            },
            child: Scaffold(
              backgroundColor: AppColors.getSurfaceColor(context),
              body: SafeArea(
                child: ResponsiveContent(
                  child: Builder(
                    builder: (innerContext) {
                      return RefreshIndicator(
                        onRefresh: () async {
                          // Refrescar datos de la reserva y estado del usuario.
                          // La sesión se verifica siempre, aunque no haya
                          // reserva: es lo que permite recuperarla si se perdió.
                          final bookingId = user.bookingId;
                          if (bookingId != null && bookingId.isNotEmpty) {
                            innerContext.read<GuestHomeBloc>().add(
                              GuestHomeRefreshBooking(bookingId),
                            );
                          }
                          innerContext.read<AuthBloc>().add(
                            const AuthCheckRequested(),
                          );
                        },
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.symmetric(
                            vertical: innerContext.responsive(
                              mobile: AppTheme.spacing24,
                              tablet: AppTheme.spacing32,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Header con saludo
                              _buildHeader(innerContext, user),
                              SizedBox(
                                height: innerContext.responsive(
                                  mobile: AppTheme.spacing24,
                                  tablet: AppTheme.spacing32,
                                ),
                              ),

                              // Tu Estancia - con datos reales del BLoC
                              _buildSectionTitle(
                                innerContext,
                                S.of(innerContext).guest_home_your_stay,
                              ),
                              const SizedBox(height: AppTheme.spacing16),
                              const _StayInfoCard(),
                              SizedBox(
                                height: innerContext.responsive(
                                  mobile: AppTheme.spacing24,
                                  tablet: AppTheme.spacing32,
                                ),
                              ),

                              // Status message basado en el estado - Solo si NO esta validado
                              if (!isCheckinValidated) ...[
                                _buildStatusBanner(
                                  innerContext,
                                  checkinStatus,
                                  checkinRejectionReason,
                                  user.checkinCancellationReason,
                                  isDepositPending:
                                      user.depositStatus.isPending,
                                ),
                                const SizedBox(height: AppTheme.spacing16),
                              ],

                              // Quick actions
                              _buildSectionTitle(
                                innerContext,
                                S.of(innerContext).guest_home_quick_actions,
                              ),
                              const SizedBox(height: AppTheme.spacing16),
                              BlocBuilder<GuestHomeBloc, GuestHomeState>(
                                builder: (context, state) {
                                  // Solo obtener unitName, unitType y unitId si el estado es GuestHomeLoaded
                                  // Si esta cargando, usar null (se mostrara loading en _StayInfoCard)
                                  final unitName = state is GuestHomeLoaded
                                      ? state.booking.unitName
                                      : null;
                                  final unitType = state is GuestHomeLoaded
                                      ? state.booking.unitType
                                      : UnitType.apartment;
                                  final unitId = state is GuestHomeLoaded
                                      ? state.booking.unitId
                                      : null;
                                  // Si esta cargando, no llamar a UnitImageHelper todavia
                                  if (state is GuestHomeInitial ||
                                      state is GuestHomeLoading) {
                                    return _buildQuickActions(
                                      context,
                                      isCheckinValidated,
                                      isCheckinSubmitted,
                                      user.bookingId,
                                      null,
                                      UnitType.apartment,
                                      null,
                                    );
                                  }
                                  return _buildQuickActions(
                                    context,
                                    isCheckinValidated,
                                    isCheckinSubmitted,
                                    user.bookingId,
                                    unitName,
                                    unitType,
                                    unitId,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            ),
          ),
        );
      },
    );
  }

  /// Banner de estado que muestra informacion segun el estado del check-in
  Widget _buildStatusBanner(
    BuildContext context,
    String? checkinStatus,
    String? rejectionReason,
    String? cancellationReason, {
    bool isDepositPending = false,
  }) {
    final isDark = AppColors.isDarkMode(context);
    final s = S.of(context);

    // Estado validado - Acceso completo
    if (checkinStatus == 'validated') {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_outline,
                color: AppColors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.guest_home_welcome,
                    style: const TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.guest_home_stay_active_enjoy,
                    style: TextStyle(
                      color: AppColors.getTextSecondaryColor(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Estado submitted - Pendiente de validacion
    if (checkinStatus == 'submitted') {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceWithAlpha40 : AppColors.gray200,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.gold, width: 2),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: AppColors.info,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.hourglass_empty,
                color: AppColors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.guest_home_pending_validation,
                    style: const TextStyle(
                      color: AppColors.info,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    // Con fianza pendiente se le recuerda por qué no avanza,
                    // sin mostrar el enlace ni ningún dato de acceso
                    isDepositPending
                        ? s.guest_home_deposit_pending
                        : s.guest_home_checkin_sent_waiting,
                    style: TextStyle(
                      color: AppColors.getTextSecondaryColor(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Estado rejected - Rechazado (puede corregir)
    if (checkinStatus == 'rejected') {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: AppColors.error,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.error_outline,
                    color: AppColors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.guest_home_checkin_rejected,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.guest_home_correct_errors_resend,
                        style: TextStyle(
                          color: AppColors.getTextSecondaryColor(context),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // Mostrar motivo del rechazo si existe
            if (rejectionReason != null && rejectionReason.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.blackWithAlpha30
                      : AppColors.whiteWithAlpha90,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: AppColors.error,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          s.guest_home_rejection_reason,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      rejectionReason,
                      style: TextStyle(
                        color: AppColors.getTextPrimaryColor(context),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Estado cancelled - Reserva cancelada (NO permite corregir)
    if (checkinStatus == 'cancelled') {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: AppColors.error,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.block,
                    color: AppColors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.guest_home_booking_cancelled,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.guest_home_booking_cancelled_message,
                        style: TextStyle(
                          color: AppColors.getTextSecondaryColor(context),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // Mostrar motivo de la cancelacion si existe
            if (cancellationReason != null &&
                cancellationReason.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.blackWithAlpha30
                      : AppColors.whiteWithAlpha90,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: AppColors.error,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          s.guest_home_cancellation_reason,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      cancellationReason,
                      style: TextStyle(
                        color: AppColors.getTextPrimaryColor(context),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            // Anadir aviso de contacto
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.phone, color: AppColors.gold, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    s.guest_home_contact_reception,
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w500,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Estado por defecto - Check-in pendiente
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: AppColors.warning,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.pending_actions,
              color: AppColors.black,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.guest_home_checkin_pending,
                  style: const TextStyle(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.guest_home_complete_checkin_access,
                  style: TextStyle(
                    color: AppColors.getTextSecondaryColor(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, user) {
    final avatarSize = context.responsive<double>(mobile: 48.0, tablet: 56.0);
    final fontSize = context.responsive<double>(mobile: 16.0, tablet: 20.0);
    final s = S.of(context);

    return Row(
      children: [
        // Avatar
        Container(
          width: avatarSize,
          height: avatarSize,
          decoration: BoxDecoration(
            gradient: AppColors.goldGradient,
            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
          ),
          child: Center(
            child: Text(
              user?.initials ?? 'G',
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
                color: AppColors.black,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppTheme.spacing16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user?.displayName != null && user!.displayName.isNotEmpty
                    ? s.guest_home_hello_name(user.displayName)
                    : s.guest_home_welcome,
                style: TextStyle(
                  fontSize: ResponsiveFontSize.titleLarge(context),
                  fontWeight: FontWeight.bold,
                  color: AppColors.getTextPrimaryColor(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                s.guest_home_welcome_stay,
                style: TextStyle(
                  fontSize: ResponsiveFontSize.bodyMedium(context),
                  color: AppColors.getTextSecondaryColor(context),
                ),
              ),
            ],
          ),
        ),
        // Notification bell
        BlocBuilder<GuestHomeBloc, GuestHomeState>(
          buildWhen: (prev, curr) => curr is GuestHomeLoaded,
          builder: (context, state) {
            final unreadCount = state is GuestHomeLoaded
                ? state.unreadNotificationsCount
                : 0;
            return Stack(
              children: [
                IconButton(
                  onPressed: () => context.go('/guest/notifications'),
                  icon: Icon(
                    Icons.notifications_outlined,
                    color: AppColors.getTextSecondaryColor(context),
                  ),
                ),
                if (unreadCount > 0)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        unreadCount > 99 ? '99+' : '$unreadCount',
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        // Settings button
        IconButton(
          onPressed: () => context.go('/guest/settings'),
          icon: Icon(
            Icons.settings_outlined,
            color: AppColors.getTextSecondaryColor(context),
          ),
        ),
        // Logout button
        IconButton(
          onPressed: () async {
            final confirmed = await LogoutConfirmationDialog.show(context);
            if (confirmed && context.mounted) {
              context.read<AuthBloc>().add(const AuthLogoutRequested());
            }
          },
          icon: const Icon(Icons.logout_outlined),
          color: AppColors.getTextSecondaryColor(context),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: ResponsiveFontSize.titleMedium(context),
        fontWeight: FontWeight.w600,
        color: AppColors.getTextPrimaryColor(context),
      ),
    );
  }

  Widget _buildQuickActions(
    BuildContext context,
    bool isCheckinValidated,
    bool isCheckinSubmitted,
    String? bookingId,
    String? unitName,
    UnitType unitType,
    String? unitId,
  ) {
    // Si esta submitted, el check-in esta deshabilitado (ya enviado)
    final canDoCheckin = !isCheckinSubmitted && !isCheckinValidated;
    // Obtener imagen dinamica del alojamiento
    final accommodationImagePath = UnitImageHelper.getLocalImagePath(unitName);
    // Determinar si es hotel para mostrar Registro Fisico
    final isHotel = unitType == UnitType.hotelRoom;
    final s = S.of(context);

    // Si NO esta validado: Check-in, Chat, Pack Romantico y Registro Fisico
    if (!isCheckinValidated) {
      return Column(
        children: [
          // Primera fila: Check-in y Chat
          Row(
            children: [
              Expanded(
                child: _ServiceCard(
                  icon: Icons.fact_check_outlined,
                  title: s.guest_home_checkin,
                  imagePath: 'assets/images/checkin.png',
                  onTap: canDoCheckin && bookingId != null
                      ? () => context.go('/guest/checkin/$bookingId')
                      : null,
                ),
              ),
              const SizedBox(width: AppTheme.spacing8),
              Expanded(
                child: _ServiceCard(
                  icon: Icons.chat_bubble_outline,
                  title: s.guest_home_chat,
                  imagePath: 'assets/images/chat.png',
                  onTap: () => context.go('/guest/chat'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spacing8),
          // Segunda fila: Pack Romantico y (Registro Fisico solo si es hotel)
          Row(
            children: [
              Expanded(
                child: _ServiceCard(
                  icon: Icons.favorite_outline,
                  title: s.guest_home_romantic_pack,
                  imagePath: 'assets/images/pack_romantico.png',
                  onTap: () => context.go('/guest/romantic-pack'),
                ),
              ),
              // Solo mostrar Registro Fisico si es hotel
              if (isHotel) ...[
                const SizedBox(width: AppTheme.spacing8),
                Expanded(
                  child: _ServiceCard(
                    icon: Icons.assignment_outlined,
                    title: s.guest_home_physical_registration,
                    imagePath: 'assets/images/registro_fisico.png',
                    onTap: () => context.go('/guest/physical-registration'),
                  ),
                ),
              ],
            ],
          ),
        ],
      );
    }

    // Si esta validado: Grid de 3 columnas con todos los servicios
    final services = <_ServiceItem>[
      _ServiceItem(
        icon: Icons.home_outlined,
        title: s.guest_home_my_accommodation,
        imagePath: accommodationImagePath,
        onTap: () => context.push('/guest/my-accommodation'),
      ),
      _ServiceItem(
        icon: Icons.rule_outlined,
        title: s.guest_home_rules,
        imagePath: 'assets/images/normas.png',
        onTap: bookingId != null
            ? () => context.push('/guest/normas/$bookingId')
            : null,
      ),
      _ServiceItem(
        icon: Icons.info_outline,
        title: s.guest_home_instructions,
        imagePath: 'assets/images/servicios.png',
        onTap: () => context.push('/guest/access-instructions'),
      ),
      _ServiceItem(
        icon: Icons.chat_bubble_outline,
        title: s.guest_home_chat,
        imagePath: 'assets/images/chat.png',
        onTap: () => context.go('/guest/chat'),
      ),
      _ServiceItem(
        icon: Icons.book_outlined,
        title: s.guest_home_guide,
        imagePath: 'assets/images/info.png',
        onTap: () => context.go('/guest/guide'),
      ),
      _ServiceItem(
        icon: Icons.logout_outlined,
        title: s.guest_home_checkout,
        imagePath: 'assets/images/checkout.png',
        onTap: bookingId != null
            ? () => context.go('/guest/checkout/$bookingId')
            : null,
      ),
      // Nuevas acciones al final
      _ServiceItem(
        icon: Icons.apartment_outlined,
        title: s.guest_home_accommodations,
        imagePath: 'assets/images/alojamiento.png',
        onTap: () => context.go('/guest/alojamientos'),
      ),
      _ServiceItem(
        icon: Icons.local_parking_outlined,
        title: s.guest_home_parkings,
        imagePath: 'assets/images/parking.png',
        onTap: unitId != null
            ? () => context.go('/guest/parkings/$unitId')
            : null,
      ),
      _ServiceItem(
        icon: Icons.explore_outlined,
        title: s.guest_home_what_to_see,
        imagePath: 'assets/images/quever.png',
        onTap: () => context.go('/guest/que-ver'),
      ),
      // Pack Romantico (siempre disponible)
      _ServiceItem(
        icon: Icons.favorite_outline,
        title: s.guest_home_romantic_pack,
        imagePath: 'assets/images/pack_romantico.png',
        onTap: () => context.go('/guest/romantic-pack'),
      ),
      // Registro Fisico solo para hoteles
      if (isHotel)
        _ServiceItem(
          icon: Icons.assignment_outlined,
          title: s.guest_home_physical_registration,
          imagePath: 'assets/images/registro_fisico.png',
          onTap: () => context.go('/guest/physical-registration'),
        ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 4,
        childAspectRatio: 0.8,
      ),
      itemCount: services.length,
      itemBuilder: (context, index) {
        final service = services[index];
        return _ServiceCard(
          icon: service.icon,
          title: service.title,
          imagePath: service.imagePath,
          onTap: service.onTap,
        );
      },
    );
  }
}

/// Widget para mostrar la informacion de la estancia usando el BLoC
class _StayInfoCard extends StatelessWidget {
  const _StayInfoCard();

  /// Obtiene la ruta de la imagen local para una unidad
  String? _getLocalImagePath(String? unitName) {
    return UnitImageHelper.getLocalImagePath(unitName);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GuestHomeBloc, GuestHomeState>(
      builder: (context, state) {
        if (state is GuestHomeLoading) {
          return _buildLoadingCard(context);
        }

        if (state is GuestHomeError) {
          return BookingAccessLostGate(
            error: state.message,
            child: _buildErrorCard(context, state.message),
          );
        }

        if (state is GuestHomeNoBooking) {
          return _buildErrorCard(context, S.of(context).guest_home_no_booking);
        }

        if (state is GuestHomeLoaded) {
          return _buildBookingCard(context, state.booking, state.isRefreshing);
        }

        return _buildLoadingCard(context);
      },
    );
  }

  Widget _buildLoadingCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: AppColors.getBorderColor(context)),
      ),
      child: const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.gold,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard(BuildContext context, String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: AppColors.getBorderColor(context)),
      ),
      child: Center(
        child: Text(
          message,
          style: TextStyle(
            color: AppColors.getTextSecondaryColor(context),
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildBookingCard(BuildContext context, booking, bool isRefreshing) {
    final dateFormat = DateFormat('d MMM');
    final checkInStr = dateFormat.format(booking.checkInDate);
    final checkOutStr = dateFormat.format(booking.checkOutDate);
    final nights = booking.stayDurationNights;
    final imagePath = _getLocalImagePath(booking.unitName);
    final s = S.of(context);

    return Container(
      padding: EdgeInsets.all(
        context.responsive(
          mobile: AppTheme.spacing16,
          tablet: AppTheme.spacing24,
        ),
      ),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: AppColors.gold, width: 1.5),
        boxShadow: context.isDesktop
            ? [
                BoxShadow(
                  color: AppColors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Column(
        children: [
          // Header con nombre de unidad y propiedad
          Row(
            children: [
              // Foto del alojamiento o icono como fallback
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: imagePath != null
                    ? Image.asset(
                        imagePath,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        // Miniatura de 44 px: los assets de alojamiento son fotos de varios
                        // miles de píxeles de ancho.
                        cacheWidth: ImageDecodeSize.forLogical(context, 44),
                        cacheHeight: ImageDecodeSize.forLogical(context, 44),
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 44,
                          height: 44,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.gold,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.home_outlined,
                            color: AppColors.black,
                            size: 24,
                          ),
                        ),
                      )
                    : Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.home_outlined,
                          color: AppColors.black,
                          size: 24,
                        ),
                      ),
              ),
              const SizedBox(width: AppTheme.spacing12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            booking.hasMultipleUnits && booking.units.isNotEmpty
                                ? booking.units.map((u) => u.name).join(' · ')
                                : booking.hasMultipleUnits
                                ? s.guest_home_rooms_count(booking.totalUnits)
                                : booking.unitName.isNotEmpty
                                ? booking.unitName
                                : s.guest_home_accommodation,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (booking.hasMultipleUnits) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.gold,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '×${booking.totalUnits}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.black,
                              ),
                            ),
                          ),
                        ],
                        if (isRefreshing) ...[
                          const SizedBox(width: 8),
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.gold,
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      booking.propertyName.isNotEmpty
                          ? booking.propertyName
                          : 'BF Stay',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.getTextSecondaryColor(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(
            height: AppTheme.spacing24,
            color: AppColors.getBorderColor(context),
          ),
          // Info items: Check-in, Check-out, Noches, Huespedes
          Row(
            children: [
              Expanded(
                child: _StayInfoItem(
                  icon: Icons.login,
                  label: s.guest_home_checkin,
                  value: checkInStr,
                ),
              ),
              Expanded(
                child: _StayInfoItem(
                  icon: Icons.logout,
                  label: s.guest_home_checkout,
                  value: checkOutStr,
                ),
              ),
              Expanded(
                child: _StayInfoItem(
                  icon: Icons.bed_outlined,
                  label: s.guest_home_nights(nights),
                  value: '$nights',
                ),
              ),
              Expanded(
                child: _StayInfoItem(
                  icon: Icons.people_outline,
                  label: s.guest_home_guests,
                  value: '${booking.numGuests}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Widget para cada item de informacion de estancia
class _StayInfoItem extends StatelessWidget {
  const _StayInfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: AppColors.black),
        ),
        const SizedBox(height: AppTheme.spacing8),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: AppColors.getTextSecondaryColor(context),
          ),
        ),
      ],
    );
  }
}

/// Modelo para los items de servicio
class _ServiceItem {
  const _ServiceItem({
    required this.icon,
    required this.title,
    this.imagePath,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? imagePath;
  final VoidCallback? onTap;
}

/// Widget para las tarjetas de servicio con imagen y texto debajo
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.icon,
    required this.title,
    this.imagePath,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? imagePath;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Opacity(
        opacity: isEnabled ? 1.0 : 0.5,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Contenedor con imagen o gradiente
            Flexible(
              child: AspectRatio(
                aspectRatio: 1.0,
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.gold, width: 1.5),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10.5),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: imagePath == null
                            ? LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [AppColors.gold, AppColors.goldLight],
                              )
                            : null,
                      ),
                      child: imagePath != null
                          ? Image.asset(imagePath!, fit: BoxFit.cover)
                          : Icon(icon, color: AppColors.black, size: 32),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            // Titulo debajo del recuadro
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: isEnabled
                    ? AppColors.getTextPrimaryColor(context)
                    : AppColors.getTextSecondaryColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Escucha en tiempo real los cambios de estado del check-in del huésped y
/// refresca la home al instante, sin necesidad de cerrar/abrir la app.
///
/// Combina dos fuentes:
///  1. Realtime de Supabase sobre `checkins` (filtrado por `booking_id`), para
///     el caso en que el admin valida mientras la app está abierta.
///  2. [NotificationRefreshBus], alimentado por el push FCM, para cubrir el caso
///     background→abrir (al tocar la notificación).
///
/// Ante un cambio relevante dispara [AuthCheckRequested] (refresca
/// `user.checkinStatus`, del que depende toda la pantalla), además de recargar
/// la reserva y las notificaciones.
class _CheckinRealtimeRefresher extends StatefulWidget {
  const _CheckinRealtimeRefresher({
    required this.bookingId,
    required this.userId,
    required this.child,
  });

  final String? bookingId;
  final String userId;
  final Widget child;

  @override
  State<_CheckinRealtimeRefresher> createState() =>
      _CheckinRealtimeRefresherState();
}

class _CheckinRealtimeRefresherState extends State<_CheckinRealtimeRefresher> {
  StreamSubscription<List<Map<String, dynamic>>>? _checkinSubscription;
  StreamSubscription<String>? _fcmSubscription;

  /// Último estado conocido del check-in. Se usa para ignorar la emisión
  /// inicial del stream (estado actual al suscribir) y los cambios que no
  /// alteran el estado.
  String? _lastStatus;

  @override
  void initState() {
    super.initState();
    _subscribeToCheckin();
    _subscribeToFcm();
  }

  void _subscribeToCheckin() {
    final bookingId = widget.bookingId;
    if (bookingId == null || bookingId.isEmpty) return;

    _checkinSubscription = Supabase.instance.client
        .from('checkins')
        .stream(primaryKey: ['id'])
        .eq('booking_id', bookingId)
        .listen((rows) {
          if (rows.isEmpty) return;
          final status = rows.first['status'] as String?;
          if (status == null) return;

          // Ignorar la primera emisión (estado actual al suscribir).
          if (_lastStatus == null) {
            _lastStatus = status;
            return;
          }
          if (status == _lastStatus) return;

          _lastStatus = status;
          debugPrint('🔔 [HomeRefresher] Cambio de estado check-in: $status');
          _refresh();
        }, onError: (Object error) {
          debugPrint('❌ [HomeRefresher] Error en stream de check-in: $error');
        });
  }

  void _subscribeToFcm() {
    _fcmSubscription =
        NotificationRefreshBus.instance.stream.listen((type) {
      // Solo refrescar ante notificaciones relacionadas con el check-in, para
      // no provocar recargas por otros tipos (p. ej. mensajes de chat).
      if (type.startsWith('checkin')) {
        debugPrint('🔔 [HomeRefresher] Push de check-in recibido: $type');
        _refresh();
      }
    });
  }

  void _refresh() {
    if (!mounted) return;
    context.read<AuthBloc>().add(const AuthCheckRequested());

    final bookingId = widget.bookingId;
    if (bookingId != null && bookingId.isNotEmpty) {
      context.read<GuestHomeBloc>().add(GuestHomeRefreshBooking(bookingId));
    }
    context.read<GuestHomeBloc>().add(GuestHomeLoadNotifications(widget.userId));
  }

  @override
  void dispose() {
    _checkinSubscription?.cancel();
    _fcmSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
