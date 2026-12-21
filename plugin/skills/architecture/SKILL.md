---
name: architecture
description: "Reviews and improves a codebase's architecture through parallel expert reviewers, verifiers and fixers. Use for an architecture review, layering or modularity cleanup, or a refactor across modules. Triggers: multi-expert review, whole-repo review."
---

# Architecture

- Use workflows.
- Sweep the codebase and separate it into areas/modules to work at in parallel.
- Run a multi-expert review on code architecture through these lenses
  - Clean Architecture: layer boundaries, domain code free of framework and infrastructure types
  - Cross-layer consistency: shapes, nullability, validation and enums agree from frontend to database
  - Modularity, Cohesion and Coupling
  - KISS, YAGNI, Overengineering and Simplifications
  - Testability and test cost: suite time per module, duplicate and fan-out tests, own-module mocks, tests above the cheapest failing level
  - Outdated, unused or deprecated fields, interfaces, functions, ...
  - Unification, best practices and consistency
- Reviewers apply these decision tests:
  - Deletion test: delete the module. Complexity that reappears in its callers means it earns its place.
  - One adapter is a hypothetical seam; two make it real.
  - The interface is the test surface.
- A finding cites a failed decision test, a gate threshold or a written project rule. The simpler design wins a conflict.
- Thresholds come from the project's own gates: its linter config and its structure tests.
  A project without them gets each missing gate as a finding, with the handbook template as its start.
  Reviewers report each violation as a finding.
- Run one Opus reviewer per area as a workflow stage; each writes its findings to a file before it returns.
- Run Sonnet verifiers and refuters on the findings as a batch of direct `nico:verifier` Agent calls, outside the workflow script.
  A workflow stage runs on the [settings' workflow model](../../../claude/global.md#models-and-subagents), never on Sonnet.
- Run Opus fixers and implementers as workflow stages.
- Keep the workflows lean and efficient.
  - Bundle reviews, tests and gates on the main branch or a common base branch.
  - You may even use just one branch or one worktree for all of this.
  - Choose the codebase split accordingly.

If you find any bugs or issues along the way, fix them directly as part of the workflow.
