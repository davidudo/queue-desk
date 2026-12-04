defmodule QueueDeskWeb.Router do
  use QueueDeskWeb, :router

  import QueueDeskWeb.Auth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {QueueDeskWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_user
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug :fetch_api_user
  end

  pipeline :api_authenticated do
    plug :require_api_user
  end

  # Health & readiness probes
  scope "/", QueueDeskWeb do
    get "/health", HealthController, :health
    get "/ready", HealthController, :ready
  end

  # Browser authentication & LiveView routes
  scope "/", QueueDeskWeb do
    pipe_through :browser

    get "/", PageController, :home
    post "/login", SessionController, :create
    delete "/logout", SessionController, :delete

    live_session :public,
      on_mount: [{QueueDeskWeb.Auth, :mount_current_user}] do
      live "/login", LoginLive
    end

    live_session :authenticated,
      on_mount: [{QueueDeskWeb.Auth, :ensure_authenticated}] do
      live "/dashboard", DashboardLive
      live "/tickets", TicketsLive
      live "/tickets/:id", TicketDetailLive
    end

    live_session :admin,
      on_mount: [{QueueDeskWeb.Auth, {:require_permission, "queues:read"}}] do
      live "/admin", AdminLive
    end
  end

  # Versioned JSON REST API
  scope "/api/v1", QueueDeskWeb.API.V1 do
    pipe_through :api

    post "/auth/login", AuthController, :login

    scope "/" do
      pipe_through :api_authenticated

      post "/auth/logout", AuthController, :logout
      get "/auth/me", AuthController, :me

      get "/dashboard/summary", DashboardController, :summary

      get "/tickets", TicketController, :index
      post "/tickets", TicketController, :create
      get "/tickets/:id", TicketController, :show
      patch "/tickets/:id", TicketController, :update
      post "/tickets/:id/comments", TicketController, :add_comment
      post "/tickets/:id/tags", TicketController, :add_tag
      delete "/tickets/:id/tags/:tag_id", TicketController, :remove_tag

      get "/admin/queues", AdminController, :list_queues
      post "/admin/queues", AdminController, :create_queue
      patch "/admin/queues/:id", AdminController, :update_queue

      get "/admin/tags", AdminController, :list_tags
      post "/admin/tags", AdminController, :create_tag
      delete "/admin/tags/:id", AdminController, :delete_tag

      get "/admin/agents", AdminController, :list_agents
      patch "/admin/agents/:id", AdminController, :update_agent

      get "/admin/users", AdminController, :list_users
      post "/admin/users", AdminController, :create_user
      patch "/admin/users/:id/role", AdminController, :update_user_role

      get "/admin/audit-logs", AdminController, :list_audit_logs
    end
  end

  # Enable LiveDashboard in development
  if Application.compile_env(:queuedesk, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: QueueDeskWeb.Telemetry
    end
  end
end
