#!/usr/bin/env bash
# check-repo.sh – repo self-check for the handbook knowledge base.
#
# Usage:
#   scripts/check-repo.sh [all|<stage>]    # `make help` lists the stages
#
# What it does:
#   1. Runs the named stage, or every stage for `all` (the default). A stage is a
#      check_<stage> function; the "## <stage>:" line above it feeds `make help`.
#   2. Logs each violation to stderr and exits 1 if any stage found one
#
# Idempotent: reads only, never writes.

# shellcheck disable=SC2317,SC2329 # stages run by name as check_$STAGE; shellcheck before 0.11 reports that as SC2317
set -euo pipefail

STAGE="${1:-all}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

FAILED=0

log() {
  printf 'check-repo: %s\n' "$*" >&2
  FAILED=1
}

# Content directories the README indexes as its file index.
INDEX_DIRS=(guides reference templates dotfiles scripts claude plugin)

# Subtrees of INDEX_DIRS the README links as one folder. Plugin skills describe themselves
# in their frontmatter.
INDEX_FOLDERS=(plugin/skills)

# Tracked top-level folders the README does not index, as "<dir>|<reason>".
INDEX_EXCLUDE=(
  ".claude|the repo's own rules and Stop hook are harness config"
  "docs|PRDs and plans are work files"
  ".github|the handbook's own CI workflow, not a file a project copies"
)

LANG_ALLOW=(
  "claude/global.md"
  "dotfiles/nvim/cheatsheet.md"
  "guides/neovim.md"
)

# Accepted history-word hits, as "<file>|<word>|<reason>". Every entry names its reason.
HISTORY_ALLOW=(
  "claude/global.md|previously|the current-state rule names the banned word"
  "plugin/skills/architecture/SKILL.md|deprecated|deprecated code is a review lens"
  "plugin/skills/cleanup/SKILL.md|deprecated|deprecated code is a pass the skill removes"
  "plugin/skills/distill/SKILL.md|previously|the skill names the word as residue to cut"
)

# The prose caps and the history-word scan; check_prose and check_history run it on prose_md.
CHECK_DOCS=plugin/scripts/check-docs.sh

# Skill description cap enforced by check_skills; stated in .claude/rules/skills.md.
SKILL_MAX_DESC=250
SKILL_MAX_BODY=120

# Every tracked path, listed once: TRACKED_LIST keeps git's order, TRACKED is the membership set.
TRACKED_LIST=()
declare -A TRACKED=()
while IFS= read -r -d '' path; do
  TRACKED_LIST+=("$path")
  TRACKED[$path]=1
done < <(git ls-files -z)

# The content stages read what a session wrote: tracked and untracked unignored paths on disk.
# Untracked work files under docs/ wait until they are tracked.
CONTENT_LIST=()
while IFS= read -r -d '' path; do
  [[ -e "$path" ]] || continue
  [[ -v "TRACKED[$path]" || "$path" != docs/* ]] || continue
  CONTENT_LIST+=("$path")
done < <(git ls-files -z --cached --others --exclude-standard)

# list_glob prints every path of array $1 matching one of the globs after it, where * also matches /.
list_glob() {
  local -n list="$1"
  shift
  local path glob
  for path in "${list[@]}"; do
    for glob; do
      # shellcheck disable=SC2053 # the right side is a glob on purpose
      if [[ "$path" == $glob ]]; then printf '%s\n' "$path"; break; fi
    done
  done
}

tracked() {
  list_glob TRACKED_LIST "$@"
}

content() {
  list_glob CONTENT_LIST "$@"
}

content_md() {
  content '*.md'
}

# prose_md lists the Markdown files subject to the prose caps: content_md minus the
# transient plan artifacts under docs/plans/.
prose_md() {
  content_md | grep -v '^docs/plans/'
}

# strip_code blanks fenced code blocks and removes inline backtick spans from stdin so
# checks skip code samples. Blank lines keep the line numbers of the input.
strip_code() {
  awk '
    /^[[:space:]]*```/ { fence = !fence; print ""; next }
    fence { print ""; next }
    { gsub(/`[^`]*`/, ""); print }
  '
}

# md_links prints the target of every inline Markdown link in file $1, code skipped.
md_links() {
  strip_code < "$1" | grep -oE '\]\([^)]+\)' | sed -E 's/^\]\(//; s/\)$//' || true
}

# heading_slugs prints the GitHub heading slug of every ATX heading in a Markdown file,
# one per line. Frontmatter and fenced code do not count; a repeated slug gets the
# first unused suffix -1, -2, as GitHub assigns them.
heading_slugs() {
  perl -CSD -ne '
    if ($. == 1 && /^---\s*$/) { $fm = 1; next }
    if ($fm) { $fm = 0 if /^---\s*$/; next }
    if (/^\s*(```|~~~)/) { $fence = !$fence; next }
    next if $fence;
    next unless /^ {0,3}#{1,6}\s+(.*?)\s*#*\s*$/;
    $h = $1;
    $h =~ s/\[([^\]]*)\]\([^)]*\)/$1/g;
    $h =~ tr/`*//d;
    $h = lc $h;
    $h =~ s/[^\p{L}\p{N}\p{M} _-]//g;
    $h =~ tr/ /-/;
    ($s, $n) = ($h, $seen{$h} || 1);
    $s = "$h-" . $n++ while $used{$s};
    ($seen{$h}, $used{$s}) = ($n, 1);
    print "$s\n";
  ' "$1"
}

## links: verify every relative Markdown link resolves on disk, #anchors included (GitHub heading slugs)
check_links() {
  local file dir target path anchor resolved slug
  local -A slugged=() anchors=()
  while IFS= read -r file; do
    dir="$(dirname "$file")"
    while IFS= read -r target; do
      [[ -z "$target" ]] && continue
      case "$target" in
        http://*|https://*|mailto:*|tel:*) continue ;;
      esac
      path="${target%%#*}"
      anchor=""
      [[ "$target" == *"#"* ]] && anchor="${target#*#}"
      if [[ -z "$path" ]]; then
        resolved="$file"
      elif [[ "$path" = /* ]]; then
        resolved="$path"
      else
        resolved="$dir/$path"
      fi
      if [[ ! -e "$resolved" ]]; then
        log "dead link in $file -> $target"
        continue
      fi
      [[ -z "$anchor" || "$resolved" != *.md || ! -f "$resolved" ]] && continue
      if [[ ! -v "slugged[$resolved]" ]]; then
        slugged[$resolved]=1
        while IFS= read -r slug; do anchors["$resolved#$slug"]=1; done < <(heading_slugs "$resolved")
      fi
      if [[ ! -v "anchors[$resolved#$anchor]" ]]; then
        log "dead anchor in $file -> $target: no heading with slug #$anchor"
      fi
    done < <(md_links "$file")
  done < <(content_md)
}

## lint: run shellcheck on every tracked shell script
check_lint() {
  if ! command -v shellcheck >/dev/null 2>&1; then
    log "shellcheck not installed"
    return
  fi
  local out scripts=()
  mapfile -t scripts < <(content 'scripts/*.sh' 'install.sh' 'claude/*.sh' 'templates/*.sh' \
                    'dotfiles/.bash_aliases' 'plugin/scripts/*.sh' 'plugin/skills/*/*.sh')
  if (( ${#scripts[@]} == 0 )); then
    log "no shell script found to lint"
    return
  fi
  # One file per process, so each report reaches the pipe in one write; -x follows scripts/lib.
  if ! out="$(printf '%s\0' "${scripts[@]}" | xargs -0 -n1 -P"$(nproc)" shellcheck -x 2>&1)"; then
    log "shellcheck failed"
    printf '%s\n' "$out" >&2
  fi
}

## readme: verify README.md indexes every content file and vice-versa, and every top-level folder is indexed or excluded
check_readme() {
  local readme="README.md" target file folder entry covered d
  local -a links=()
  local -A linked=()
  # All relative links the README points at (anchors stripped).
  while IFS= read -r target; do
    target="${target%%#*}"
    [[ -n "$target" ]] || continue
    links+=("$target")
    linked[$target]=1
  done < <(md_links "$readme")

  # Every file in an index dir must appear in the README, or its folder for INDEX_FOLDERS.
  local index_globs=()
  for d in "${INDEX_DIRS[@]}"; do index_globs+=("$d/*"); done
  while IFS= read -r file; do
    for d in "${INDEX_FOLDERS[@]}"; do
      [[ "$file" == "$d/"* ]] && continue 2
    done
    [[ -v "linked[$file]" ]] || log "not indexed in README.md: $file"
  done < <(content "${index_globs[@]}")
  for d in "${INDEX_FOLDERS[@]}"; do
    [[ -v "linked[$d/]" ]] || log "not indexed in README.md: $d/"
  done

  # Every tracked top-level folder is indexed or excluded with a reason.
  local -A folders=()
  for file in "${TRACKED_LIST[@]}"; do
    [[ "$file" == */* ]] && folders[${file%%/*}]=1
  done
  while IFS= read -r folder; do
    covered=false
    for d in "${INDEX_DIRS[@]}"; do [[ "$d" == "$folder" || "$d" == "$folder/"* ]] && covered=true; done
    for entry in "${INDEX_EXCLUDE[@]}"; do [[ "$entry" == "$folder|"* ]] && covered=true; done
    [[ "$covered" == true ]] || log "top-level folder neither indexed nor excluded: $folder/"
  done < <(printf '%s\n' "${!folders[@]}" | sort)

  # A README link to a file on disk must name a tracked file; check_links reports dead ones.
  for target in "${links[@]}"; do
    if [[ -f "$target" && ! -v "TRACKED[$target]" ]]; then
      log "README.md indexes an untracked file: $target"
    fi
  done
}

# Handbook raw URLs, host and repo written with escaped dots so this file never matches itself.
RAW_URL_RE='raw\.githubusercontent\.com/nicograef/handbook/[^/[:space:]]+/[^[:space:]"'\''`)<>|]+'

# Files whose hook commands and Bash allow rules name scripts.
HOOK_FILES=(claude/settings.json .claude/settings.json plugin/hooks/hooks.json)

PLUGIN_MANIFEST=plugin/.claude-plugin/plugin.json
PLUGIN_MARKETPLACE=plugin/.claude-plugin/marketplace.json

# resolve_home_claude maps a ~/.claude/<rest> path to its repo origin through the install
# table on stdin ("<origin> <dest>" lines): the exact dest, else a directory dest above it.
resolve_home_claude() {
  local dest="$1" origin link_dest
  while read -r origin link_dest; do
    if [[ "$dest" == "$link_dest" ]]; then
      printf '%s\n' "$origin"
      return
    fi
    if [[ "$dest" == "$link_dest/"* ]]; then
      printf '%s\n' "$origin/${dest#"$link_dest"/}"
      return
    fi
  done
}

# audit_fact prints capture group 1 of the first line of host-audit.sh that matches Perl regex $1.
audit_fact() {
  perl -ne 'BEGIN { $re = shift } if (/$re/) { print $1; exit }' "$1" scripts/host-audit.sh
}

# heredoc_body prints the lines of setup-server.sh between the heredoc opener matching Perl
# regex $1 and its EOF.
heredoc_body() {
  perl -ne 'BEGIN { $re = shift } if (/$re/) { $on = 1; next } exit if $on && /^EOF$/; print if $on' \
    "$1" scripts/setup-server.sh
}

# server_audit_contract keeps host-audit.sh's expected sshd pairs, Docker log rotation, cron line
# and lingering equal to what setup-server.sh configures.
# shellcheck disable=SC2016 # the patterns match a literal $VAR in the scripts' source
server_audit_contract() {
  local s=scripts/setup-server.sh want got log_keys probe kind body rot v6
  local rot_filter rot_want v6_filter v6_want v6_seen=0

  # sshd: the audited key:value pairs are the drop-in's lines.
  want="$(audit_fact '^\s*for pair in ([^;]*); do' | words)"
  got="$(heredoc_body '^write_file "\$SSHD_DROPIN" <<' | awk 'NF { print tolower($1) ":" $2 }' | words)"
  [[ -n "$want" && "$want" == "$got" ]] || log "host-audit.sh audits sshd '$want'; setup-server.sh's drop-in sets '$got'"

  # Docker: host-audit.sh's own jq filters, run on each daemon.json setup-server.sh writes.
  rot_filter="$(audit_fact "^\\s*rot=\"\\\$\\(jq -r '([^']*)'")"
  rot_want="$(audit_fact '^\s*"([^"]*)"\)\s*verdict ok "docker log rotation"')"
  v6_filter="$(audit_fact "^\\s*v6=\"\\\$\\(jq -r '([^']*)'")"
  v6_want="$(audit_fact '\[\[ "\$v6" == "([^"]*)" \]\]')"
  probe="$(audit_fact '^\s*if ! (ip -4 route get \S+)')"
  log_keys="$(sed -n "/^ *LOG_KEYS='/,/'\$/p" "$s" | sed "1s/^ *LOG_KEYS='//; \$s/'\$//")"
  if [[ -z "$rot_filter" || -z "$rot_want" || -z "$v6_filter" || -z "$v6_want" || -z "$probe" || -z "$log_keys" ]]; then
    log "host-audit.sh docker checks or setup-server.sh LOG_KEYS not read; contract unchecked"
  else
    while IFS=$'\t' read -r kind body; do
      body="${body//\$LOG_KEYS/$log_keys}"
      rot="$(jq -r "$rot_filter" <<<"$body" 2>&1 || true)"
      [[ "$rot" == "$rot_want" ]] || log "setup-server.sh writes a daemon.json host-audit.sh reads as '$rot', not '$rot_want'"
      [[ "$kind" == v6 ]] || continue
      v6_seen=1
      v6="$(jq -r "$v6_filter" <<<"$body" 2>&1 || true)"
      [[ "$v6" == "$v6_want" ]] || log "setup-server.sh's IPv6-only daemon.json reads as '$v6' to host-audit.sh, not '$v6_want'"
    done < <(awk -v probe="! $probe" '
      /^ *(if |elif |else$)/ { kind = index($0, probe) ? "v6" : "v4" }
      /^ *write_file \/etc\/docker\/daemon\.json <</ { on = 1; body = ""; next }
      on && /^EOF$/ { print kind "\t" body; on = 0; next }
      on { body = body " " $0 }' "$s")
    (( v6_seen )) || log "setup-server.sh writes no daemon.json under host-audit.sh's IPv6-only probe '$probe'"
  fi

  # The audited cron line is the one setup-server.sh installs.
  want="$(audit_fact '^\s*cron_line="([^"]*)"')"
  if [[ -z "$want" ]] || ! grep -qxF -- "$want" "$s"; then
    log "setup-server.sh installs no cron line '$want' that host-audit.sh expects"
  fi

  # host-audit.sh expects lingering exactly when setup-server.sh enables it.
  want=no got=no
  grep -qF '/var/lib/systemd/linger/$USERNAME' scripts/host-audit.sh && want=yes
  grep -qx 'run loginctl enable-linger "$USERNAME"' "$s" && got=yes
  [[ "$want" == "$got" ]] || log "host-audit.sh audits lingering: $want; setup-server.sh enables it: $got"
}

## contracts: verify the cross-file contracts numbered in check_contracts
check_contracts() {
  local hit file path table line name market entry mpath default theme slug
  local candidate resolved want got

  # 1. Every handbook raw URL names a tracked path.
  while IFS= read -r hit; do
    file="${hit%%:*}"
    path="${hit#*:}"
    path="${path#*/nicograef/handbook/}"
    path="${path#refs/heads/}"
    path="${path#refs/tags/}"
    path="${path#*/}"
    path="${path%%[.,;:]}"
    if [[ -z "$path" || ! -v "TRACKED[$path]" ]]; then
      log "raw URL in $file names an untracked path: $path"
    fi
  done < <(git grep -IoE -e "$RAW_URL_RE" || true)

  # 2. host-audit.sh expects the defaults and values setup-server.sh applies.
  server_audit_contract

  # 3. The install table's pre-flight passes.
  if ! table="$(scripts/install-dotfiles.sh --check 2>/dev/null)"; then
    table=""
    log "install-dotfiles.sh --check failed; ~/.claude script paths not resolved"
    while IFS= read -r line; do
      log "install-dotfiles.sh --check: $line"
    done < <(scripts/install-dotfiles.sh --check 2>&1 >/dev/null)
  fi

  # 4. The marketplace lists the plugin at its own root, and the global settings register
  #    that marketplace by directory and enable the plugin from it.
  name="$(jq -r '.name // ""' "$PLUGIN_MANIFEST")"
  market="$(jq -r '.name // ""' "$PLUGIN_MARKETPLACE")"
  entry="$(jq -c --arg n "$name" '[.plugins[]? | select(.name == $n)] | length' "$PLUGIN_MARKETPLACE")"
  [[ "$entry" == 1 ]] || log "$PLUGIN_MARKETPLACE lists plugin '$name' $entry times; want once"
  if ! jq -e --arg n "$name" '.plugins[] | select(.name == $n) | .source | IN("./", ".")' \
       "$PLUGIN_MARKETPLACE" >/dev/null; then
    log "$PLUGIN_MARKETPLACE: plugin '$name' must have the marketplace root as source"
  fi
  if ! jq -e --arg id "$name@$market" '.enabledPlugins[$id] == true' claude/settings.json >/dev/null; then
    log "claude/settings.json does not enable $name@$market"
  fi
  # A plugin theme id is custom:<plugin>:<slug>, the slug being its file name under plugin/themes/.
  theme="$(jq -r '.theme // ""' claude/settings.json)"
  if [[ "$theme" == custom:*:* ]]; then
    slug="${theme#"custom:$name:"}"
    if [[ "$slug" == "$theme" || ! -f "plugin/themes/$slug.json" ]]; then
      log "claude/settings.json theme $theme names no plugin/themes/<slug>.json of plugin $name"
    fi
  fi
  mpath="$(jq -r --arg m "$market" \
    '.extraKnownMarketplaces[$m].source | select(.source == "directory") | .path // ""' claude/settings.json)"
  [[ "$mpath" == /*/plugin ]] \
    || log "claude/settings.json: marketplace '$market' needs a directory source whose path ends in /plugin, got '$mpath'"

  # 5. A CLAUDE_PLUGIN_ROOT default and every absolute plugin path in a Bash allow rule name
  #    the marketplace path.
  while IFS= read -r hit; do
    default="${hit#*:-}"
    [[ "$default" == "$mpath" ]] || log "CLAUDE_PLUGIN_ROOT default in ${hit%%:*} is $default; the marketplace path is $mpath"
  done < <(git grep -oE 'CLAUDE_PLUGIN_ROOT:-[^}]*' -- plugin claude || true)
  for file in "${HOOK_FILES[@]}"; do
    while IFS= read -r path; do
      [[ "$path" == "$mpath"/* ]] || log "Bash allow rule in $file names $path outside the marketplace path $mpath"
    done < <(jq -r '.permissions.allow[]? | capture("^Bash\\((?<p>/[^:)]*/plugin/[^:)]*)").p' "$file")
  done

  # 6. Every script a hook command or a Bash allow rule names exists.
  for file in "${HOOK_FILES[@]}"; do
    while IFS= read -r candidate; do
      [[ -z "$candidate" ]] && continue
      case "$candidate" in
        \~/.claude/*|\$HOME/.claude/*)
          [[ -n "$table" ]] || continue
          resolved="$(resolve_home_claude ".claude/${candidate#*/.claude/}" <<<"$table")"
          if [[ -z "$resolved" ]]; then
            log "script path in $file is not in the install table: $candidate"
            continue
          fi
          ;;
        \$CLAUDE_PROJECT_DIR/*) resolved="${candidate#*/}" ;;
        \$CLAUDE_PLUGIN_ROOT/*) resolved="plugin/${candidate#*/}" ;;
        "$mpath"/*) resolved="plugin/${candidate#"$mpath"/}" ;;
        *) continue ;;
      esac
      [[ -e "$resolved" ]] || log "script path in $file names a missing file: $candidate -> $resolved"
    done < <(script_candidates "$file")
  done
  # 7. netcup answers 422 "Unsafe HTML content" to a policy text holding an apostrophe.
  while IFS= read -r hit; do
    log "${hit%%:*}: netcup rejects an apostrophe in a policy text: ${hit#*:}"
  done < <(for file in templates/netcup-firewall-*.json; do
    jq -r --arg f "$file" '[.description // empty, (.rules[]?.description // empty)][] | select(contains("'"'"'")) | "\($f):\(.)"' "$file"
  done)

  # 8. Both policies accept DNS replies from exactly the nameservers ipv6-only-vps.md sets.
  want="$(grep -oP 'nameserver \K[0-9a-f:]+' guides/ipv6-only-vps.md | sort -u | paste -sd' ')"
  [[ -n "$want" ]] || log "guides/ipv6-only-vps.md: no nameserver address read"
  for file in templates/netcup-firewall-*.json; do
    got="$(jq -r '.rules[] | select(.sourcePorts == "53" and .action == "ACCEPT") | .sources[]?' "$file" | sort -u | paste -sd' ')"
    [[ "$got" == "$want" ]] || log "$file accepts DNS replies from '$got'; guides/ipv6-only-vps.md sets '$want'"
  done

  # 9. setup-dev-machine.sh installs the gitleaks release CI pins.
  want="$(sed -nE 's|.*releases/download/v([0-9.]+)/gitleaks_[0-9.]+_linux_x64\.tar\.gz.*|\1|p; s|.*"([0-9a-f]{64})  gitleaks\.tar\.gz".*|\1|p' templates/ci.yml | paste -sd' ')"
  got="$(sed -nE 's/^GITLEAKS_(VERSION|SHA256_X64)=([0-9a-f.]+)$/\2/p' scripts/setup-dev-machine.sh | paste -sd' ')"
  [[ -n "$want" && "$want" == "$got" ]] || log "templates/ci.yml pins gitleaks '$want'; setup-dev-machine.sh pins '$got'"

  # 10. Every workflow action is pinned to a full commit SHA. A ./ path names a file of the same commit.
  local code
  got=0
  while IFS= read -r hit; do
    got=1
    code="${hit#*:}"
    code="${code#*:}"
    code="${code%%#*}"
    [[ "$code" =~ uses:[[:space:]]+([^[:space:]]+@[0-9a-f]{40}|\./[^[:space:]]+)[[:space:]]*$ ]] \
      || log "$(cut -d: -f1,2 <<<"$hit"): uses: not pinned to a 40-hex commit SHA"
  done < <(content '.github/*.yml' '.github/*.yaml' 'templates/*.yml' | xargs -r -d '\n' grep -nHE '^\s*(-\s+)?uses:' || true)
  (( got )) || log "no uses: line read in .github/ or templates/*.yml"

  # 12. A changed guard or hook file runs the hook tests; a clean tree leaves them to make test.
  if [[ -n "$(git status --porcelain -- plugin/scripts plugin/hooks scripts/test-git-guard.sh scripts/test-py-check.sh)" ]]; then
    for file in scripts/test-git-guard.sh scripts/test-py-check.sh; do
      "$file" >/dev/null 2>&1 || log "$file fails; run it for the details"
    done
  fi
}

# words prints its input's words sorted, one line, space-separated.
words() { tr -s '[:space:]' '\n' | sed '/^$/d' | sort | tr '\n' ' '; }

# script_candidates prints the script paths one file names: every token ending in .sh in a
# hook or statusLine command, quotes and variable assignments stripped, plus the path of every
# Bash(<path>:*) allow entry.
script_candidates() {
  jq -r '[.hooks[]?[]?.hooks[]?.command, .statusLine.command?] | .[] | select(. != null)' "$1" \
    | sed -E 's/\$\{([A-Z_]+)(:-[^}]*)?\}/$\1/g' | tr -d "\"'" | tr ';|&(){}' '       ' \
    | tr -s '[:space:]' '\n' | sed -E 's/^[A-Za-z_][A-Za-z0-9_]*=//' | grep -E '\.sh$' || true
  jq -r '.permissions.allow[]?' "$1" | sed -E 's/\$\{(HOME|CLAUDE_PROJECT_DIR)\}/$\1/g' \
    | sed -nE 's/^Bash\((.*):\*\)$/\1/p'
}

## language: verify no German prose outside the allow-listed files
check_language() {
  local file allow
  while IFS= read -r file; do
    for allow in "${LANG_ALLOW[@]}"; do
      [[ "$file" == "$allow" ]] && continue 2
    done
    if LC_ALL=C.UTF-8 grep -qP '[äöüßÄÖÜ]' "$file" 2>/dev/null; then
      log "German prose (umlaut/eszett) outside allow-list: $file"
    fi
  done < <(content_md)
}

## skills: verify every skill but audiobook stays model-invocable, its name equals its directory, its body and its one-line description are within their caps
check_skills() {
  local -a skills=()
  local skill
  mapfile -t skills < <(tracked 'plugin/skills/*/SKILL.md')

  (( ${#skills[@]} )) || log "no plugin/skills/*/SKILL.md found"
  local name dir body
  for skill in "${skills[@]}"; do
    dir="$(basename "$(dirname "$skill")")"
    name="$(awk 'NR == 1 && /^---/ { fm = 1; next } fm && /^---/ { exit }
      fm && sub(/^name:[ \t]*/, "") { print; exit }' "$skill")"
    [[ "$name" == "$dir" ]] || log "skill name '$name' differs from its directory $dir: $skill"
    body="$(awk 'NR == 1 && /^---/ { fm = 1; next } fm && /^---/ { fm = 0; next } !fm' "$skill" | wc -l)"
    (( body <= SKILL_MAX_BODY )) || log "skill body of $body lines (cap $SKILL_MAX_BODY): $skill"
    [[ "$skill" == plugin/skills/audiobook/SKILL.md ]] && continue
    if grep -q '^disable-model-invocation:' "$skill"; then
      log "skill blocks model invocation: $skill"
    fi
  done

  # Every description is one line within the cap in .claude/rules/skills.md.
  local desc len
  for skill in "${skills[@]}"; do
    if awk 'NR == 1 && /^---/ { fm = 1; next } fm && /^---/ { exit }
        fm && d && /^[ \t]/ { found = 1; exit } fm { d = 0 }
        fm && /^description:/ { d = 1; if (/^description:[ \t]*[>|]/) { found = 1; exit } }
        END { exit !found }' "$skill"; then
      log "skill description spans more than one line: $skill"
      continue
    fi
    desc="$(awk 'NR == 1 && /^---/ { fm = 1; next } fm && /^---/ { exit }
      fm && sub(/^description:[ \t]*/, "") { print; exit }' "$skill")"
    desc="${desc#[\"\']}"
    desc="${desc%[\"\']}"
    if [[ -z "$desc" ]]; then
      log "skill has no description: $skill"
      continue
    fi
    len="$(printf '%s' "$desc" | LC_ALL=C.UTF-8 wc -m)"
    if (( len > SKILL_MAX_DESC )); then
      log "skill description of $len characters (cap $SKILL_MAX_DESC): $skill"
    fi
  done
}

## compose: verify every templates/docker-compose*.yml passes `docker compose config -q`
check_compose() {
  if ! command -v docker >/dev/null 2>&1; then
    log "docker not installed"
    return
  fi
  local file
  while IFS= read -r file; do
    [[ -e "$file" ]] || continue
    if ! docker compose -f "$file" --env-file templates/.env.example config -q >/dev/null 2>&1; then
      log "compose config failed for $file"
      docker compose -f "$file" --env-file templates/.env.example config -q >&2 || true
    fi
  done < <(tracked 'templates/docker-compose*.yml')
}

# actionlint_skip <stage> <reason>: a notice locally, where the Stop hook runs these stages and no daemon
# or no image offline must not fail every turn; a failure in CI, so CI never skips actionlint.
actionlint_skip() {
  if [[ -n "${CI:-}" ]]; then
    log "$1: $2; CI must run actionlint"
  else
    printf 'check-repo: %s: %s; actionlint skipped\n' "$1" "$2" >&2
  fi
}

# actionlint_ready <stage>: sets ACTIONLINT_IMAGE from templates/Makefile; returns 1 when actionlint cannot run.
actionlint_ready() {
  ACTIONLINT_IMAGE="$(sed -n 's/^ACTIONLINT_IMAGE := //p' templates/Makefile)"
  if [[ -z "$ACTIONLINT_IMAGE" ]]; then
    log "templates/Makefile sets no ACTIONLINT_IMAGE"
    return 1
  fi
  if ! command -v docker >/dev/null 2>&1 || ! docker info >/dev/null 2>&1; then
    actionlint_skip "$1" "docker daemon not reachable"
    return 1
  fi
  if ! docker image inspect "$ACTIONLINT_IMAGE" >/dev/null 2>&1 \
     && ! docker pull -q "$ACTIONLINT_IMAGE" >/dev/null 2>&1; then
    actionlint_skip "$1" "$ACTIONLINT_IMAGE not cached and not pullable"
    return 1
  fi
}

# actionlint <dir> <label> [file...]: runs ACTIONLINT_IMAGE in <dir> over the files, else over
# <dir>/.github/workflows; logs each finding.
actionlint() {
  local out dir="$1" label="$2"
  shift 2
  if ! out="$(docker run --rm --network none --user "$(id -u):$(id -g)" -v "$dir:/repo:ro" -w /repo "$ACTIONLINT_IMAGE" -no-color "$@" 2>&1)"; then
    log "actionlint failed on ${label}:"
    printf '%s\n' "$out" >&2
  fi
}

## workflows: run actionlint over .github/workflows (needs Docker; skipped locally without it, a failure in CI)
check_workflows() {
  actionlint_ready workflows || return 0
  [[ -z "$(content '.github/workflows/*')" ]] || actionlint "$REPO_ROOT" ".github/workflows"
}

# shellcheck source=scripts/lib/template-fill.sh
. scripts/lib/template-fill.sh

# guide_list <prefix>: prints the file globs of new-project.md's command line that starts with <prefix>
# and lists its files as `$(ls GLOB... 2>/dev/null)`.
guide_list() {
  # shellcheck disable=SC2016 # a literal $( in the pattern
  grep -F "$1" guides/new-project.md | sed -n 's/.*\$(ls \(.*\) 2>\/dev\/null).*/\1/p' | head -n1
}

# stack_rows prints each row of new-project.md's stack table as `<stack>|<other-stacks>`.
stack_rows() {
  # shellcheck disable=SC2016 # backticks of the Markdown table
  sed -n '/^## Pick the stack$/,/^## /p' guides/new-project.md \
    | sed -n 's/^| \([^|]*[^ |]\) *|.*| `\([a-z ]*\)` |$/\1|\2/p'
}

# render_row <dir> <other-stacks>: lays the templates out as new-project.md copies them for the row,
# deletes the <other-stacks> blocks and uncomments the Go blocks as its steps do.
render_row() {
  local d="$1" others=" $2 " s
  mkdir -p "$d/.git" "$d/scripts" "$d/.github/workflows" "$d/.devcontainer"
  cp templates/Makefile "$d/"
  cp templates/make-help.awk templates/areas templates/changed-areas.sh templates/setup-dev-tools.sh "$d/scripts/"
  cp templates/ci.yml "$d/.github/workflows/"
  cp templates/dependabot.yml "$d/.github/"
  cp templates/devcontainer.json "$d/.devcontainer/"
  if [[ "$others" != *" database "* ]]; then
    mkdir -p "$d/backend" "$d/database"
    cp templates/docker-compose.yml templates/.env.example "$d/"
    if [[ "$others" != *" go "* ]]; then
      cp templates/Dockerfile.go "$d/backend/Dockerfile"
      cp templates/golangci.yml "$d/backend/.golangci.yml"
    else
      cp templates/Dockerfile.python "$d/backend/Dockerfile"
    fi
  fi
  if [[ "$others" != *" prod "* ]]; then
    mkdir -p "$d/reverse-proxy" "$d/database"
    cp templates/docker-compose.prod.yml "$d/"
    cp templates/release.yml "$d/.github/workflows/"
    cp templates/Caddyfile "$d/reverse-proxy/Caddyfile"
    cp templates/Dockerfile.edge "$d/reverse-proxy/Dockerfile"
    cp templates/Dockerfile.migrate "$d/database/Dockerfile"
  fi
  [[ "$others" == *" go "* ]] || sed -i '/^# >>> stack: go$/,/^# <<< stack: go$/{/stack: go$/!s/^# //}' "$d/Makefile"
  # Word splitting expands the guide's globs inside the row directory, as its loop does.
  # shellcheck disable=SC2046,SC2086
  (cd "$d" && for s in $2; do sed -i "/# >>> stack: $s\$/,/# <<< stack: $s\$/d" $(ls $BLOCK_FILES 2>/dev/null); done)
}

# release_images <dir>: runs the Makefile's check-images in <dir> with a docker stub over release.yml shapes.
# The template and a quoted, reordered entry must build; a half entry, no entry and no file must fail.
release_images() {
  local d="$1" shape got
  local -A want=(
    [template]=$'./backend/Dockerfile ./backend\n./reverse-proxy/Dockerfile .\n./database/Dockerfile ./database'
    [quoted]="./b/Dockerfile ./b"
    [half]=fail [none]=fail [missing]=fail
  )
  mkdir -p "$d/bin" "$d/.github/workflows"
  cp templates/Makefile templates/make-help.awk "$d/"
  printf '#!/bin/sh\n' >"$d/bin/docker"
  chmod +x "$d/bin/docker"
  for shape in template quoted half none missing; do
    case "$shape" in
      template) cp templates/release.yml "$d/.github/workflows/release.yml" ;;
      quoted) printf '%s\n' 'include:' '  - context: "./b"' "    file: './b/Dockerfile'  # b" >"$d/.github/workflows/release.yml" ;;
      half) printf '%s\n' 'include:' '  - file: ./b/Dockerfile' >"$d/.github/workflows/release.yml" ;;
      none) printf '%s\n' 'jobs: {}' >"$d/.github/workflows/release.yml" ;;
      missing) rm "$d/.github/workflows/release.yml" ;;
    esac
    if got="$(PATH="$d/bin:$PATH" make -s -C "$d" check-images 2>/dev/null)"; then
      got="$(sed -n 's/^docker build -f //p' <<<"$got")"
    else
      got=fail
    fi
    [[ "$got" == "${want[$shape]}" ]] || log "rows: check-images on the $shape release.yml: want '${want[$shape]}', got '$got'"
  done
}

## rows: render every new-project stack row and lint the result
check_rows() {
  local root row others d s f leftover yaml=true workflows=()
  BLOCK_FILES="$(guide_list 'for s in <other-stacks>')"
  # shellcheck disable=SC2016 # the guide's literal text
  FILL_FILES="$(guide_list 'FILES=$(ls')"
  if [[ -z "$BLOCK_FILES" || -z "$FILL_FILES" ]]; then
    log "rows: guides/new-project.md lost its block-deletion loop or its FILES list"
    return
  fi
  python3 -c 'import yaml' 2>/dev/null || {
    yaml=false
    printf 'check-repo: rows: python3 has no yaml module; dependabot.yml parse skipped\n' >&2
  }
  root="$(mktemp -d)"
  while IFS='|' read -r row others; do
    d="$root/${row// /}"
    d="${d//+/-}"
    render_row "$d" "$others"
    # shellcheck disable=SC2086 # the guide's globs, expanded in the row directory
    for f in $(cd "$d" && ls $FILL_FILES 2>/dev/null); do
      leftover="$(fill "$d/$f" "$d/$f")" || log "rows: $row: placeholder left in $f: ${leftover#"$d/"}"
    done
    for s in $others; do
      # shellcheck disable=SC2046,SC2086
      ! leftover="$(cd "$d" && grep -nH "stack: $s\$" $(ls $BLOCK_FILES 2>/dev/null))" \
        || log "rows: $row: stack $s marker left after the block deletion: $leftover"
    done
    bash -n "$d/scripts/setup-dev-tools.sh" || log "rows: $row: scripts/setup-dev-tools.sh does not parse"
    if ! leftover="$(make -s -C "$d" help 2>&1)" || [[ "$leftover" == *UNCLASSIFIED* ]]; then
      log "rows: $row: make help fails or lists an UNCLASSIFIED target"
    fi
    if [[ "$yaml" == true ]] \
       && ! leftover="$(python3 -c 'import sys, yaml; yaml.safe_load(open(sys.argv[1]))' "$d/.github/dependabot.yml" 2>&1)"; then
      log "rows: $row: .github/dependabot.yml does not parse: ${leftover##*$'\n'}"
    fi
    for f in "$d"/.github/workflows/*.yml; do workflows+=("${f#"$root/"}"); done
  done < <(stack_rows)
  if (( ${#workflows[@]} == 0 )); then
    log "rows: no stack row found in guides/new-project.md"
  elif actionlint_ready rows; then
    actionlint "$root" "the rendered rows" "${workflows[@]}"
  fi
  release_images "$root/images"
  if command -v golangci-lint >/dev/null 2>&1; then
    golangci-lint config verify --config templates/golangci.yml || log "rows: templates/golangci.yml fails golangci-lint config verify"
  elif [[ -n "${CI:-}" ]]; then
    log "rows: golangci-lint not installed; CI must verify templates/golangci.yml"
  else
    printf 'check-repo: rows: golangci-lint not installed; config verify skipped\n' >&2
  fi
  rm -r "$root"
}

# docs_scan runs CHECK_DOCS once on prose_md into DOCS_HITS; exit 1 means hits, any other code a failure.
DOCS_HITS=""
DOCS_SCANNED=false
docs_scan() {
  [[ "$DOCS_SCANNED" == true ]] && return
  DOCS_SCANNED=true
  local rc=0 files=()
  mapfile -t files < <(prose_md)
  if (( ${#files[@]} == 0 )); then
    log "no Markdown file to scan"
    return
  fi
  DOCS_HITS="$("$CHECK_DOCS" "${files[@]}")" || rc=$?
  (( rc <= 1 )) || log "$CHECK_DOCS exited $rc"
}

## history: verify Markdown prose holds no history words (previously, formerly, deprecated, no longer, used to)
check_history() {
  local hit file word entry
  docs_scan
  while IFS= read -r hit; do
    [[ "$hit" =~ ^([^:]+):[0-9]+:\ history\ word\ \"(.*)\"\; ]] || continue
    file="${BASH_REMATCH[1]}"
    word="${BASH_REMATCH[2],,}"
    for entry in "${HISTORY_ALLOW[@]}"; do
      [[ "$entry" == "$file|$word|"* ]] && continue 2
    done
    log "$hit"
  done <<<"$DOCS_HITS"
}

## prose: verify Markdown meets the prose caps (sentence ≤ 20 words, paragraph ≤ 3 lines)
check_prose() {
  local hit
  docs_scan
  while IFS= read -r hit; do
    [[ -z "$hit" || "$hit" == *': history word "'* ]] && continue
    log "prose: $hit"
  done <<<"$DOCS_HITS"
}

## plans: verify every docs/plans/plan-*.md keeps the skeleton the implement-plan skill parses
check_plans() {
  local -a plans=()
  local hit
  mapfile -t plans < <(tracked 'docs/plans/plan-*.md')
  (( ${#plans[@]} )) || return 0
  while IFS= read -r hit; do
    [[ -n "$hit" ]] && log "plan: $hit"
  done < <(plugin/scripts/check-plan.sh "${plans[@]}" || true)
}

mapfile -t STAGES < <(declare -F | sed -n 's/^declare -f check_//p')

if [[ "$STAGE" == all ]]; then
  for stage in "${STAGES[@]}"; do "check_$stage"; done
elif [[ " ${STAGES[*]} " == *" $STAGE "* ]]; then
  "check_$STAGE"
else
  printf 'usage: %s [all|%s]\n' "$0" "$(IFS='|'; printf '%s' "${STAGES[*]}")" >&2
  exit 2
fi

exit "$FAILED"
