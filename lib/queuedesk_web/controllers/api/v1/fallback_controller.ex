defmodule QueueDeskWeb.API.V1.FallbackController do
  use QueueDeskWeb, :controller

  alias QueueDeskWeb.API.V1.JSONHelpers

  def call(conn, {:error, :not_found}) do
    conn
    |> put_status(:not_found)
    |> json(%{error: %{code: "NOT_FOUND", message: "Resource not found"}})
  end

  def call(conn, {:error, :invalid_credentials}) do
    conn
    |> put_status(:unauthorized)
    |> json(%{error: %{code: "UNAUTHORIZED", message: "Invalid email or password"}})
  end

  def call(conn, {:error, :invalid_role}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{error: %{code: "VALIDATION_ERROR", message: "Invalid role specified"}})
  end

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "VALIDATION_ERROR",
        message: "Validation failed",
        details: JSONHelpers.translate_errors(changeset)
      }
    })
  end
end
