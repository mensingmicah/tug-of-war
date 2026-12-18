# Triage labels

The label names who picks the issue up. An `agent:` label is applied only once the issue is fully specified (`docs/agents/issue-tracker.md`).

| Label | Meaning | Role in skills that use canonical triage roles |
|---|---|---|
| `needs-triage` | Not yet evaluated | `needs-triage` |
| `needs-info` | Waiting on more information before it can be specified | `needs-info` |
| `agent:claude-code` | Fully specified; a Claude Code session can run it unattended | `ready-for-agent` |
| `agent:antigravity` | Fully specified and self-contained; Antigravity can run it unattended | `ready-for-agent` |
| `agent:claude-chat` | A decision for a design session with Micah | `ready-for-human` |
| `agent:micah` | A step only Micah can do by hand | `ready-for-human` |
| `wontfix` | Will not be actioned | `wontfix` |

When a skill says to apply the ready-for-agent label, the issue's `Suggested:` line decides: `Antigravity-eligible: yes` gets `agent:antigravity`, otherwise `agent:claude-code`.

When a skill says to apply the ready-for-human label: a decision gets `agent:claude-chat`, and anything else Micah must do personally gets `agent:micah`.

**`agent:micah` is the last resort.** Use it only for a step no agent can do: one that needs Micah's own sign-in, payment, signature or physical presence. The issue says in one line why an agent can't do it. If an agent could do the step with access it doesn't have yet, say which access, so Micah can grant it once and hand the step over.
