# admin-login (v20) — RETIRADA

> ⚠️ Código archivado. **No desplegar.** Esta carpeta está fuera de
> `supabase/functions/` precisamente para que no se despliegue.

- **Origen**: descargada de producción (proyecto `qwepisgdqlmqfxwqkztz`) el
  2026-12-19. Nunca había estado en el repo.
- **Despliegue original**: v20, `verify_jwt = false`, creada 2026-02-26
  (commit `8af0379` "wip admin panel", donde solo aparece en un plan).
- **Motivo de la retirada**: sin uso y con debilidades menores. No permite
  tomar cuentas (exige la contraseña real y no modifica roles ni datos).

## Qué hacía

Recibía `email` + `password`, hacía `signInWithPassword` con la anon key,
comprobaba que el usuario fuera `admin` o `staff` en `user_roles` y devolvía la
sesión + propiedades + un resumen del panel.

## Debilidades encontradas (auditoría 2026-12-19)

1. **Límites de intentos y CAPTCHA**: todas las peticiones llegaban a Auth
   desde la IP de la función, no la del usuario → los límites por IP de Auth
   no protegen igual (o bloquean a todos a la vez) y un CAPTCHA futuro se
   saltaría.
2. **Sesiones colgadas**: con credenciales válidas pero sin rol admin/staff
   respondía 403 sin cerrar la sesión ya creada (no se devolvía, pero quedaba
   viva).
3. **Fuga menor**: el contador `pending_checkins` no se filtraba por
   propiedad; un usuario staff veía el total de todas las propiedades.

## Por qué se borró

La app no la usa: el login del staff se hace directamente con
`supabase.auth.signInWithPassword` (`lib/features/auth/data/repositories/auth_repository_impl.dart`).
Un endpoint de login público y sin uso solo añade superficie de ataque.
