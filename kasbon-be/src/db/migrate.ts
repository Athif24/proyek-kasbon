import 'dotenv/config'

import { neon } from '@neondatabase/serverless'
import { readdir, readFile } from 'node:fs/promises'
import path from 'node:path'

import { getEnv, validateEnv } from '../config/env.js'

validateEnv()

const client = neon(getEnv().DATABASE_URL)
const migrationDir = path.resolve(process.cwd(), 'src/db/migrations')

await client`
  CREATE TABLE IF NOT EXISTS schema_migrations (
    name text PRIMARY KEY,
    applied_at timestamptz NOT NULL DEFAULT now()
  )
`

const files = (await readdir(migrationDir))
  .filter((file) => file.endsWith('.sql'))
  .sort()

for (const file of files) {
  const applied = await client`SELECT 1 FROM schema_migrations WHERE name = ${file}`
  if (applied.length > 0) continue

  const content = await readFile(path.join(migrationDir, file), 'utf8')
  for (const part of content.split('--> statement-breakpoint')) {
    const statement = part.trim()
    // neon-http: unsafe() hanya membungkus SQL mentah; harus dipanggil lewat tagged template.
    if (statement) await client`${client.unsafe(statement)}`
  }
  await client`INSERT INTO schema_migrations (name) VALUES (${file})`
}

console.log(`Migrasi selesai: ${files.length} file SQL diterapkan.`)
