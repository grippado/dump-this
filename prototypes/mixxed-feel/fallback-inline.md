# Inline fallback (any harness)

When the harness has no subagent or subcommand, the same three roles run as three steps in the main
conversation, in this order, with the same rules as the agent files in `agents/`:

1. Director: write the ArtDirection v1 JSON from the brief and the content. Validate it with
   `tools/validate-art-direction.py` when the repository is available, or check it by hand against the schema.
2. Composer: write the page from the contract.
3. Critic: review the page against the contract, apply at most `criticBudget` rounds of fixes, then stop.

No step starts another agent, runs a pack, opens a URL or publishes. Publishing stays the separate,
explicit step of the skill.
