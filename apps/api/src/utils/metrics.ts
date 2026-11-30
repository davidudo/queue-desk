interface RouteMetrics {
  requests: number;
  errors4xx: number;
  errors5xx: number;
  totalDurationMs: number;
  maxDurationMs: number;
  durations: number[];
}

export interface RouteMetricsSnapshot {
  requests: number;
  errors4xx: number;
  errors5xx: number;
  totalDurationMs: number;
  avgMs: number;
  p95Ms: number;
  maxMs: number;
}

function computePercentile(sorted: number[], percentile: number): number {
  if (sorted.length === 0) return 0;
  const idx = Math.min(sorted.length - 1, Math.floor(sorted.length * percentile));
  return sorted[idx] ?? 0;
}

class MetricsRegistry {
  private startedAt = Date.now();
  private totalRequests = 0;
  private totalErrors = 0;
  private readonly durations: number[] = [];
  private readonly byRoute = new Map<string, RouteMetrics>();

  record(routeKey: string, statusCode: number, durationMs: number): void {
    this.totalRequests += 1;
    if (statusCode >= 400) {
      this.totalErrors += 1;
    }

    // Keep bounded sliding window of recent durations for p95
    if (this.durations.length >= 2000) {
      this.durations.shift();
    }
    this.durations.push(durationMs);

    const existing = this.byRoute.get(routeKey) ?? {
      requests: 0,
      errors4xx: 0,
      errors5xx: 0,
      totalDurationMs: 0,
      maxDurationMs: 0,
      durations: [],
    };
    existing.requests += 1;
    if (statusCode >= 400 && statusCode < 500) existing.errors4xx += 1;
    if (statusCode >= 500) existing.errors5xx += 1;
    existing.totalDurationMs += durationMs;
    if (durationMs > existing.maxDurationMs) existing.maxDurationMs = durationMs;
    if (existing.durations.length >= 500) {
      existing.durations.shift();
    }
    existing.durations.push(durationMs);
    this.byRoute.set(routeKey, existing);
  }

  reset(): void {
    this.startedAt = Date.now();
    this.totalRequests = 0;
    this.totalErrors = 0;
    this.durations.length = 0;
    this.byRoute.clear();
  }

  snapshot() {
    const sorted = [...this.durations].sort((a, b) => a - b);
    const avgMs = sorted.length > 0 ? sorted.reduce((acc, v) => acc + v, 0) / sorted.length : 0;

    const routes: Record<string, RouteMetricsSnapshot> = {};
    for (const [key, entry] of this.byRoute.entries()) {
      const routeSorted = [...entry.durations].sort((a, b) => a - b);
      const routeAvg = entry.requests > 0 ? entry.totalDurationMs / entry.requests : 0;
      routes[key] = {
        requests: entry.requests,
        errors4xx: entry.errors4xx,
        errors5xx: entry.errors5xx,
        totalDurationMs: Number(entry.totalDurationMs.toFixed(2)),
        avgMs: Number(routeAvg.toFixed(2)),
        p95Ms: Number(computePercentile(routeSorted, 0.95).toFixed(2)),
        maxMs: Number(entry.maxDurationMs.toFixed(2)),
      };
    }

    return {
      uptimeSeconds: Math.floor((Date.now() - this.startedAt) / 1000),
      totalRequests: this.totalRequests,
      totalErrors: this.totalErrors,
      latencyMs: {
        avg: Number(avgMs.toFixed(2)),
        p95: Number(computePercentile(sorted, 0.95).toFixed(2)),
      },
      routes,
    };
  }
}

export const metrics = new MetricsRegistry();
