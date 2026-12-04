# shellcheck shell=bash
# skill-hooks.sh – reads the hook commands a plugin SKILL.md declares in its frontmatter

skill_hook_commands() {
  awk 'NR == 1 && /^---/ { fm = 1; next } fm && /^---/ { exit }
    fm && sub(/^[ \t]*command:[ \t]*/, "") { print }' "$1" | sed -E "s/^'(.*)'$/\1/; s/''/'/g"
}
