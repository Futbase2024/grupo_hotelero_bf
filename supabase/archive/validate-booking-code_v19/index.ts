import { createClient } from 'jsr:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (req: Request) => {
  // Handle CORS preflight
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405, headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  }

  try {
    const body = await req.json();
    const { email, code } = body;

    // ── Validaciones básicas de formato ──────────────────────────
    if (!email || !code) {
      return json({ error: 'missing_fields', message: 'email y code son requeridos' }, 422, corsHeaders);
    }

    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(email)) {
      return json({ error: 'invalid_email', message: 'Formato de email inválido' }, 422, corsHeaders);
    }

    const codeRegex = /^BF-[A-Z0-9]{4}-[A-Z0-9]{4}$/i;
    if (!codeRegex.test(code)) {
      return json({ error: 'invalid_code_format', message: 'Formato de código inválido. Debe ser BF-XXXX-XXXX' }, 422, corsHeaders);
    }

    const normalizedCode = code.toUpperCase().trim();
    const normalizedEmail = email.toLowerCase().trim();

    // ── Cliente admin (bypassa RLS para operaciones de auth) ──────
    const supabaseAdmin = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
      { auth: { autoRefreshToken: false, persistSession: false } }
    );

    // ── 1. Buscar la reserva por código ───────────────────────────
    const { data: booking, error: bookingError } = await supabaseAdmin
      .from('bookings')
      .select(`
        id, booking_code, status, num_guests,
        checkin_date, checkout_date,
        unit_id, property_id,
        primary_guest_user_id, code_first_used_at,
        last_name,
        units ( name, address_line1, city ),
        properties ( name )
      `)
      .eq('booking_code', normalizedCode)
      .single();

    if (bookingError || !booking) {
      return json({ error: 'code_not_found', message: 'Código no encontrado' }, 404, corsHeaders);
    }

    // ── 2. Verificar estado de la reserva ─────────────────────────
    if (booking.status === 'cancelled') {
      return json({ error: 'code_expired', message: 'Esta reserva ha sido cancelada' }, 410, corsHeaders);
    }

    if (booking.status === 'checked_out') {
      return json({ error: 'code_expired', message: 'Esta reserva ya ha finalizado' }, 410, corsHeaders);
    }

    // ── 3. Verificar o crear el usuario en auth ───────────────────
    let userId: string;
    let isNewUser = false;

    // Buscar si ya existe un usuario con ese email
    const { data: existingUsers } = await supabaseAdmin.auth.admin.listUsers();
    const existingUser = existingUsers?.users?.find(
      (u) => u.email?.toLowerCase() === normalizedEmail
    );

    if (existingUser) {
      userId = existingUser.id;

      // Si la reserva ya tiene un primary_guest asignado y NO es este usuario → email incorrecto
      if (
        booking.primary_guest_user_id &&
        booking.primary_guest_user_id !== userId
      ) {
        return json({ error: 'email_mismatch', message: 'El correo no coincide con esta reserva' }, 403, corsHeaders);
      }
    } else {
      // Crear nuevo usuario con email + contraseña temporal (el código BF como pass inicial)
      // El usuario nunca usará esta contraseña directamente; la sesión se maneja por token
      const { data: newUser, error: createError } = await supabaseAdmin.auth.admin.createUser({
        email: normalizedEmail,
        password: crypto.randomUUID(), // contraseña aleatoria, el huésped nunca la sabrá
        email_confirm: true,           // skip email confirmation
        user_metadata: {
          role: 'guest',
          booking_code: normalizedCode,
        },
      });

      if (createError || !newUser.user) {
        console.error('Error creando usuario:', createError);
        return json({ error: 'server_error', message: 'Error interno al crear sesión' }, 500, corsHeaders);
      }

      userId = newUser.user.id;
      isNewUser = true;
    }

    // ── 4. Asignar rol 'guest' si no lo tiene ─────────────────────
    await supabaseAdmin
      .from('user_roles')
      .upsert(
        { user_id: userId, role: 'guest', property_id: booking.property_id },
        { onConflict: 'user_id' }
      );

    // ── 5. Vincular usuario a la reserva y registrar primer uso ───
    const updatePayload: Record<string, unknown> = {
      primary_guest_user_id: userId,
    };
    if (!booking.code_first_used_at) {
      updatePayload.code_first_used_at = new Date().toISOString();
    }

    await supabaseAdmin
      .from('bookings')
      .update(updatePayload)
      .eq('id', booking.id);

    // ── 6. Crear registro checkin en draft si no existe ───────────
    const { data: existingCheckin } = await supabaseAdmin
      .from('checkins')
      .select('id, status')
      .eq('booking_id', booking.id)
      .single();

    if (!existingCheckin) {
      await supabaseAdmin
        .from('checkins')
        .insert({ booking_id: booking.id, status: 'draft' });
    }

    // ── 7. Generar sesión (token de acceso) para el usuario ───────
    const { data: session, error: sessionError } = await supabaseAdmin.auth.admin.generateLink({
      type: 'magiclink',
      email: normalizedEmail,
    });

    if (sessionError || !session) {
      console.error('Error generando sesión:', sessionError);
      return json({ error: 'server_error', message: 'Error al generar sesión' }, 500, corsHeaders);
    }

    // Crear una sesión real intercambiando el token del magic link
    const verifyUrl = new URL(session.properties?.action_link ?? '');
    const token_hash = verifyUrl.searchParams.get('token_hash') ?? '';

    const { data: verifiedSession, error: verifyError } = await supabaseAdmin.auth.verifyOtp({
      type: 'magiclink',
      token_hash,
    });

    if (verifyError || !verifiedSession?.session) {
      // Fallback: devolver link de magic link para que el cliente lo intercambie
      console.warn('verifyOtp falló, usando fallback magic link');
    }

    // ── 8. Determinar rol para routing en el cliente ──────────────
    const { data: roleData } = await supabaseAdmin
      .from('user_roles')
      .select('role')
      .eq('user_id', userId)
      .single();

    const role = roleData?.role ?? 'guest';

    // ── 9. Respuesta exitosa ──────────────────────────────────────
    const responsePayload = {
      success: true,
      role,
      is_new_user: isNewUser,
      session: verifiedSession?.session
        ? {
            access_token: verifiedSession.session.access_token,
            refresh_token: verifiedSession.session.refresh_token,
            expires_in: verifiedSession.session.expires_in,
          }
        : null,
      magic_link: !verifiedSession?.session ? session.properties?.action_link : null,
      booking: {
        id: booking.id,
        booking_code: booking.booking_code,
        status: booking.status,
        checkin_date: booking.checkin_date,
        checkout_date: booking.checkout_date,
        num_guests: booking.num_guests,
        unit_id: booking.unit_id,
        property_id: booking.property_id,
        unit_name: (booking.units as { name: string })?.name ?? null,
        property_name: (booking.properties as { name: string })?.name ?? null,
      },
    };

    return json(responsePayload, 200, corsHeaders);

  } catch (err) {
    console.error('Error inesperado:', err);
    return json({ error: 'server_error', message: 'Error interno del servidor' }, 500, corsHeaders);
  }
});

// Helper para respuestas JSON
function json(data: unknown, status: number, headers: Record<string, string>) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...headers, 'Content-Type': 'application/json' },
  });
}
