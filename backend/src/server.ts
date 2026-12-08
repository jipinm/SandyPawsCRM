import { app } from './app.js';
import { env } from './config/env.js';
import { pool } from './shared/db/pool.js';
import https from 'node:https';
import fs from 'node:fs';

const server = env.httpsKeyPath && env.httpsCertPath
  ? https.createServer({
      key: fs.readFileSync(env.httpsKeyPath),
      cert: fs.readFileSync(env.httpsCertPath),
    }, app).listen(env.port, () => {
      console.log(`SandyPaws HTTPS API listening on port ${env.port}`);
    })
  : app.listen(env.port, () => {
      console.log(`SandyPaws API listening on port ${env.port}`);
    });

const shutdown = async () => {
  server.close(async () => {
    await pool.end();
    process.exit(0);
  });
};

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
