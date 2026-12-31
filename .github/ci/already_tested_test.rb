# frozen_string_literal: true

require "minitest/autorun"
require_relative "already_tested"

class AlreadyTestedTest < Minitest::Test
  def setup
    @pr = {
      "number" => 12, "merged_at" => "today", "merge_commit_sha" => "merge",
      "base" => { "ref" => "main" },
      "head" => { "repo" => { "full_name" => "org/app" }, "ref" => "topic", "sha" => "head" }
    }
    @run = {
      "id" => 42, "event" => "push", "path" => ".github/workflows/ci.yml",
      "head_sha" => "head", "head_branch" => "topic", "head_repository" => { "full_name" => "org/app" },
      "status" => "completed", "conclusion" => "success", "head_commit" => { "tree_id" => "files" }
    }
    @replies = {
      "commits/merge/pulls" => [@pr],
      "actions/workflows/ci.yml/runs?event=push&head_sha=head&per_page=10" => { "workflow_runs" => [@run] }
    }
  end

  def check(tree = "files")
    tested_run("org/app", "merge", tree) { |path| @replies.fetch(path) }
  end

  def test_reuses_only_the_exact_tree
    assert_equal 42, check
    assert_nil check("different")
  end

  def test_direct_push_or_ambiguous_merge
    @replies["commits/merge/pulls"] = []
    assert_nil check
    @replies["commits/merge/pulls"] = [@pr, @pr]
    assert_nil check
  end

  def test_rejects_forks_and_other_merges
    @pr["merge_commit_sha"] = "older"
    assert_nil check
    @pr["merge_commit_sha"] = "merge"
    @pr["head"]["repo"]["full_name"] = "fork/app"
    assert_nil check
  end

  def test_rejects_wrong_or_incomplete_runs
    { "status" => "in_progress", "conclusion" => "failure", "head_sha" => "old",
      "head_branch" => "different", "head_repository" => nil, "event" => "workflow_dispatch",
      "path" => ".github/workflows/other.yml" }.each do |key, value|
      original = @run[key]
      @run[key] = value
      assert_nil check, key
      @run[key] = original
    end
  end
end
