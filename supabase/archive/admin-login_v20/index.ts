import { createClient } from 'jsr:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return json({ error: 'method_not_allowed' }, 405, corsHeaders);

  try {
    const { email, password } = await req.json();

    if (!email || !password) {
      return json({ error: 'missing_fields', message: 'email y password son requeridos' }, 422, corsHeaders);
    }

    const supabaseAdmin = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
      { auth: { autoRefreshToken: false, persistSession: false } }
    );

    // ── 1. Autenticar con email + password ─────────────────────
    // Usamos el cliente público (anon key) para el login real
    const supabaseAnon = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_ANON_KEY')!,
    );

    const { data: authData, error: authError } = await supabaseAnon.auth.signInWithPassword({
      email: email.toLowerCase().trim(),
      password,
    });

    if (authError || !authData.session) {
      return json({
        error: 'invalid_credentials',
        message: 'Email o contraseña incorrectos',
      }, 401, corsHeaders);
    }

    const userId = authData.user.id;

    // ── 2. Verificar que el usuario tiene rol admin o staff ───────
    const { data: roleData, error: roleError } = await supabaseAdmin
      .from('user_roles')
      .select('role, property_id')
      .eq('user_id', userId)
      .single();

    if (roleError || !roleData) {
      return json({
        error: 'unauthorized',
        message: 'Este usuario no tiene acceso al panel de administración',
      }, 403, corsHeaders);
    }

    if (!['admin', 'staff'].includes(roleData.role)) {
      return json({
        error: 'unauthorized',
        message: 'No tienes permisos para acceder a este panel',
      }, 403, corsHeaders);
    }

    // ── 3. Obtener datos de la propiedad asignada ───────────────
    let properties = [];
    if (roleData.role === 'admin') {
      // Admin ve TODAS las propiedades
      const { data } = await supabaseAdmin
        .from('properties')
        .select('id, name, city, country')
        .order('name');
      properties = data ?? [];
    } else {
      // Staff solo ve su propiedad asignada
      const { data } = await supabaseAdmin
        .from('properties')
        .select('id, name, city, country')
        .eq('id', roleData.property_id)
        .single();
      if (data) properties = [data];
    }

    // ── 4. Obtener resumen del dashboard ───────────────────────
    const propertyIds = properties.map((p: { id: string }) => p.id);

    // Check-ins pendientes de validar
    const { count: pendingCheckins } = await supabaseAdmin
      .from('checkins')
      .select('id', { count: 'exact', head: true })
      .eq('status', 'submitted');

    // Reservas confirmadas hoy o próximas 7 días
    const today = new Date().toISOString().split('T')[0];
    const in7days = new Date(Date.now() + 7 * 86400000).toISOString().split('T')[0];
    const { count: upcomingCheckins } = await supabaseAdmin
      .from('bookings')
      .select('id', { count: 'exact', head: true })
      .eq('status', 'confirmed')
      .gte('checkin_date', today)
      .lte('checkin_date', in7days)
      .in('property_id', propertyIds);

    // Notificaciones no leídas
    const { count: unreadNotifications } = await supabaseAdmin
      .from('staff_notifications')
      .select('id', { count: 'exact', head: true })
      .eq('is_read', false)
      .in('property_id', propertyIds);

    // ── 5. Respuesta ─────────────────────────────────────────
    return json({
      success: true,
      role: roleData.role,
      session: {
        access_token:  authData.session.access_token,
        refresh_token: authData.session.refresh_token,
        expires_in:    authData.session.expires_in,
      },
      user: {
        id:    userId,
        email: authData.user.email,
        name:  authData.user.user_metadata?.full_name ?? null,
      },
      properties,
      dashboard_summary: {
        pending_checkins:     pendingCheckins ?? 0,
        upcoming_checkins:    upcomingCheckins ?? 0,
        unread_notifications: unreadNotifications ?? 0,
      },
    }, 200, corsHeaders);

  } catch (err) {
    console.error('admin-login error:', err);
    return json({ error: 'server_error', message: 'Error interno del servidor' }, 500, corsHeaders);
  }
});

function json(data: unknown, status: number, headers: Record<string, string>) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...headers, 'Content-Type': 'application/json' },
  });
}
