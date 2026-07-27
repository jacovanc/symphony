defmodule SymphonyElixir.BlockedIssueStore do
  @moduledoc false

  require Logger

  @spec load() :: map()
  def load do
    case state_file() do
      nil ->
        %{}

      path ->
        with {:ok, contents} <- File.read(path),
             {:ok, entries} when is_list(entries) <- Jason.decode(contents) do
          Enum.reduce(entries, %{}, fn entry, blocked ->
            case decode_entry(entry) do
              {issue_id, decoded_entry} -> Map.put(blocked, issue_id, decoded_entry)
              :error -> blocked
            end
          end)
        else
          {:error, :enoent} ->
            %{}

          error ->
            Logger.warning("Failed to load blocked issue state path=#{path}: #{inspect(error)}")
            %{}
        end
    end
  end

  @spec save(map()) :: :ok
  def save(blocked) when is_map(blocked) do
    case state_file() do
      nil ->
        :ok

      path ->
        entries = Enum.map(blocked, fn {issue_id, entry} -> encode_entry(issue_id, entry) end)
        temporary_path = path <> ".tmp"

        with :ok <- File.mkdir_p(Path.dirname(path)),
             :ok <- File.write(temporary_path, Jason.encode_to_iodata!(entries)),
             :ok <- File.rename(temporary_path, path) do
          :ok
        else
          {:error, reason} ->
            Logger.warning("Failed to save blocked issue state path=#{path}: #{inspect(reason)}")
            :ok
        end
    end
  end

  defp state_file do
    Application.get_env(:symphony_elixir, :blocked_issue_state_file)
  end

  defp encode_entry(issue_id, entry) do
    %{
      "issue_id" => issue_id,
      "identifier" => Map.get(entry, :identifier),
      "issue_url" => issue_url(entry),
      "worker_host" => Map.get(entry, :worker_host),
      "workspace_path" => Map.get(entry, :workspace_path),
      "session_id" => Map.get(entry, :session_id),
      "error" => Map.get(entry, :error),
      "blocked_at" => encode_datetime(Map.get(entry, :blocked_at))
    }
  end

  defp decode_entry(%{"issue_id" => issue_id} = entry) when is_binary(issue_id) do
    {issue_id,
     %{
       issue_id: issue_id,
       identifier: entry["identifier"] || issue_id,
       issue: nil,
       issue_url: entry["issue_url"],
       worker_host: entry["worker_host"],
       workspace_path: entry["workspace_path"],
       session_id: entry["session_id"],
       error: entry["error"],
       blocked_at: decode_datetime(entry["blocked_at"]),
       last_codex_message: nil,
       last_codex_event: nil,
       last_codex_timestamp: nil
     }}
  end

  defp decode_entry(_entry), do: :error

  defp issue_url(%{issue: %SymphonyElixir.Tracker.Issue{url: url}}), do: url
  defp issue_url(entry), do: Map.get(entry, :issue_url)

  defp encode_datetime(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)
  defp encode_datetime(_datetime), do: nil

  defp decode_datetime(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, datetime, _offset} -> datetime
      _ -> nil
    end
  end

  defp decode_datetime(_value), do: nil
end
