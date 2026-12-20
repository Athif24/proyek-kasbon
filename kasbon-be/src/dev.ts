import 'dotenv/config'

import { serve } from '@hono/node-server'

import app from './app.js'
import { validateEnv } from './config/env.js'

validateEnv()

const port = Number(process.env.PORT ?? 3000)
serve({ fetch: app.fetch, port }, () => {
  console.log(`Server kasbon-be siap di port ${port}`)
})
