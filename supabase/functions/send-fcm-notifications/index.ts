// Edge Function: send-fcm-notifications
// Procesa la cola notification_queue y envía a FCM.
// Base: v43 desplegada (content-available iOS + retry OAuth + limpieza de tokens).
//
// ── Autenticación obligatoria (2026-12-19) ───────────────────────────────────
// Antes no comprobaba nada: cualquiera podía invocarla, gastar cuota de FCM y
// provocar borrados en fcm_tokens. Se despliega con verify_jwt = false porque
// la BD la llama sin JWT, así que la comprobación se hace aquí.
//
// Acceso COMPLETO (vacía la cola entera y limpia tokens inválidos):
//   1. Cabecera `x-internal-secret` = secreto de Vault (cron / triggers de BD,
//      mismo patrón que send-fcm y cleanup-documents).
//   2. Authorization: Bearer <service_role> (llamadas manuales desde servidor).
//
// Acceso LIMITADO (JWT de usuario):
//   Único uso: NotificationService.queuePushNotification → el staff encola el
//   push al huésped (RLS: solo staff puede insertar en notification_queue) y
//   dispara el envío. Por eso:
//   · se rechazan los usuarios anónimos (huéspedes) y los que no son staff;
//   · solo se procesan las filas que ese usuario ha encolado
//     (created_by = uid, lo fija el trigger guard, no el cliente);
//   · nunca se borran tokens de fcm_tokens (eso queda para la vía interna).
// ─────────────────────────────────────────────────────────────────────────────

import "jsr:@supabase/functions-js/edge-runtime.d.ts"
import { createClient, type SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { SignJWT, importPKCS8 } from 'https://esm.sh/jose@5.9.6'

interface NotificationQueue {
  id: string
  user_id: string
  token: string
  title: string
  body: string
  data: Record<string, unknown>
}

interface FCMResponse {
  name?: string
  error?: {
    code: number
    message: string
    status: string
    details?: Array<{ errorCode: string }>
  }
}

const FIREBASE_PROJECT_ID = Deno.env.get('FIREBASE_PROJECT_ID')!
const FIREBASE_CLIENT_EMAIL = Deno.env.get('FIREBASE_CLIENT_EMAIL')!
const FIREBASE_PRIVATE_KEY = Deno.env.get('FIREBASE_PRIVATE_KEY')!.replace(/\\n/g, '\n')

const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!

const JSON_HEADERS = { 'Content-Type': 'application/json' }

// ── Autorización ────────────────────────────────────────────────────────────
let cachedInternalSecret: string | null = null

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false
  let diff = 0
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i)
  return diff === 0
}

type Caller =
  | { kind: 'internal' }             // acceso completo
  | { kind: 'staff'; userId: string } // solo sus propias filas
  | { kind: 'denied' }

async function resolveCaller(req: Request, admin: SupabaseClient): Promise<Caller> {
  // 1. Secreto interno (BD)
  const provided = req.headers.get('x-internal-secret')
  if (provided) {
    if (!cachedInternalSecret) {
      const { data, error } = await admin.rpc('internal_functions_secret')
      if (error || !data) {
        console.error('[send-fcm-notifications] No se pudo leer el secreto interno:', error?.message)
        return { kind: 'denied' }
      }
      cachedInternalSecret = data as string
    }
    return safeEqual(provided, cachedInternalSecret) ? { kind: 'internal' } : { kind: 'denied' }
  }

  const bearer = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '').trim()
  if (!bearer) return { kind: 'denied' }

  // 2. Service role
  if (safeEqual(bearer, SUPABASE_SERVICE_ROLE_KEY)) return { kind: 'internal' }

  // 3. JWT de usuario: staff y no anónimo (la anon key no tiene usuario → falla)
  const { data, error } = await admin.auth.getUser(bearer)
  const user = data?.user
  if (error || !user?.id || user.is_anonymous) return { kind: 'denied' }

  const { data: isStaff, error: staffError } = await admin.rpc('is_staff_user', { p_user_id: user.id })
  if (staffError || isStaff !== true) {
    if (staffError) console.error('[send-fcm-notifications] is_staff_user falló:', staffError.message)
    return { kind: 'denied' }
  }
  return { kind: 'staff', userId: user.id }
}

// ── FCM ─────────────────────────────────────────────────────────────────────
let cachedToken = ''
let cachedTokenExpiry = 0

async function getAccessToken(forceRefresh = false): Promise<string> {
  const now = Math.floor(Date.now() / 1000)
  if (!forceRefresh && cachedToken && cachedTokenExpiry > now + 120) {
    return cachedToken
  }
  const scope = 'https://www.googleapis.com/auth/firebase.messaging'
  const privateKey = await importPKCS8(FIREBASE_PRIVATE_KEY, 'RS256')
  const jwt = await new SignJWT({ scope })
    .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
    .setIssuer(FIREBASE_CLIENT_EMAIL)
    .setSubject(FIREBASE_CLIENT_EMAIL)
    .setAudience('https://oauth2.googleapis.com/token')
    .setIssuedAt()
    .setExpirationTime('1h')
    .sign(privateKey)
  const tokenResponse = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }).toString(),
  })
  const tokenData = await tokenResponse.json()
  if (!tokenData.access_token) {
    throw new Error(`Failed to get access token: ${JSON.stringify(tokenData)}`)
  }
  cachedToken = tokenData.access_token
  cachedTokenExpiry = now + (tokenData.expires_in || 3600)
  return cachedToken
}

const INVALID_TOKEN_ERRORS = [
  'UNREGISTERED',
  'invalid registration token',
  'NotRegistered',
  'registration-token-not-registered',
  'Requested entity was not found',
]

const AUTH_ERROR_PATTERNS = [
  'authentication credential',
  'Request is missing required authentication',
  'UNAUTHENTICATED',
]

function isAuthError(errorMsg: string): boolean {
  return AUTH_ERROR_PATTERNS.some(e => errorMsg.includes(e))
}

function isInvalidTokenError(errorMsg: string): boolean {
  return INVALID_TOKEN_ERRORS.some(e => errorMsg.includes(e))
}

async function sendFCMNotification(
  accessToken: string,
  token: string,
  title: string,
  body: string,
  data: Record<string, unknown>
): Promise<{ response: FCMResponse; httpStatus: number }> {
  const url = `https://fcm.googleapis.com/v1/projects/${FIREBASE_PROJECT_ID}/messages:send`
  const message = {
    message: {
      token: token,
      notification: { title, body },
      data: data ? Object.fromEntries(
        Object.entries(data).map(([k, v]) => [k, String(v)])
      ) : {},
      android: {
        priority: 'high',
        notification: {
          channel_id: 'bf_stay_channel',
          notification_count: 1,
        },
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
            badge: 1,
            'content-available': 1,
          },
        },
      },
    },
  }
  const response = await fetch(url, {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${accessToken}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(message),
  })
  const json = await response.json()
  return { response: json, httpStatus: response.status }
}

Deno.serve(async (req) => {
  try {
    if (req.method !== 'POST') {
      return new Response(JSON.stringify({ error: 'Method not allowed' }), {
        status: 405,
        headers: JSON_HEADERS,
      })
    }

    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
      auth: { autoRefreshToken: false, persistSession: false },
    })

    const caller = await resolveCaller(req, supabase)
    if (caller.kind === 'denied') {
      return new Response(JSON.stringify({ error: 'unauthorized' }), {
        status: 401,
        headers: JSON_HEADERS,
      })
    }
    const isInternal = caller.kind === 'internal'

    let query = supabase
      .from('notification_queue')
      .select('*')
      .eq('processed', false)
    if (caller.kind === 'staff') {
      // Solo lo que este usuario ha encolado
      query = query.eq('created_by', caller.userId)
    }
    const { data: notifications, error: fetchError } = await query
      .order('created_at', { ascending: true })
      .limit(50)

    if (fetchError) {
      console.error('Error fetching notifications:', fetchError)
      return new Response(JSON.stringify({ error: 'Failed to fetch notifications' }), {
        status: 500,
        headers: JSON_HEADERS,
      })
    }

    if (!notifications || notifications.length === 0) {
      return new Response(JSON.stringify({ success: true, processed: 0, message: 'No pending notifications' }), {
        status: 200,
        headers: JSON_HEADERS,
      })
    }

    console.log(`[V48] Processing ${notifications.length} notifications...`)

    let accessToken = await getAccessToken()
    let successCount = 0
    let errorCount = 0
    let retriedCount = 0
    const tokensToCleanup: string[] = []

    for (const notification of notifications as NotificationQueue[]) {
      try {
        let { response: result, httpStatus } = await sendFCMNotification(
          accessToken, notification.token, notification.title, notification.body, notification.data || {}
        )

        // Reintento ante errores de auth de FCM (401)
        if (result.error && (httpStatus === 401 || isAuthError(result.error.message))) {
          console.log(`[V48] Auth error (${httpStatus}) for ${notification.id}, refreshing token and retrying...`)
          try {
            accessToken = await getAccessToken(true)
            const retryResult = await sendFCMNotification(
              accessToken, notification.token, notification.title, notification.body, notification.data || {}
            )
            result = retryResult.response
            httpStatus = retryResult.httpStatus
            retriedCount++
            console.log(`[V48] Retry result for ${notification.id}: status=${httpStatus}`)
          } catch (retryErr) {
            console.error(`[V48] Retry failed for ${notification.id}:`, retryErr)
          }
        }

        if (result.error) {
          const errorMsg = result.error.message
          await supabase.from('notification_queue').update({
            processed: true, processed_at: new Date().toISOString(), error: errorMsg,
          }).eq('id', notification.id)

          if (isAuthError(errorMsg) || isInvalidTokenError(errorMsg) || httpStatus === 404) {
            tokensToCleanup.push(notification.token)
          }

          console.error(`[V48] FCM error for ${notification.id} (${httpStatus}): ${errorMsg}`)
          errorCount++
        } else {
          await supabase.from('notification_queue').update({
            processed: true, processed_at: new Date().toISOString(),
          }).eq('id', notification.id)
          console.log(`[V48] Sent ${notification.id}: ${result.name}`)
          successCount++
        }
      } catch (err) {
        await supabase.from('notification_queue').update({
          processed: true, processed_at: new Date().toISOString(),
          error: err instanceof Error ? err.message : 'Unknown error',
        }).eq('id', notification.id)
        console.error(`[V48] Error processing ${notification.id}:`, err)
        errorCount++
      }
    }

    // Borrar tokens inválidos solo desde la vía interna: un usuario nunca
    // provoca borrados en fcm_tokens (los tokens son de otros usuarios).
    if (isInternal && tokensToCleanup.length > 0) {
      console.log(`[V48] Cleaning up ${tokensToCleanup.length} invalid tokens...`)
      const { error: deleteError } = await supabase
        .from('fcm_tokens').delete().in('token', tokensToCleanup)
      if (deleteError) {
        console.error('[V48] Error cleaning up tokens:', deleteError)
      }
    }

    return new Response(JSON.stringify({
      success: true, processed: successCount, errors: errorCount, retried: retriedCount,
      cleanedUp: isInternal ? tokensToCleanup.length : 0, total: notifications.length,
    }), { status: 200, headers: JSON_HEADERS })

  } catch (error) {
    console.error('[V48] Edge function error:', error)
    // Sin detalles internos en la respuesta
    return new Response(JSON.stringify({ error: 'Internal server error' }), {
      status: 500, headers: JSON_HEADERS,
    })
  }
})
