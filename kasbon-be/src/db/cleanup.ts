import 'dotenv/config'

import { validateEnv } from '../config/env.js'
import { cleanupExpiredData } from './repositories.js'

validateEnv()

const result = await cleanupExpiredData()
console.log(
  `Cleanup selesai: ${result.loginAttempts} login_attempts, ${result.refreshTokens} refresh_tokens dihapus.`,
)
