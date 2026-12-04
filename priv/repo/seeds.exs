# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
alias QueueDesk.Repo
alias QueueDesk.Accounts.{Agent, Role, User}
alias QueueDesk.Audit.AuditLog
alias QueueDesk.Support.{Comment, Queue, Tag, Ticket, TicketActivity, TicketTag}

# 1. Roles
roles_data = [
  %{
    name: "admin",
    description: "Full platform administration, user management, and configuration access"
  },
  %{
    name: "supervisor",
    description: "Queue, tag, and agent management plus ticket escalation and audit access"
  },
  %{
    name: "support_agent",
    description: "Standard support workflow: create, triage, update, comment, and resolve tickets"
  }
]

role_map =
  Enum.into(roles_data, %{}, fn attrs ->
    role =
      case Repo.get_by(Role, name: attrs.name) do
        nil -> Repo.insert!(Role.changeset(%Role{}, attrs))
        existing -> existing
      end

    {role.name, role}
  end)

# 2. Users & Agents
dev_users = [
  %{
    email: "admin@queuedesk.local",
    full_name: "Elena Vance (Admin)",
    password: "QueueDesk!Admin2026",
    role: "admin",
    department: "Northstar Cloud Operations",
    max_capacity: 15,
    is_available: true
  },
  %{
    email: "supervisor@queuedesk.local",
    full_name: "Marcus Sterling (Supervisor)",
    password: "QueueDesk!Super2026",
    role: "supervisor",
    department: "Customer Escalations",
    max_capacity: 25,
    is_available: true
  },
  %{
    email: "agent1@queuedesk.local",
    full_name: "Priya Nair",
    password: "QueueDesk!Agent2026",
    role: "support_agent",
    department: "Technical Support",
    max_capacity: 40,
    is_available: true
  },
  %{
    email: "agent2@queuedesk.local",
    full_name: "Lucas Meyer",
    password: "QueueDesk!Agent2026",
    role: "support_agent",
    department: "Billing & Payments",
    max_capacity: 35,
    is_available: true
  },
  %{
    email: "agent3@queuedesk.local",
    full_name: "Sofia Alvarez",
    password: "QueueDesk!Agent2026",
    role: "support_agent",
    department: "API & Integrations",
    max_capacity: 30,
    is_available: true
  },
  %{
    email: "agent4@queuedesk.local",
    full_name: "Devon Brooks",
    password: "QueueDesk!Agent2026",
    role: "support_agent",
    department: "Enterprise Onboarding",
    max_capacity: 25,
    is_available: false
  }
]

{users_by_email, agents_list} =
  Enum.reduce(dev_users, {%{}, []}, fn u, {u_acc, a_acc} ->
    role = Map.fetch!(role_map, u.role)

    user =
      case Repo.get_by(User, email: u.email) do
        nil ->
          %User{}
          |> User.create_changeset(
            %{email: u.email, full_name: u.full_name, password: u.password},
            role.id
          )
          |> Repo.insert!()

        existing ->
          existing
      end

    agent =
      case Repo.get_by(Agent, user_id: user.id) do
        nil ->
          %Agent{}
          |> Agent.create_changeset(
            %{
              department: u.department,
              max_capacity: u.max_capacity,
              is_available: u.is_available
            },
            user.id
          )
          |> Repo.insert!()

        existing ->
          existing
      end

    {Map.put(u_acc, u.email, user), a_acc ++ [agent]}
  end)

# 3. Queues
queue_defs = [
  %{
    name: "Technical Support",
    slug: "technical-support",
    description: "FlowOps runtime errors, workflow failures, and UI issues"
  },
  %{
    name: "Billing & Payments",
    slug: "billing-payments",
    description: "Invoices, seat upgrades, payment methods, and contract renewals"
  },
  %{
    name: "Account & Access",
    slug: "account-access",
    description: "SSO/SAML configuration, MFA resets, and workspace permissions"
  },
  %{
    name: "API & Integrations",
    slug: "api-integrations",
    description: "Webhook delivery delays, REST/GraphQL rate limits, and ERP connectors"
  },
  %{
    name: "Enterprise Onboarding",
    slug: "enterprise-onboarding",
    description: "Dedicated tenant provisioning, data migration, and rollout support"
  },
  %{
    name: "Security & Compliance",
    slug: "security-compliance",
    description: "SOC 2 documentation, audit exports, and vulnerability inquiries"
  }
]

queues_by_slug =
  Enum.into(queue_defs, %{}, fn q ->
    queue =
      case Repo.get_by(Queue, slug: q.slug) do
        nil -> Repo.insert!(Queue.create_changeset(%Queue{}, q))
        existing -> existing
      end

    {queue.slug, queue}
  end)

# 4. Tags
tag_defs = [
  %{name: "webhook", color: "#6366f1"},
  %{name: "sso", color: "#0ea5e9"},
  %{name: "billing", color: "#10b981"},
  %{name: "sla-risk", color: "#ef4444"},
  %{name: "enterprise", color: "#8b5cf6"},
  %{name: "bug", color: "#f59e0b"},
  %{name: "onboarding", color: "#14b8a6"},
  %{name: "api-v2", color: "#3b82f6"}
]

tags_by_name =
  Enum.into(tag_defs, %{}, fn t ->
    tag =
      case Repo.get_by(Tag, name: t.name) do
        nil -> Repo.insert!(Tag.changeset(%Tag{}, t))
        existing -> existing
      end

    {tag.name, tag}
  end)

# 5. Tickets (only seed if empty)
if Repo.aggregate(Ticket, :count, :id) == 0 do
  admin = Map.fetch!(users_by_email, "admin@queuedesk.local")
  supervisor = Map.fetch!(users_by_email, "supervisor@queuedesk.local")
  agent1_user = Map.fetch!(users_by_email, "agent1@queuedesk.local")
  [_, _, agent1, agent2, agent3, _] = agents_list

  sample_tickets = [
    %{
      subject: "Delayed FlowOps order webhook delivery in eu-west-1",
      description:
        "Customer reports order.dispatched webhooks arriving 12-18 minutes after state transition. Request IDs req_9921a and req_9928c affected.",
      status: "in_progress",
      priority: "urgent",
      queue: "api-integrations",
      agent: agent3,
      creator: agent1_user,
      requester_name: "Hannah Lindqvist",
      requester_email: "hannah.lindqvist@nordicretail.io",
      tags: ["webhook", "sla-risk", "api-v2"],
      comments: [
        %{
          author: agent1_user,
          body: "Captured tenant ID `tnt_nordic_44` and routed to API & Integrations.",
          is_internal: true
        },
        %{
          author: supervisor,
          body: "We are investigating elevated retry latency on the EU webhook dispatcher.",
          is_internal: false
        }
      ]
    },
    %{
      subject: "Okta SAML assertion missing group attribute for ops managers",
      description:
        "After rotating the IdP certificate, users logging in via Okta receive 403 Forbidden because the `flowops_role` claim is empty.",
      status: "open",
      priority: "high",
      queue: "account-access",
      agent: agent1,
      creator: supervisor,
      requester_name: "David Chen",
      requester_email: "dchen@pacificfreight.com",
      tags: ["sso", "enterprise"],
      comments: [
        %{
          author: supervisor,
          body: "Requested the updated SAML XML metadata from customer IT.",
          is_internal: false
        }
      ]
    },
    %{
      subject: "Annual invoice #INV-2026-0812 shows incorrect seat count",
      description:
        "Customer downgraded 15 seasonal warehouse seats in October, but the renewal quote still reflects 120 seats instead of 105.",
      status: "pending",
      priority: "medium",
      queue: "billing-payments",
      agent: agent2,
      creator: agent1_user,
      requester_name: "Claire Dubois",
      requester_email: "finance@veloxlogistics.eu",
      tags: ["billing"],
      comments: [
        %{
          author: admin,
          body: "Verified seat reduction took effect Nov 1; preparing credit memo.",
          is_internal: true
        }
      ]
    },
    %{
      subject: "Workflow step timeout when exporting 50k SKU inventory CSV",
      description:
        "Scheduled nightly inventory sync fails at step 3 with HTTP 504 after 30 seconds when SKU count exceeds 45,000 rows.",
      status: "open",
      priority: "high",
      queue: "technical-support",
      agent: nil,
      creator: agent1_user,
      requester_name: "Rajesh Patel",
      requester_email: "rpatel@apexsupply.co",
      tags: ["bug", "sla-risk"],
      comments: []
    },
    %{
      subject: "Dedicated sandbox provisioning for EMEA rollout",
      description:
        "Enterprise customer starting Phase 2 rollout needs an isolated staging tenant with sample warehouse connectors enabled.",
      status: "in_progress",
      priority: "medium",
      queue: "enterprise-onboarding",
      agent: agent1,
      creator: supervisor,
      requester_name: "Marta Kowalska",
      requester_email: "marta@eurochain.pl",
      tags: ["enterprise", "onboarding"],
      comments: []
    },
    %{
      subject: "Request for 2026 SOC 2 Type II bridge letter",
      description:
        "Security team needs the latest SOC 2 Type II report and bridge letter for annual vendor risk review.",
      status: "resolved",
      priority: "low",
      queue: "security-compliance",
      agent: agent2,
      creator: admin,
      requester_name: "Tomoko Sato",
      requester_email: "secops@kuroda-retail.jp",
      tags: ["enterprise"],
      comments: [
        %{
          author: admin,
          body: "Shared signed NDA portal link with the 2026 SOC 2 package.",
          is_internal: false
        }
      ]
    }
  ]

  now = DateTime.utc_now() |> DateTime.truncate(:second)

  Enum.each(sample_tickets, fn t ->
    queue = Map.fetch!(queues_by_slug, t.queue)
    resolved_at = if t.status in ["resolved", "closed"], do: now, else: nil

    ticket =
      %Ticket{}
      |> Ticket.create_changeset(
        %{
          subject: t.subject,
          description: t.description,
          priority: t.priority,
          queue_id: queue.id,
          assigned_agent_id: t.agent && t.agent.id,
          requester_name: t.requester_name,
          requester_email: t.requester_email
        },
        t.creator.id
      )
      |> Ecto.Changeset.put_change(:status, t.status)
      |> Ecto.Changeset.put_change(:resolved_at, resolved_at)
      |> Repo.insert!()

    Repo.insert!(%TicketActivity{
      ticket_id: ticket.id,
      actor_id: t.creator.id,
      action: "ticket.created",
      new_value: ticket.subject
    })

    Enum.each(t.tags, fn tag_name ->
      tag = Map.fetch!(tags_by_name, tag_name)
      Repo.insert!(%TicketTag{ticket_id: ticket.id, tag_id: tag.id})
    end)

    Enum.each(t.comments, fn c ->
      Repo.insert!(
        Comment.changeset(
          %Comment{},
          %{body: c.body, is_internal: c.is_internal},
          ticket.id,
          c.author.id
        )
      )
    end)
  end)

  Repo.insert!(%AuditLog{
    actor_id: admin.id,
    actor_email: admin.email,
    action: "system.seeded",
    entity_type: "system",
    metadata: %{tickets: length(sample_tickets), queues: length(queue_defs)}
  })
end

IO.puts("QueueDesk database seeded successfully!")
