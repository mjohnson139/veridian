# How-to spec: Use OpenAI Symphony with your own project

> Practical implementation guide for using OpenAI Symphony with a Linear-backed project workflow.

## 1. What you are building

You are not “installing a model.” You are setting up a **ticket-driven agent orchestrator**:

```text
Linear issue → dedicated workspace → Codex agent run → Linear progress/comment/state updates → PR/handoff
```

OpenAI Symphony is best understood as a long-running service that reads work from an issue tracker, creates isolated per-issue workspaces, and runs coding-agent sessions inside them. In the public implementation/spec, Linear is the primary issue-tracker substrate.

## 2. Mental model

Treat Symphony as a **daemonized engineering teammate** that pulls from Linear.

- **Linear** is the queue, state machine, and audit surface.
- **`WORKFLOW.md`** is the manager’s playbook.
- **Codex** is the worker.
- **GitHub/GitLab PR review and CI** are the safety net.
- **Human review** remains the gate before merge.

## 3. Prerequisites

You need:

1. **A repo that agents can safely work in**
   - deterministic setup
   - clear tests
   - clear lint/typecheck commands
   - preferably strong CI

2. **A Linear workspace**
   - one project dedicated to the repo or workstream
   - known workflow states

3. **A Linear API key**
   - store it as `LINEAR_API_KEY`
   - use a least-privilege user/key scoped to the relevant team/project where possible

4. **Codex available locally or on your agent host**
   - Symphony expects a coding-agent executable that supports Codex app-server mode
   - the public spec names `codex app-server` as the default command shape

5. **A workspace root**
   - a directory where Symphony can create one subdirectory per Linear issue

## 4. Recommended Linear setup

Create or pick one Linear project. Note its **project slug**, not just the display name.

Recommended states:

| Linear state | Meaning for Symphony |
|---|---|
| `Backlog` | Human planning only; Symphony should ignore |
| `Todo` | Eligible for agent pickup |
| `In Progress` | Agent is actively working or continuing |
| `Human Review` | Agent has produced proof/PR/notes and is waiting |
| `Merging` | Optional handoff state for post-review merge work |
| `Done` | Terminal; Symphony should stop/clean up |
| `Canceled`, `Duplicate` | Terminal |

Use Linear blockers/dependencies for sequencing. Symphony’s model treats blocked issues as ineligible until blockers are no longer active, which lets a set of tickets behave like an execution DAG.

## 5. Repo setup

Add a `WORKFLOW.md` at the root of your repo. This is the main contract between your project and Symphony.

Recommended structure:

```text
your-repo/
  WORKFLOW.md
  README.md
  package.json / pyproject.toml / mix.exs / etc.
  .github/workflows/ci.yml
```

Your repo should expose obvious commands:

```bash
make setup
make test
make lint
make typecheck
make ci
```

Agents do much better when the repo has one canonical command for validation.

## 6. Minimal `WORKFLOW.md`

Start with this template and customize the comments, commands, and states:

```markdown
---
tracker:
  kind: linear
  api_key: $LINEAR_API_KEY
  project_slug: "your-linear-project-slug"
  active_states:
    - Todo
    - In Progress
  terminal_states:
    - Done
    - Canceled
    - Cancelled
    - Duplicate

polling:
  interval_ms: 30000

workspace:
  root: ~/symphony-workspaces/your-project

hooks:
  timeout_ms: 120000
  after_create: |
    git clone git@github.com:YOUR_ORG/YOUR_REPO.git .
  before_run: |
    git fetch origin main
    git checkout main
    git pull --ff-only origin main
    if [ -f package.json ]; then npm install; fi
    if [ -f pyproject.toml ]; then python -m pip install -e .; fi

agent:
  max_concurrent_agents: 3
  max_turns: 20

codex:
  command: "codex app-server"
  thread_sandbox: workspace-write
---

You are working on Linear issue {{ issue.identifier }}.

Title: {{ issue.title }}
State: {{ issue.state }}
Priority: {{ issue.priority }}
URL: {{ issue.url }}

Description:

{{ issue.description }}

## Operating rules

1. Work only inside this issue's workspace.
2. Do not edit secrets, credentials, billing code, production deployment configuration, or destructive migration logic unless the issue explicitly asks for it.
3. Before coding, create or update one persistent Linear comment titled `## Codex Workpad`.
4. Keep the workpad updated in place. Do not create noisy duplicate progress comments.
5. Move the issue to `In Progress` when you start implementation.
6. Create a branch named from the Linear issue identifier, for example `abc-123-short-title`.
7. Implement the smallest complete change that satisfies the issue.
8. Run validation:
   - install/build command: `<fill in>`
   - tests: `<fill in>`
   - lint/typecheck: `<fill in>`
9. Open a pull request when ready.
10. Attach the PR to the Linear issue.
11. Move the issue to `Human Review` only after:
    - code is committed
    - PR is open
    - relevant tests pass or failures are clearly explained
    - the workpad contains plan, validation, and notes
12. If blocked, explain the blocker in the workpad and leave the issue in a state humans can understand.
13. If the issue is too broad, propose child issues rather than expanding scope silently.

## Workpad format

Use exactly one persistent comment per issue:

```text
## Codex Workpad

### Plan
- [ ] Step 1
- [ ] Step 2

### Acceptance Criteria
- [ ] Criterion 1
- [ ] Criterion 2

### Validation
- [ ] Tests: `<command>`
- [ ] Lint/typecheck: `<command>`

### PR
- Link: `<url or pending>`

### Notes
- `<timestamp>`: concise progress note

### Blockers
- None
```
```

## 7. Workspace behavior

Symphony creates or reuses a deterministic workspace for each issue.

Recommended workspace policy:

```text
~/symphony-workspaces/
  your-project/
    ABC-123/
    ABC-124/
    ABC-125/
```

Use:

- `after_create` for first clone/bootstrap
- `before_run` for safe sync before each attempt
- explicit workspace-root containment
- deterministic branch naming

Avoid destructive resets unless your workflow explicitly documents them.

## 8. Agent-to-Linear writes

Symphony is mainly the scheduler/runner/tracker reader. Ticket mutations, such as comments, state transitions, and PR links, are typically performed by the coding agent through tools available in the workflow/runtime environment.

Recommended allowed Linear writes:

- read current issue
- read workflow states
- update current issue state
- create/update one workpad comment
- attach PR link
- create related follow-up issues only when explicitly allowed

Avoid giving the agent broad workspace-wide write permissions.

## 9. Issue template for humans

Use this as your default Linear issue template:

```markdown
## Goal

What should change?

## Context

Relevant files, systems, docs, or prior decisions.

## Acceptance criteria

- [ ] 
- [ ] 
- [ ] 

## Validation

Expected commands:
- `make test`
- `make lint`
- `make typecheck`

## Out of scope

What the agent should not touch.

## Risk level

Low / Medium / High

## Human review notes

Anything reviewers should pay attention to.
```

Good tickets are the substrate. Symphony works best when issues are clear, testable, and small enough to review.

## 10. Safety spec

Minimum guardrails:

```yaml
agent:
  max_concurrent_agents: 1
  max_turns: 10

codex:
  command: "codex app-server"
  thread_sandbox: workspace-write
```

Start with `max_concurrent_agents: 1` until you trust the loop. Then move to 2–3.

Recommended restrictions:

- no production credentials in the workspace
- no write access to production infrastructure
- use a bot GitHub identity
- use a limited Linear API key
- require PR review before merge
- require CI before merge
- block high-risk issues from agent pickup with a label or non-active state
- keep destructive migrations, auth changes, and billing changes human-gated

## 11. Runbook

### First run

```bash
export LINEAR_API_KEY="lin_api_..."
cd /path/to/your-repo

# Depending on the reference implementation you use:
symphony --workflow ./WORKFLOW.md
```

The public Elixir implementation is a reference implementation, not a fully productized platform. Treat the public repo as a pattern and spec you adapt to your environment.

### Pilot procedure

1. Create a Linear project called `Agent Pilot`.
2. Add 3–5 low-risk issues.
3. Put only one issue into `Todo`.
4. Start Symphony with concurrency `1`.
5. Watch:
   - Linear issue state
   - Codex workpad comment
   - workspace directory
   - git branch/commits
   - PR creation
   - test output
6. Review the PR manually.
7. Only after 3–5 successful runs, increase concurrency.

## 12. Definition of done for your Symphony rollout

You are ready to use it on real project work when:

- `WORKFLOW.md` is committed and reviewed
- Linear states are mapped and documented
- API key is least-privilege
- workspace root is isolated
- agents can clone/setup/test the repo without human intervention
- agents create exactly one workpad comment per issue
- agents open PRs instead of pushing directly to main
- CI blocks merge
- humans understand when to use `Backlog`, `Todo`, `Human Review`, and `Done`
- you have a stop procedure: move issue out of active states or stop the Symphony process

## 13. Recommended first issues

Good starter tickets:

```text
Add missing unit tests for <small module>
Fix typo/formatting in docs
Refactor one small function with no behavior change
Add logging around one non-critical path
Update one dependency and fix resulting tests
Create an implementation plan for <feature>, no code changes
```

Bad starter tickets:

```text
Redesign auth
Change billing flow
Migrate production database
Refactor entire app
Improve performance everywhere
Fix flaky tests broadly
```

## 14. Operational checklist

Before turning Symphony loose on real work:

- [ ] Create a dedicated Linear project or team scope
- [ ] Define active states and terminal states
- [ ] Generate a least-privilege Linear API key
- [ ] Create an isolated workspace root
- [ ] Add `WORKFLOW.md` to the repo
- [ ] Add clear setup/test/lint commands
- [ ] Configure CI to block merge
- [ ] Configure bot Git identity
- [ ] Start with one low-risk issue
- [ ] Review all PRs manually
- [ ] Increase concurrency only after successful pilot runs

## 15. References

Primary public sources to review before production use:

- OpenAI Symphony announcement: <https://openai.com/index/open-source-codex-orchestration-symphony/>
- OpenAI Symphony GitHub repo: <https://github.com/openai/symphony>
- Symphony public spec: <https://github.com/openai/symphony/blob/main/SPEC.md>
- Symphony Elixir reference implementation README: <https://github.com/openai/symphony/blob/main/elixir/README.md>
- Codex App Server docs: <https://developers.openai.com/codex/app-server>
- Linear developer docs: <https://linear.app/developers>
- Linear GraphQL/API docs: <https://linear.app/developers/graphql>
- Linear webhooks docs: <https://linear.app/developers/webhooks>
- Linear API keys and webhooks docs: <https://linear.app/docs/api-and-webhooks>
