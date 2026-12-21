# Plan: hook "Before User Created" (cerrar el alta con email)

> Estado: **preparado, sin aplicar** (2026-12-21).
> Migración: `supabase/migrations/20261221100000_before_user_created_hook.sql` (+ ROLLBACK).

## Por qué

R10 está cerrado (fase 1, app y web 1.0.56, fase 3: 0 cuentas aceptan la contraseña común).
Pero `/auth/v1/signup` sigue abierto: con la anon key, que es pública, cualquiera puede crear
cuentas con email y contraseña. Desde la 1.0.56 ninguna versión publicada las necesita.
No se puede desactivar "Allow new users to sign up" en el panel, porque eso también corta
`signInAnonymously()`, que es como entran todos los huéspedes.

## Situación medida (2026-12-21, solo lectura)

- Proveedores en `auth.identities`: solo `email`. No hay OAuth, SSO ni teléfono (0 usuarios con
  teléfono).
- Últimos 30 días: 247 altas anónimas y 136 con email. La última con email es del
  2026-12-20 17:46, con la app antigua; desde la 1.0.56 obligatoria no hay ninguna.
- Staff: 1 admin. En el código no se crea ningún usuario con email (`lib/` y
  `supabase/functions` solo usan `signInAnonymously`; no hay `createUser` ni `inviteUserByEmail`).
  El staff se crea desde el panel de Supabase.
- No existe todavía ninguna función de hook.

## Qué deja pasar y qué rechaza

| Alta | Ejemplo | Resultado |
|---|---|---|
| Anónima (`is_anonymous = true`) | `signInAnonymously()` de la app y de la web | ✅ pasa |
| Email en `private.signup_allowlist`, no caducado | staff creado en el panel o invitado | ✅ pasa |
| Email/contraseña por `/signup` | app ≤1.0.54 sin actualizar, scripts | ❌ 403 |
| Magic link / OTP que crearía usuario | `signInWithOtp` con email nuevo | ❌ 403 |
| Teléfono, OAuth, SSO (no se usan) | — | ❌ 403 |
| Staff/invitación sin apuntar antes en la lista | "Add user" / "Invite" del panel | ❌ 403 si el hook se ejecuta en esa vía (**a comprobar en la prueba 4**) |

No afecta a los usuarios que ya existen: login, refresh y cambio de contraseña no crean usuario.

**Procedimiento para dar de alta staff** con el hook activo:
```sql
insert into private.signup_allowlist (email, reason)
values ('persona@dominio.com', 'staff recepción');   -- caduca en 7 días
```
Después, se crea el usuario en el panel (o se le invita) y se le asigna el rol en `user_roles`.

**Fuera del alcance del hook:** un usuario anónimo que se convierte en permanente con
`updateUser({email, password})`. Eso no crea un usuario nuevo, así que este hook no lo ve. La app
no lo hace, pero la API lo permite. Lo apunto como riesgo residual: un anónimo puede ponerse
email y contraseña, pero sigue teniendo solo lo suyo y no gana acceso a nada de otros. Se vigila
con la consulta de seguimiento del final.

## Diseño

- `public.hook_before_user_created(event jsonb)`: plpgsql, `STABLE`, `search_path ''`, no es
  `SECURITY DEFINER` (se ejecuta como `supabase_auth_admin`). `EXECUTE` revocado a
  `PUBLIC/anon/authenticated` y concedido solo a `supabase_auth_admin`. Va en `public` porque es
  donde el panel lista las funciones de hook; al no tener `EXECUTE` para la API, PostgREST no la
  puede llamar.
- `private.signup_allowlist(email, reason, created_at, expires_at)` con RLS, sin acceso para
  `anon/authenticated`, solo `SELECT` para `supabase_auth_admin` (más `USAGE` en `private`, que hoy
  no tiene, y solo para esa tabla).
- Mensaje de error (403): "El registro no está disponible. Para acceder a tu reserva, actualiza la
  app y entra con tu código de reserva."

## Pruebas antes de activarlo

**0. Aplicar la migración** (SQL Editor). Sin activar el hook no cambia nada.

**1. Función aislada (SQL Editor, solo lectura):**
```sql
select public.hook_before_user_created('{"metadata":{},"user":{"is_anonymous":true,"email":""}}');
-- esperado: {}
select public.hook_before_user_created('{"metadata":{},"user":{"is_anonymous":false,"email":"x@guest.booking.com"}}');
-- esperado: {"error":{"http_code":403,...}}
select public.hook_before_user_created('{"metadata":{},"user":{"is_anonymous":false,"email":"  X@Guest.Booking.com "}}');
-- esperado: 403 (normaliza mayúsculas y espacios)
select public.hook_before_user_created('{"metadata":{},"user":{"email":"y@z.com"}}');
-- esperado: 403 (sin is_anonymous = no anónimo)
```
Con la lista (dentro de una transacción que se deshace):
```sql
begin;
insert into private.signup_allowlist (email, reason) values ('prueba-hook@axnoria.com', 'prueba');
select public.hook_before_user_created('{"metadata":{},"user":{"is_anonymous":false,"email":"Prueba-Hook@axnoria.com"}}');  -- {}
update private.signup_allowlist set expires_at = now() - interval '1 minute';
select public.hook_before_user_created('{"metadata":{},"user":{"is_anonymous":false,"email":"prueba-hook@axnoria.com"}}');  -- 403
rollback;
```
Permisos:
```sql
select has_function_privilege('anon', 'public.hook_before_user_created(jsonb)', 'execute'),          -- false
       has_function_privilege('authenticated', 'public.hook_before_user_created(jsonb)', 'execute'), -- false
       has_function_privilege('supabase_auth_admin', 'public.hook_before_user_created(jsonb)', 'execute'), -- true
       has_table_privilege('authenticated', 'private.signup_allowlist', 'select');                   -- false
```

**2. Activar el hook** en Authentication > Hooks > Before User Created > Postgres >
`public.hook_before_user_created`. Hazlo en un momento tranquilo, sin llegadas inminentes. Para
deshacerlo basta con desactivarlo en el mismo sitio, y el efecto es inmediato.

**3. Pruebas por la API, justo después** (terminal; `ANON` = anon key):
```bash
URL=https://qwepisgdqlmqfxwqkztz.supabase.co
# a) anónimo -> 200 con access_token
curl -s -X POST "$URL/auth/v1/signup" -H "apikey: $ANON" -H "Content-Type: application/json" -d '{}' | jq '{ok: (.access_token != null), err: .msg}'
# b) email nuevo -> 403 con el mensaje del hook
curl -s -X POST "$URL/auth/v1/signup" -H "apikey: $ANON" -H "Content-Type: application/json" \
  -d '{"email":"prueba-hook-rechazo@axnoria.com","password":"'"$(openssl rand -hex 16)"'"}' | jq
```
Y en un móvil real con la 1.0.56, abrir una reserva con su código y entrar sin problemas; lo mismo
en `bf-stay.pages.dev`.

**4. Staff desde el panel:**
- 4a. "Add user" con un email **que no está** en la lista. Si da error, el hook también actúa en las
  altas del panel. Si lo crea, el panel no pasa por el hook: se apunta en el plan y se borra ese
  usuario.
- 4b. Apuntar `prueba-hook-staff@axnoria.com` en la lista, crearlo desde el panel (debe crearse) y
  borrarlo después.

**5. Limpieza:** borrar los usuarios de prueba creados en los pasos 3 y 4 (anónimo incluido) y las
filas de prueba de la lista.

**Rollback:** desactivar el hook en el panel y, si hace falta, ejecutar el ROLLBACK.
Nunca hay que borrar la función con el hook activo: Auth no podría crear ningún usuario, tampoco
los anónimos.

## Seguimiento (unos días después)

```sql
select count(*) filter (where is_anonymous)     as anonimas_7d,
       count(*) filter (where not is_anonymous) as email_7d   -- esperado: solo staff apuntado
from auth.users where created_at > now() - interval '7 days';

-- anónimos convertidos en permanentes (riesgo residual): identidad email
-- añadida a un usuario que ya existía antes. Debería ser 0.
select count(*) from auth.identities i
join auth.users u on u.id = i.user_id
where i.provider = 'email'
  and i.created_at > '2026-12-21'
  and i.created_at > u.created_at + interval '1 minute';
```
Los rechazos se ven en Logs > Auth (`before-user-created`).
