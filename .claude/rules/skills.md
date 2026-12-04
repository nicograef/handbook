---
paths: "plugin/skills/**"
---

# Skill conventions

- One directory per skill; `SKILL.md` is required. At most one level of reference files, each named for its content (`lead.md`, `programme.md`) and introduced with when to open it.
- Frontmatter: `description` is third person: what first, then when, with the trigger words. It loads in every session, so ≤ 250 characters. Optional: `argument-hint`, `allowed-tools` and `hooks`.
- `allowed-tools` pre-approves the listed tools only for the turn that invokes the skill; deny rules still win. Scope `Bash` to the commands the skill runs.
- `hooks` register when the skill is invoked and stay for the rest of the session. A plugin skill names its scripts under `${CLAUDE_PLUGIN_ROOT}`.
- Keep skills high-level and short. Name goal, steps and lenses; agents choose their own methods. A skill edit changes only what was asked and keeps the owner's wording.
- Body ≤ 120 lines. Gotchas and hard constraints come first. Write only what the model would get wrong without the file; it knows general practice.
- Prefer positive instructions; reserve "never" for hazards.
