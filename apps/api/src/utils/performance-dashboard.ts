/**
 * Renders a self-contained HTML performance dashboard served at GET /performance
 * so live API latency, per-route p95/avg bottlenecks, and PostgreSQL pool stats
 * can be inspected directly in Google Chrome.
 */
export function renderPerformanceDashboardHtml(): string {
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>QueueDesk — Live Performance Telemetry</title>
  <style>
    :root {
      --bg: #0f172a;
      --card: #1e293b;
      --border: #334155;
      --text: #f8fafc;
      --muted: #94a3b8;
      --green: #22c55e;
      --amber: #f59e0b;
      --red: #ef4444;
      --blue: #38bdf8;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      padding: 24px;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: var(--bg);
      color: var(--text);
      line-height: 1.5;
    }
    .container { max-width: 1200px; margin: 0 auto; }
    header {
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      align-items: center;
      gap: 12px;
      margin-bottom: 24px;
    }
    h1 { margin: 0; font-size: 1.5rem; }
    .subtitle { color: var(--muted); font-size: 0.9rem; margin-top: 4px; }
    .controls { display: flex; gap: 10px; align-items: center; }
    button {
      background: var(--card);
      color: var(--text);
      border: 1px solid var(--border);
      padding: 8px 14px;
      border-radius: 8px;
      cursor: pointer;
      font-size: 0.875rem;
      font-weight: 500;
    }
    button:hover { border-color: var(--blue); }
    button.danger:hover { border-color: var(--red); color: var(--red); }
    .badge {
      display: inline-block;
      padding: 2px 8px;
      border-radius: 999px;
      font-size: 0.75rem;
      font-weight: 600;
    }
    .badge.ok { background: rgba(34, 197, 94, 0.15); color: var(--green); }
    .badge.warn { background: rgba(245, 158, 11, 0.15); color: var(--amber); }
    .badge.bad { background: rgba(239, 68, 68, 0.15); color: var(--red); }
    .grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(180px, 1fr));
      gap: 16px;
      margin-bottom: 24px;
    }
    .card {
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 12px;
      padding: 16px;
    }
    .card-label { color: var(--muted); font-size: 0.8rem; text-transform: uppercase; letter-spacing: 0.04em; }
    .card-value { font-size: 1.65rem; font-weight: 700; margin-top: 6px; }
    .card-sub { color: var(--muted); font-size: 0.8rem; margin-top: 4px; }
    .panel {
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 12px;
      padding: 18px;
      margin-bottom: 24px;
    }
    .panel h2 { margin: 0 0 12px 0; font-size: 1.05rem; }
    .chart-wrap {
      display: flex;
      align-items: flex-end;
      gap: 4px;
      height: 110px;
      padding-top: 12px;
      border-bottom: 1px solid var(--border);
      position: relative;
    }
    .threshold-line {
      position: absolute;
      left: 0;
      right: 0;
      border-top: 1px dashed rgba(239, 68, 68, 0.55);
      pointer-events: none;
    }
    .threshold-label {
      position: absolute;
      right: 4px;
      top: -18px;
      font-size: 0.7rem;
      color: var(--red);
    }
    .spark-bar {
      flex: 1;
      min-width: 6px;
      border-radius: 3px 3px 0 0;
      transition: height 0.2s ease;
    }
    table { width: 100%; border-collapse: collapse; font-size: 0.88rem; }
    th, td { text-align: left; padding: 10px 12px; border-bottom: 1px solid var(--border); }
    th { color: var(--muted); font-weight: 600; font-size: 0.78rem; text-transform: uppercase; }
    td.num, th.num { text-align: right; font-variant-numeric: tabular-nums; }
    .bar-track {
      width: 120px;
      height: 8px;
      background: #0f172a;
      border-radius: 999px;
      overflow: hidden;
      display: inline-block;
      vertical-align: middle;
    }
    .bar-fill { height: 100%; border-radius: 999px; }
    .mono { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; }
  </style>
</head>
<body>
  <div class="container">
    <header>
      <div>
        <h1>QueueDesk Performance Telemetry</h1>
        <div class="subtitle">Live metrics from <code>/metrics</code> · Read p95 target: &lt; 500 ms · Polling every 2s</div>
      </div>
      <div class="controls">
        <span id="status-badge" class="badge ok">LIVE</span>
        <button id="toggle-btn" type="button">Pause</button>
        <button id="reset-btn" class="danger" type="button">Reset Counters</button>
      </div>
    </header>

    <div class="grid">
      <div class="card">
        <div class="card-label">Overall p95 Latency</div>
        <div class="card-value" id="kpi-p95">—</div>
        <div class="card-sub" id="kpi-p95-status">Target: &lt; 500 ms</div>
      </div>
      <div class="card">
        <div class="card-label">Overall Avg Latency</div>
        <div class="card-value" id="kpi-avg">—</div>
        <div class="card-sub">Across recent 2,000 requests</div>
      </div>
      <div class="card">
        <div class="card-label">Total Requests</div>
        <div class="card-value" id="kpi-reqs">—</div>
        <div class="card-sub" id="kpi-errors">Errors: —</div>
      </div>
      <div class="card">
        <div class="card-label">PG Pool Connections</div>
        <div class="card-value" id="kpi-pool">—</div>
        <div class="card-sub" id="kpi-pool-sub">Idle / Waiting</div>
      </div>
      <div class="card">
        <div class="card-label">API Uptime</div>
        <div class="card-value" id="kpi-uptime">—</div>
        <div class="card-sub" id="kpi-updated">Last poll: —</div>
      </div>
    </div>

    <div class="panel">
      <h2>Recent Overall p95 Latency Trend (ms)</h2>
      <div class="chart-wrap" id="trend-chart">
        <div class="threshold-line" id="threshold-line" style="display:none;">
          <span class="threshold-label">500 ms target</span>
        </div>
      </div>
    </div>

    <div class="panel">
      <h2>Per-Route Breakdown (sorted by p95 latency)</h2>
      <table>
        <thead>
          <tr>
            <th>Route</th>
            <th class="num">Requests</th>
            <th class="num">Avg (ms)</th>
            <th class="num">p95 (ms)</th>
            <th class="num">Max (ms)</th>
            <th class="num">Total (ms)</th>
            <th class="num">4xx / 5xx</th>
            <th>p95 vs 500ms</th>
          </tr>
        </thead>
        <tbody id="routes-body">
          <tr><td colspan="8" style="color:var(--muted)">Loading metrics...</td></tr>
        </tbody>
      </table>
    </div>
  </div>

  <script>
    const TARGET_MS = 500;
    const history = [];
    let paused = false;

    function colorForMs(ms) {
      if (ms < 250) return 'var(--green)';
      if (ms < TARGET_MS) return 'var(--amber)';
      return 'var(--red)';
    }

    function formatUptime(sec) {
      const h = Math.floor(sec / 3600);
      const m = Math.floor((sec % 3600) / 60);
      const s = sec % 60;
      if (h > 0) return h + 'h ' + m + 'm';
      if (m > 0) return m + 'm ' + s + 's';
      return s + 's';
    }

    function renderTrend() {
      const chart = document.getElementById('trend-chart');
      const thresholdLine = document.getElementById('threshold-line');
      const bars = chart.querySelectorAll('.spark-bar');
      bars.forEach((b) => b.remove());

      const maxVal = Math.max(TARGET_MS * 1.15, ...history, 100);
      const thresholdPct = Math.min(100, (TARGET_MS / maxVal) * 100);
      thresholdLine.style.display = 'block';
      thresholdLine.style.bottom = thresholdPct + '%';

      for (const val of history) {
        const bar = document.createElement('div');
        bar.className = 'spark-bar';
        const pct = Math.max(3, Math.min(100, (val / maxVal) * 100));
        bar.style.height = pct + '%';
        bar.style.background = colorForMs(val);
        bar.title = val.toFixed(2) + ' ms';
        chart.appendChild(bar);
      }
    }

    async function poll() {
      if (paused) return;
      try {
        const res = await fetch('/metrics');
        if (!res.ok) throw new Error('HTTP ' + res.status);
        const data = await res.json();

        const p95 = data.latencyMs?.p95 ?? 0;
        const avg = data.latencyMs?.avg ?? 0;

        const p95El = document.getElementById('kpi-p95');
        p95El.textContent = p95.toFixed(2) + ' ms';
        p95El.style.color = colorForMs(p95);

        const p95Status = document.getElementById('kpi-p95-status');
        p95Status.textContent = p95 < TARGET_MS ? 'Within < 500 ms target' : 'Exceeds 500 ms target';

        document.getElementById('kpi-avg').textContent = avg.toFixed(2) + ' ms';
        document.getElementById('kpi-reqs').textContent = String(data.totalRequests ?? 0);
        document.getElementById('kpi-errors').textContent = 'Errors: ' + (data.totalErrors ?? 0);

        const pool = data.pool ?? { totalCount: 0, idleCount: 0, waitingCount: 0 };
        document.getElementById('kpi-pool').textContent = String(pool.totalCount);
        document.getElementById('kpi-pool-sub').textContent =
          'Idle: ' + pool.idleCount + ' · Waiting: ' + pool.waitingCount;

        document.getElementById('kpi-uptime').textContent = formatUptime(data.uptimeSeconds ?? 0);
        document.getElementById('kpi-updated').textContent =
          'Last poll: ' + new Date().toLocaleTimeString();

        history.push(p95);
        if (history.length > 40) history.shift();
        renderTrend();

        const tbody = document.getElementById('routes-body');
        const entries = Object.entries(data.routes ?? {}).sort((a, b) => {
          const pA = a[1].p95Ms ?? (a[1].totalDurationMs / Math.max(1, a[1].requests));
          const pB = b[1].p95Ms ?? (b[1].totalDurationMs / Math.max(1, b[1].requests));
          return pB - pA;
        });

        if (entries.length === 0) {
          tbody.innerHTML = '<tr><td colspan="8" style="color:var(--muted)">No requests recorded yet.</td></tr>';
        } else {
          tbody.innerHTML = entries
            .map(([route, m]) => {
              const avgMs = m.avgMs ?? (m.totalDurationMs / Math.max(1, m.requests));
              const p95Ms = m.p95Ms ?? avgMs;
              const maxMs = m.maxMs ?? p95Ms;
              const pct = Math.min(100, (p95Ms / TARGET_MS) * 100);
              const color = colorForMs(p95Ms);
              return (
                '<tr>' +
                '<td class="mono">' + route.replace(/</g, '&lt;') + '</td>' +
                '<td class="num">' + m.requests + '</td>' +
                '<td class="num">' + avgMs.toFixed(2) + '</td>' +
                '<td class="num" style="font-weight:700;color:' + color + '">' + p95Ms.toFixed(2) + '</td>' +
                '<td class="num">' + maxMs.toFixed(2) + '</td>' +
                '<td class="num">' + m.totalDurationMs.toFixed(1) + '</td>' +
                '<td class="num">' + m.errors4xx + ' / ' + m.errors5xx + '</td>' +
                '<td><span class="bar-track"><span class="bar-fill" style="width:' + pct + '%;background:' + color + '"></span></span></td>' +
                '</tr>'
              );
            })
            .join('');
        }
      } catch (err) {
        console.error(err);
      }
    }

    document.getElementById('toggle-btn').addEventListener('click', () => {
      paused = !paused;
      document.getElementById('toggle-btn').textContent = paused ? 'Resume' : 'Pause';
      const badge = document.getElementById('status-badge');
      badge.textContent = paused ? 'PAUSED' : 'LIVE';
      badge.className = paused ? 'badge warn' : 'badge ok';
    });

    document.getElementById('reset-btn').addEventListener('click', async () => {
      await fetch('/metrics/reset', { method: 'POST' });
      history.length = 0;
      poll();
    });

    poll();
    setInterval(poll, 2000);
  </script>
</body>
</html>`;
}
