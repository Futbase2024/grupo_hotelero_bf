# validate-booking-code (v19) — RETIRADA

> ⚠️ Código archivado. **No desplegar.** Esta carpeta está fuera de
> `supabase/functions/` precisamente para que no se despliegue.

- **Origen**: descargada de producción (proyecto `qwepisgdqlmqfxwqkztz`) el
  2026-12-19. Nunca había estado en el repo.
- **Despliegue original**: v19, `verify_jwt = false`, creada 2026-02-26.
- **Motivo de la retirada**: vulnerabilidad crítica de toma de cuenta.

## Fallo

Con el código de una reserva **sin huésped asignado** (`primary_guest_user_id`
nulo) y el email de **cualquier usuario existente** (admin incluido):

1. La comprobación `email_mismatch` no se aplicaba (solo se aplica si la
   reserva ya tiene huésped), y el email nunca se comparaba con
   `bookings.guest_email`.
2. `user_roles.upsert({ role: 'guest' }, { onConflict: 'user_id' })` pisaba el
   rol del usuario (admin → guest).
3. Vinculaba la reserva a ese usuario.
4. `generateLink(magiclink)` + `verifyOtp` devolvía `access_token` /
   `refresh_token` de ese usuario, o el propio magic link como fallback.

Resultado: código de reserva libre + email ajeno = sesión como esa persona.

Otros problemas: `listUsers()` solo leía la primera página; el rol se guardaba
en `user_metadata` (editable por el usuario); un mismo código se podía
re-vincular.

## Por qué se borró en vez de corregirse

La app no la ha usado nunca (los huéspedes entran con `signInAnonymously`; no
aparece ni en el código actual ni en el historial de git). No se encontró
rastro de explotación en BD a fecha de la retirada (el único admin conservaba
su rol, ninguna reserva vinculada a él, ningún usuario creado por la función).

Si en el futuro hace falta un acceso por código + email, debe: exigir que el
email sea el de la reserva, crear siempre un usuario nuevo (nunca emitir sesión
para uno existente), no modificar jamás roles existentes y vincular la reserva
de forma atómica.
