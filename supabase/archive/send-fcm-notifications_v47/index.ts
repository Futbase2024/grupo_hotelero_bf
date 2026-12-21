// Edge Function: send-fcm-notifications
// VERSION 43 - Fix iOS: content-available + retry OAuth + auto-cleanup bad tokens

import "jsr:@supabase/functions-js/edge-runtime.d.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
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
        headers: { 'Content-Type': 'application/json' },
      })
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL')!
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
    const supabase = createClient(supabaseUrl, supabaseServiceKey)

    const { data: notifications, error: fetchError } = await supabase
      .from('notification_queue')
      .select('*')
      .eq('processed', false)
      .order('created_at', { ascending: true })
      .limit(50)

    if (fetchError) {
      console.error('Error fetching notifications:', fetchError)
      return new Response(JSON.stringify({ error: 'Failed to fetch notifications' }), {
        status: 500,
        headers: { 'Content-Type': 'application/json' },
      })
    }

    if (!notifications || notifications.length === 0) {
      return new Response(JSON.stringify({ success: true, processed: 0, message: 'No pending notifications' }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      })
    }

    console.log(`[V43] Processing ${notifications.length} notifications...`)

    let accessToken = await getAccessToken()
    let successCount = 0
    let errorCount = 0
    let retriedCount = 0
    let tokensToCleanup: string[] = []

    for (const notification of notifications as NotificationQueue[]) {
      try {
        let { response: result, httpStatus } = await sendFCMNotification(
          accessToken, notification.token, notification.title, notification.body, notification.data || {}
        )

        // Retry on auth errors (401) or error messages containing auth patterns
        if (result.error && (httpStatus === 401 || isAuthError(result.error.message))) {
          console.log(`[V43] Auth error (${httpStatus}) for ${notification.id}, refreshing token and retrying...`)
          try {
            accessToken = await getAccessToken(true)
            const retryResult = await sendFCMNotification(
              accessToken, notification.token, notification.title, notification.body, notification.data || {}
            )
            result = retryResult.response
            httpStatus = retryResult.httpStatus
            retriedCount++
            console.log(`[V43] Retry result for ${notification.id}: status=${httpStatus}`)
          } catch (retryErr) {
            console.error(`[V43] Retry failed for ${notification.id}:`, retryErr)
          }
        }

        if (result.error) {
          const errorMsg = result.error.message
          await supabase.from('notification_queue').update({
            processed: true, processed_at: new Date().toISOString(), error: errorMsg,
          }).eq('id', notification.id)

          // Auto-cleanup tokens that get errors even after retry (they're invalid)
          if (isAuthError(errorMsg) || isInvalidTokenError(errorMsg) || httpStatus === 404) {
            tokensToCleanup.push(notification.token)
          }

          console.error(`[V43] FCM error for ${notification.id} (${httpStatus}): ${errorMsg}`)
          errorCount++
        } else {
          await supabase.from('notification_queue').update({
            processed: true, processed_at: new Date().toISOString(),
          }).eq('id', notification.id)
          console.log(`[V43] Sent ${notification.id}: ${result.name}`)
          successCount++
        }
      } catch (err) {
        await supabase.from('notification_queue').update({
          processed: true, processed_at: new Date().toISOString(),
          error: err instanceof Error ? err.message : 'Unknown error',
        }).eq('id', notification.id)
        console.error(`[V43] Error processing ${notification.id}:`, err)
        errorCount++
      }
    }

    // Cleanup invalid tokens
    if (tokensToCleanup.length > 0) {
      console.log(`[V43] Cleaning up ${tokensToCleanup.length} invalid tokens...`)
      const { error: deleteError } = await supabase
        .from('fcm_tokens').delete().in('token', tokensToCleanup)
      if (deleteError) {
        console.error('[V43] Error cleaning up tokens:', deleteError)
      } else {
        console.log(`[V43] Cleaned up ${tokensToCleanup.length} invalid tokens`)
      }
    }

    return new Response(JSON.stringify({
      success: true, processed: successCount, errors: errorCount, retried: retriedCount,
      cleanedUp: tokensToCleanup.length, total: notifications.length,
    }), { status: 200, headers: { 'Content-Type': 'application/json' } })

  } catch (error) {
    console.error('[V43] Edge function error:', error)
    return new Response(JSON.stringify({ error: 'Internal server error', message: error instanceof Error ? error.message : 'Unknown error' }), {
      status: 500, headers: { 'Content-Type': 'application/json' },
    })
  }
})
