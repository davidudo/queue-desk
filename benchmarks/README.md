# QueueDesk Benchmarks

Benchmarks are organized by target subsystem under `benchmarks/<subsystem>/`:

- `benchmarks/ticket-retrieval/`: Load testing and PostgreSQL `EXPLAIN (ANALYZE, BUFFERS)` diagnostics specifically for `GET /api/v1/tickets` (filtering, sorting, pagination, exact counting) and `PATCH /api/v1/tickets/:id` write overhead on the `250,000`-ticket dataset.
  - `baseline-report.md` — Historical baseline measurements and constraints.
  - `diagnostic-explain.txt` — Baseline `EXPLAIN (ANALYZE, BUFFERS)` output.
  - `run-explain.ts` — Script to run `EXPLAIN (ANALYZE, BUFFERS)` (`pnpm run benchmark:explain`).
  - `ticket-load-benchmark.ts` — Created during implementation to run concurrent Autocannon read/write benchmarks (`pnpm run benchmark`).
