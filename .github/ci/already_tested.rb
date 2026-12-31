# frozen_string_literal: true

require "json"
require "open3"

def merged_pr(pulls, repo, sha)
  merged = pulls.select { |pr| pr["merged_at"] && pr["merge_commit_sha"] == sha }
  return unless merged.one?

  pr = merged.first
  head = pr.fetch("head")
  return unless pr.dig("base", "ref") == "main" && head.dig("repo", "full_name") == repo
  return if head["ref"] == "main"

  pr
end

def branch_run(runs, repo, head)
  runs.fetch("workflow_runs").find do |candidate|
    candidate["head_sha"] == head["sha"] && candidate["head_branch"] == head.fetch("ref") &&
      candidate.dig("head_repository", "full_name") == repo &&
      candidate["path"] == ".github/workflows/ci.yml" && candidate["event"] == "push"
  end
end

def tested_run(repo, sha, tree)
  pr = merged_pr(yield("commits/#{sha}/pulls"), repo, sha)
  return unless pr

  head = pr.fetch("head")
  runs = yield "actions/workflows/ci.yml/runs?event=push&head_sha=#{head.fetch("sha")}&per_page=10"
  run = branch_run(runs, repo, head)
  return unless run && run["status"] == "completed" && run["conclusion"] == "success"

  run.fetch("id") if run.dig("head_commit", "tree_id") == tree
end

if $PROGRAM_NAME == __FILE__
  repo = ENV.fetch("GITHUB_REPOSITORY")
  tree, status = Open3.capture2("git", "rev-parse", "HEAD^{tree}")
  abort "Could not read the checked-out tree" unless status.success?

  run = tested_run(repo, ENV.fetch("GITHUB_SHA"), tree.strip) do |path|
    output, status = Open3.capture2("gh", "api", "repos/#{repo}/#{path}")
    abort "GitHub lookup failed" unless status.success?
    JSON.parse(output)
  end
  warn "Reusing successful run #{run} for tree #{tree.strip}" if run
  puts "tested=#{!run.nil?}"
end
