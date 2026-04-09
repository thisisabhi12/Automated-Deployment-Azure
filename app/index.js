'use strict';

const express = require('express');
const client  = require('prom-client');

// ── Environment ──────────────────────────────────────────────────────────────
const PORT       = process.env.PORT       || 3000;
const APP_COLOR  = process.env.APP_COLOR  || 'blue';   // injected per slot
const APP_VERSION = process.env.APP_VERSION || '1.0.0'; // injected from CI (git sha)

// ── Prometheus metrics ────────────────────────────────────────────────────────
const register = new client.Registry();
client.collectDefaultMetrics({ register });

const httpRequestCounter = new client.Counter({
  name: 'http_requests_total',
  help: 'Total number of HTTP requests',
  labelNames: ['method', 'route', 'status_code'],
  registers: [register],
});

const httpRequestDuration = new client.Histogram({
  name: 'http_request_duration_seconds',
  help: 'Duration of HTTP requests in seconds',
  labelNames: ['method', 'route', 'status_code'],
  buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5],
  registers: [register],
});

// ── App ───────────────────────────────────────────────────────────────────────
const app = express();

// Middleware — track every request
app.use((req, res, next) => {
  const end = httpRequestDuration.startTimer();
  res.on('finish', () => {
    const labels = {
      method: req.method,
      route: req.route ? req.route.path : req.path,
      status_code: res.statusCode,
    };
    httpRequestCounter.inc(labels);
    end(labels);
  });
  next();
});

// ── Routes ────────────────────────────────────────────────────────────────────

/**
 * GET /
 * Visual confirmation of which slot is active and current image version.
 */
app.get('/', (_req, res) => {
  res.json({
    message : `Hello from the ${APP_COLOR.toUpperCase()} environment! 🚀`,
    color   : APP_COLOR,
    version : APP_VERSION,
    hostname: require('os').hostname(),
    timestamp: new Date().toISOString(),
  });
});

/**
 * GET /health
 * Used by smoke tests and Azure health probes.
 */
app.get('/health', (_req, res) => {
  res.status(200).json({ status: 'ok', color: APP_COLOR, version: APP_VERSION });
});

/**
 * GET /metrics
 * Prometheus scrape endpoint.
 */
app.get('/metrics', async (_req, res) => {
  try {
    res.set('Content-Type', register.contentType);
    res.end(await register.metrics());
  } catch (err) {
    res.status(500).end(err.message);
  }
});

// ── Start ─────────────────────────────────────────────────────────────────────
app.listen(PORT, () => {
  console.log(`[${APP_COLOR.toUpperCase()}] v${APP_VERSION} listening on port ${PORT}`);
});

module.exports = app; // for testing
