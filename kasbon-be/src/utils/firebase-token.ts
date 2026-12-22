import {
  createRemoteJWKSet,
  customFetch,
  jwtVerify,
  type FetchImplementation,
  type JWTVerifyGetKey,
} from 'jose'

import { getEnv } from '../config/env.js'
import { AppError, serviceUnavailable, unauthorized } from './errors.js'

export const GOOGLE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'

const CLOCK_TOLERANCE_SECONDS = 60

export type KeyResolver = JWTVerifyGetKey

export interface FirebaseIdentity {
  firebaseUid: string
  email?: string
}

export interface VerifyFirebaseOptions {
  projectId?: string
  keyResolver?: KeyResolver
  now?: () => Date
}

function throwKeyFetchError(): never {
  throw serviceUnavailable('Kunci publik Google tidak dapat diambil', 'KEY_FETCH_FAILED')
}

/** Sumber kunci bisa diganti saat unit test tanpa jaringan. */
export function createJwksKeyResolver(fetchImpl: FetchImplementation = fetch): KeyResolver {
  return createRemoteJWKSet(new URL(GOOGLE_JWKS_URL), {
    timeoutDuration: 5000,
    [customFetch]: async (url, options) => {
      let response: Response
      try {
        response = await fetchImpl(url, options)
      } catch {
        throwKeyFetchError()
      }
      if (response.status !== 200) throwKeyFetchError()
      try {
        await response.clone().json()
      } catch {
        throwKeyFetchError()
      }
      return response
    },
  })
}

const defaultKeyResolver = createJwksKeyResolver()

function isKeyFetchFailure(error: unknown): boolean {
  if (error instanceof AppError && error.code === 'KEY_FETCH_FAILED') return true
  return (
    typeof error === 'object' &&
    error !== null &&
    'code' in error &&
    error.code === 'ERR_JWKS_TIMEOUT'
  )
}

/** Memverifikasi Firebase ID token tanpa service account; sumber kunci bisa diganti saat test. */
export async function verifyFirebaseIdToken(
  token: string,
  options: VerifyFirebaseOptions = {},
): Promise<FirebaseIdentity> {
  const projectId = options.projectId ?? getEnv().FIREBASE_PROJECT_ID
  try {
    const currentDate = options.now?.() ?? new Date()
    const { payload } = await jwtVerify(token, options.keyResolver ?? defaultKeyResolver, {
      algorithms: ['RS256'],
      issuer: `https://securetoken.google.com/${projectId}`,
      audience: projectId,
      currentDate,
      requiredClaims: ['exp', 'iat', 'auth_time', 'sub'],
    })

    if (typeof payload.sub !== 'string' || payload.sub.length === 0) {
      throw new Error('invalid sub')
    }
    const nowSec = Math.floor(currentDate.getTime() / 1000)
    const iat = payload.iat
    const authTime = payload.auth_time
    if (
      typeof iat !== 'number' ||
      typeof authTime !== 'number' ||
      iat > nowSec + CLOCK_TOLERANCE_SECONDS ||
      authTime > nowSec + CLOCK_TOLERANCE_SECONDS
    ) {
      throw new Error('invalid iat/auth_time')
    }

    const email = typeof payload.email === 'string' ? payload.email.trim().toLowerCase() : ''
    return { firebaseUid: payload.sub, email: email || undefined }
  } catch (error) {
    if (isKeyFetchFailure(error)) {
      throw serviceUnavailable('Kunci publik Google tidak dapat diambil', 'KEY_FETCH_FAILED')
    }
    throw unauthorized('Token ID Firebase tidak valid atau kedaluwarsa', 'INVALID_TOKEN')
  }
}
