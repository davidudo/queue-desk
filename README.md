# QueueDesk

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

QueueDesk is the internal customer support workspace for **Northstar Cloud**, a fictional B2B SaaS company. Northstar Cloud builds **FlowOps**, a platform that helps retail and logistics teams coordinate orders, automate workflows, and monitor operational performance.

Built with **Elixir, Phoenix 1.8, Phoenix LiveView, Ecto, Tailwind CSS, and PostgreSQL**, QueueDesk gives Northstar Cloud’s support team one place to investigate FlowOps incidents, handle subscription questions, and coordinate enterprise onboarding.

## Features

- **Role-Based Access Control (RBAC)**: `admin`, `supervisor`, and `support_agent` roles enforced on both LiveView routes and `/api/v1` endpoints.
- **Operations Dashboard**: Status totals, priority breakdown, queue distribution, agent workload overview, and recently updated tickets.
- **Ticket Management**: Create, search, filter (status, priority, queue), sort, paginate, update properties, add public/internal comments, manage tags, resolve/reopen, and inspect activity history.
- **Administration**: Manage support queues, tags, agent availability, user roles, and inspect audit logs.
- **JSON REST API & Probes**: Versioned `/api/v1/*` endpoints with Bearer/cookie token authentication, plus `/health` and `/ready` probes.

## Prerequisites

- Elixir >= 1.17 / Erlang/OTP >= 27
- PostgreSQL 16 (running locally)

## Quick Start (Local Development)

1. **Install dependencies, set up assets, and migrate/seed the database**:
   ```bash
   mix setup
   ```
   *(Or run `mix deps.get && mix ecto.create && mix ecto.migrate && mix run priv/repo/seeds.exs`)*

2. **Start the Phoenix server**:
   ```bash
   mix phx.server
   ```
   - Web UI: `http://localhost:4000`
   - Health check: `http://localhost:4000/health`
   - Readiness check: `http://localhost:4000/ready`
   - LiveDashboard: `http://localhost:4000/dev/dashboard`

### Synthetic Development Accounts

| Role          | Email                        | Password              |
| :------------ | :--------------------------- | :-------------------- |
| Admin         | `admin@queuedesk.local`      | `QueueDesk!Admin2026` |
| Supervisor    | `supervisor@queuedesk.local` | `QueueDesk!Super2026` |
| Support Agent | `agent1@queuedesk.local`     | `QueueDesk!Agent2026` |

## Mix Commands

| Command                 | Description                                           |
| :---------------------- | :---------------------------------------------------- |
| `mix phx.server`        | Start Phoenix endpoint on `http://localhost:4000`     |
| `mix test`              | Run ExUnit unit, API, and LiveView integration tests  |
| `mix precommit`         | Compile (warnings-as-errors), format, and run tests   |
| `mix ecto.migrate`      | Apply pending Ecto migrations                         |
| `mix ecto.reset`        | Drop, recreate, migrate, and seed the database        |

## License

Released under the [MIT License](LICENSE).
