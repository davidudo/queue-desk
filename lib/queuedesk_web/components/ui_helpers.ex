defmodule QueueDeskWeb.UIHelpers do
  @moduledoc """
  Shared formatting and styling helpers for LiveView templates.
  """

  def format_label(nil), do: "—"

  def format_label(value) when is_binary(value) do
    value
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  def status_badge_class("open"), do: "badge-info"
  def status_badge_class("in_progress"), do: "badge-warning"
  def status_badge_class("pending"), do: "badge-secondary"
  def status_badge_class("resolved"), do: "badge-success"
  def status_badge_class("closed"), do: "badge-ghost"
  def status_badge_class(_), do: "badge-ghost"

  def priority_badge_class("urgent"), do: "badge-error"
  def priority_badge_class("high"), do: "badge-warning"
  def priority_badge_class("medium"), do: "badge-info"
  def priority_badge_class("low"), do: "badge-ghost"
  def priority_badge_class(_), do: "badge-ghost"

  def format_datetime(nil), do: "—"

  def format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%b %d, %Y %H:%M UTC")
  end
end
