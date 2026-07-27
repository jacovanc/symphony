defmodule SymphonyElixir.BlockedIssueStoreTest do
  use ExUnit.Case

  alias SymphonyElixir.BlockedIssueStore
  alias SymphonyElixir.Tracker.Issue

  setup do
    path =
      Path.join(
        System.tmp_dir!(),
        "symphony-blocked-#{System.unique_integer([:positive, :monotonic])}.json"
      )

    previous_path = Application.get_env(:symphony_elixir, :blocked_issue_state_file)
    Application.put_env(:symphony_elixir, :blocked_issue_state_file, path)

    on_exit(fn ->
      if previous_path do
        Application.put_env(:symphony_elixir, :blocked_issue_state_file, previous_path)
      else
        Application.delete_env(:symphony_elixir, :blocked_issue_state_file)
      end

      File.rm(path)
    end)

    :ok
  end

  test "persists the metadata needed to keep an issue blocked across restarts" do
    blocked_at = DateTime.utc_now()

    blocked = %{
      "issue-25" => %{
        identifier: "GH-25",
        issue: %Issue{id: "issue-25", identifier: "GH-25", url: "https://example.org/issues/25"},
        worker_host: "worker-1",
        workspace_path: "/workspaces/GH-25",
        session_id: "session-25",
        error: "usage limit",
        blocked_at: blocked_at,
        last_codex_message: %{not: "persisted"}
      }
    }

    assert :ok = BlockedIssueStore.save(blocked)

    assert %{
             "issue-25" => %{
               identifier: "GH-25",
               issue: nil,
               issue_url: "https://example.org/issues/25",
               worker_host: "worker-1",
               workspace_path: "/workspaces/GH-25",
               session_id: "session-25",
               error: "usage limit",
               blocked_at: restored_blocked_at,
               last_codex_message: nil
             }
           } = BlockedIssueStore.load()

    assert DateTime.compare(restored_blocked_at, blocked_at) == :eq
  end
end
