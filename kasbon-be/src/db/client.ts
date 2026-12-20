import { neon } from '@neondatabase/serverless'
import { drizzle, type NeonHttpDatabase } from 'drizzle-orm/neon-http'

import { getEnv } from '../config/env.js'
import * as schema from './schema.js'

export type Database = NeonHttpDatabase<typeof schema>

let cached: Database | undefined

export function getDb(): Database {
  if (!cached) {
    cached = drizzle(neon(getEnv().DATABASE_URL), { schema })
  }
  return cached
}
