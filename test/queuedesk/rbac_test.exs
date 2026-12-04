defmodule QueueDesk.RBACTest do
  use ExUnit.Case, async: true

  alias QueueDesk.RBAC

  test "admin has all permissions" do
    for perm <- RBAC.all_permissions() do
      assert RBAC.has_permission?("admin", perm)
    end
  end

  test "supervisor can read users and audit logs but cannot manage users" do
    assert RBAC.has_permission?("supervisor", "queues:manage")
    assert RBAC.has_permission?("supervisor", "audit:read")
    assert RBAC.has_permission?("supervisor", "users:read")
    refute RBAC.has_permission?("supervisor", "users:manage")
  end

  test "support_agent can work tickets but cannot manage queues or read audit logs" do
    assert RBAC.has_permission?("support_agent", "tickets:create")
    assert RBAC.has_permission?("support_agent", "tickets:comment")
    assert RBAC.has_permission?("support_agent", "queues:read")
    refute RBAC.has_permission?("support_agent", "queues:manage")
    refute RBAC.has_permission?("support_agent", "audit:read")
    refute RBAC.has_permission?("support_agent", "users:manage")
  end
end
