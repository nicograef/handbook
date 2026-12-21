#!/usr/bin/env bash
# git-guard.sh – PreToolUse Bash hook that blocks unsafe git calls and secret commits.
#
# Usage:
#   plugin/scripts/git-guard.sh < payload.json   # a PreToolUse Bash hook; exit 2 blocks with a reason on stderr
#
# What it does:
#   1. Allows at once when the payload cannot hold a git call. Blocks when jq is missing or fails.
#   2. Unwraps sh/bash/zsh -c and <<< payloads as subshells and eval arguments in place, then
#      folds each quoted string into one word. A command substitution inside double quotes or a
#      heredoc is checked like a top-level command. A heredoc body is data unless a shell reads it or its line pipes it into one.
#   3. Finds git behind a path, env, command or global options, per command segment.
#      In a call that names git, or whose glob or brace command word can expand to git, a
#      non-literal word ($, backtick, glob, brace expansion) blocks only where it can change which
#      hazard runs: the command word, a word before the subcommand other than a -C value, and a
#      word of a hazard subcommand that can expand into an option (no literal prefix, or one
#      starting with -). A commit under a non-literal -C still blocks for its unknown scan scope.
#      Read-only subcommands take any argument. alias, eval, source, shopt, enable and trap block,
#      and so do export, declare, local, readonly, typeset, unset or an assignment naming GIT_* or
#      PATH. Message, file and exec values are data; quoted globs, braces and single-quoted $ are literal.
#   4. Blocks pushes and send-packs with force, +refspec, --mirror, --no-verify, a forcing (+)
#      push refspec or mirror override, or a core.hooksPath override. Abbreviated long options count.
#   5. Blocks commits with -n, --no-verify or a core.hooksPath override, and merge, am, rebase,
#      cherry-pick and pull with --no-verify or that override.
#   6. Blocks an alias from -c or GIT_CONFIG_*, and git config writes of core.hooksPath,
#      alias.*, remote.*.push, remote.*.mirror, clean.requireForce, rebase.autoStash or merge.autoStash.
#   7. Blocks mutating stash, --autostash or an autoStash key on pull, rebase or merge, reset --hard, checkout -f, switch -f
#      or --discard-changes, clean -f or under -c/GIT_CONFIG_*, worktree remove --force, reset
#      with a non-literal argument, rm -f of other than plain paths, checkout-index -f, read-tree -u with --reset or -m, and
#      submodule deinit -f or update --force. A checkout or restore passes only when every path is a plain
#      relative path strictly below its effective base, inside that repo and no repo root;
#      restore --staged passes. Long options match by any unambiguous prefix.
#   8. Places each commit-creating command (commit, commit-tree, merge or pull unless a final
#      --ff-only, cherry-pick, revert, am, rebase, any --continue) by following literal cd words,
#      subshells and child shells (sh -c, sh <<<). A cd after && holds only to the end of its
#      and-or list, pipelines included. A cd after ||, inside an if, case, loop or brace body,
#      behind a keyword, with a redirection or a non-literal argument, in a pipeline or
#      background, cd -, pushd or popd leaves the repo unknown; so do GIT_DIR, GIT_WORK_TREE,
#      GIT_INDEX_FILE and --git-dir. Unknown blocks it.
#      A word before git that is no assignment (timeout, nice, sudo, nohup, flock, find -exec ...)
#      blocks it, and a checkout, restore, switch, clean, reset, stash, rm, checkout-index or
#      read-tree too.
#      The commands of rebase --exec and submodule foreach run through the whole guard again,
#      and a commit-creating command inside them blocks.
#   9. Runs gitleaks git on each allowed one, at the top level of its repo. It scans the staged
#      diff. -a or paths add tracked changes; an earlier git add also untracked files, and an
#      earlier git add -f the ignored files it names.
#  10. Blocks the commit when gitleaks is absent or fails, or its repo is not a git repo.
#
# Threat model: it stops accidental and casual spellings of a hazard and fails closed where an
# expansion it cannot read could change which hazard runs; elsewhere a non-literal passes.
# Deliberate shell obfuscation beyond that, aliases, scripts and interpreters stay outside it.
# The backstop is push-time scanning: the secrets job in templates/ci.yml runs gitleaks on every push.

set -euo pipefail

GITLEAKS="${GITLEAKS:-gitleaks}"

payload="$(cat)"
# Quotes, backslashes and JSON \n escapes can split the git word; $'..' escapes can spell it.
stripped="${payload//\\n/}"
stripped="${stripped//[\\\'\"]/}"
# A glob or brace expansion can spell it too.
[[ "$stripped" == *git* || "$payload" == *"\$'"* || "$payload" =~ [*?[]|\{[^{}\":]*,[^{}\":]*\} ]] || exit 0
command -v jq >/dev/null 2>&1 || { echo 'git-guard: jq not found; Bash is blocked until it is installed.' >&2; exit 2; }

# Prints the payload cwd, then one command segment per line. A payload that is not JSON is
# taken as the command itself. A quoted string becomes one word: separators, blanks and %
# inside it are %XX-encoded, and an empty one is %E. Each body scan_cmd finds adds its own
# segments after the command.
read -r -d '' JQ_PROG <<'JQ' || true
def quoted: "\\$'(?<a>(?:\\\\.|[^'\\\\])*)'|'(?<s>[^']*)'|\"(?<d>(?:\\\\.|[^\"\\\\])*)\"";
def quoted_bare: "\\$'(?:\\\\.|[^'\\\\])*'|'[^']*'|\"(?:\\\\.|[^\"\\\\])*\"";
def num($b): ascii_downcase | explode | reduce .[] as $c (0; . * $b + $c - (if $c >= 97 then 87 else 48 end));
# A NUL, which bash cannot hold, is dropped; an invalid codepoint becomes U+FFFD.
def chr: if . == 0 then "" elif . > 1114111 or (. >= 55296 and . < 57344) then "\uFFFD" else [.] | implode end;
def unq:
  if .a then .a | gsub("\\\\(?:(?<o>[0-7]{1,3})|x(?<x>[0-9A-Fa-f]{1,2})|u(?<u>[0-9A-Fa-f]{1,4})|U(?<w>[0-9A-Fa-f]{1,8})|c(?<k>[\\s\\S])|(?<e>[\\s\\S]))";
      if .o then .o | num(8) % 256 | chr
      elif .x then .x | num(16) | chr
      elif .u then .u | num(16) | chr
      elif .w then .w | num(16) | chr
      elif .k then .k | explode[0] % 32 | chr
      else {a: "\u0007", b: "\b", e: "\u001b", E: "\u001b", f: "\f", n: "\n", r: "\r", t: "\t", v: "\u000b",
            "\\": "\\", "'": "'", "\"": "\"", "?": "?"}[.e] // "\\" + .e end)
  elif .s then .s
  else .d | gsub("\\\\(?<e>[\"\\\\$`\\n])"; if .e == "\n" then "" else .e end) end;
def opt: "(?:[-+][oO]\\s+[^\\s;&|()]+|--[A-Za-z][-A-Za-z]*|[-+][A-Za-z]+)\\s+";
def step:
  gsub("(?<p>^|[\\s;&|(`])(?:\\S*/)?(?:ba|da|k|z)?sh\\s+(?:" + opt + ")*?(?:-[A-Za-z]*c\\s+(?:--\\s+)?|<<<\\s*)(?:"
       + quoted + "|(?<b>[^\\s;&|()]+))";
    "\(.p) ( \(if .b then .b else unq end) ) ")
  | gsub("(?<p>^|[\\s;&|(`])eval(?<x>(?:\\s+(?:" + quoted_bare + "|[^\\s'\";&|()]+))+)";
    "\(.p) ; \(.x | gsub(quoted; unq)) ; ");
def fix: . as $c | step | if . == $c then . else fix end;
def hex: [(. / 16 | floor), (. % 16)] | map("0123456789ABCDEF"[.:. + 1]) | add;
# Codepoints: tab to carriage return, space, % & ( ) ; ` |.
def encx($x):
  if . == "" then "%E"
  else [explode[] | if IN(9, 10, 11, 12, 13, 32, 37, 38, 40, 41, 59, 96, 124, $x[]) then "%" + hex | explode[] else . end]
    | implode end;
def enc: encx([]);
# A quoted or escaped glob or brace character is literal, and so is a $ outside double quotes.
# Inside double quotes $ stays bare and a backtick becomes $(, so the expansion stays visible.
def lits: [42, 63, 91, 123, 125];
# Lexer tokens: an opener, a heredoc operator with its delimiter, a run of characters
# that no context treats specially, or one character.
def tok:
  "\\$\\(|\\$'|\\$\"|<<<|<<-?[ \\t]*(?:'[^'\\n]*'|\"[^\"\\n]*\"|\\\\?[^\\s;&|()<>'\"`\\\\$]+)"
  + "|[^\\\\'\"$`()\\n;&|<>]+|[\\s\\S]";
# A word that runs its input as shell commands, behind sudo, env, command, exec or nohup.
def shell: "(?:(?:sudo|env|command|exec|nohup)\\s+)*(?:\\S*/)?(?:(?:ba|da|k|z)?sh|eval|source|\\.)(?=\\s|$)";
def ord: test("^[^\\\\'\"$`()\\n;&|<>]+$");
# Returns the base text t and the bodies o to check as commands. It reads line by line and
# skips heredoc lines that hold no expansion. State: frame stack k over the base frame,
# position [l, p] as line and column, base text edits ed, and the capture of a body from depth e.
# Frames: base, p for $(, g for (, b for a backtick, s, a ($'), d for quotes, h for a heredoc.
# A body is a substitution in a top-level double quote or heredoc, or a heredoc a shell
# reads. Any other heredoc is data. Unclosed text runs to the end.
def scan_cmd:
  split("\n") as $L
  | def cut($a; $b):
      if $a[0] == $b[0] then $L[$a[0]][$a[1]:$b[1]]
      else [$L[$a[0]][$a[1]:]] + $L[$a[0] + 1:$b[0]] + [$L[$b[0]][:$b[1]]] | join("\n") end;
    def n: .k | length;
    def top: .k[-1].c;
    def at: [.l, .p];
    def after($c): if $c == "\n" then [.l + 1, 0] else [.l, .p + ($c | length)] end;
    def push($f; $at):
      .k += [$f]
      | if .e != null then .
        elif $f.c == "h" then (if n == 2 and ($f.i | not) then .e = 2 | .bs = $at else . end)
        elif n == 3 and (.k[1].c | IN("d", "h")) then .e = 3 | .bs = $at
        else . end;
    def emit($to): .o += [cut(.bs; $to)] | .e = null;
    def pop: .k |= .[:-1] | if .e != null and n < .e then emit(at) else . end;
    # ms is where the current command of a command frame starts.
    def cmd($c):
      if top | IN("base", "p", "g") then
        after($c) as $end
        | .k[-1] |= (if $c | test("^[;&|()`\\n]$") then .ms = $end else . end)
      else . end;
    def quote($c; $f): cmd($c) | (if n == 1 then .qa = at | .qo = ($c | length) else . end) | push($f; null);
    def close($c):
      if n == 2 then
        .k[1].c as $q
        | ({($q): cut([.qa[0], .qa[1] + .qo]; at)} | unq) as $u
        | .ed += [[.qa, after($c), (if $q == "d" then $u | gsub("`"; "$(") | encx(lits) else $u | encx(lits + [36]) end)]]
        | .k |= .[:-1]
      else pop | cmd($c) end;
    def lit($ch):
      (if top == "base" then .ed += [[[.l, .p - 1], after($ch), (if $ch == "\n" then "" else $ch | encx(lits + [36]) end)]]
       else . end)
      | cmd($ch);
    def here($c):
      (cut(.k[-1].ms; at) | test("^\\s*" + shell) | not) as $i
      | ($c | capture("^<<(?<tab>-?)[ \\t]*(?:'(?<s>[^']*)'|\"(?<d>[^\"]*)\"|(?<x>\\\\?)(?<u>.+))$")) as $m
      | cmd($c)
      | .k[-1].hd += [{c: "h", w: ($m.s // $m.d // $m.u), q: ($m.s != null or $m.d != null or $m.x != ""),
                       tab: ($m.tab != ""), i: $i, oe: after($c)}];
    def act($c; $f):
      if $f.c == "h" then
        if $c == "\n" then
          if ($L[.l] | if $f.tab then sub("^\t+"; "") else . end) == $f.w then
            (if .e == n then emit([.l, 0]) else . end)
            | (if n == 2 then .ed += [[$f.hs, at, ""]] else . end)
            | .k |= .[:-1]
            | if top == "h" then . else cmd($c) end
          else . end
        elif $f.q then .
        elif $c == "\\" then .x = true
        elif $c == "$(" then push({c: "p", ms: after($c), hd: []}; after($c))
        elif $c == "`" then push({c: "b"}; after($c))
        else . end
      elif $f.c == "s" then (if $c == "'" then close("'") else . end)
      elif $f.c == "a" then (if $c == "\\" then .x = true elif $c == "'" then close($c) else . end)
      elif $f.c == "d" then
        if $c == "\\" then .x = true
        elif $c == "\"" then close($c)
        elif $c == "$(" then push({c: "p", ms: after($c), hd: []}; after($c))
        elif $c == "`" then push({c: "b"}; after($c))
        else . end
      elif $f.c == "b" then (if $c == "\\" then .x = true elif $c == "`" then pop | cmd($c) else . end)
      elif $c == "\\" then .x = true
      elif $c == "'" then quote($c; {c: "s"})
      elif $c == "\"" then quote($c; {c: "d"})
      elif $c == "$'" then quote($c; {c: "a"})
      elif $c == "$\"" then quote($c; {c: "d"})
      elif $c == "\n" then
        $f.hd as $hs | after($c) as $at
        | cmd($c) | .k[-1].hd = []
        | at as $nl
        | reduce ($hs | reverse[]) as $h (.;
            push($h + {hs: $at, i: ($h.i and ($hs | length) == 1 and (cut($h.oe; $nl) | test("\\|\\s*" + shell) | not))}; $at))
      elif ($c | startswith("<<")) and $c != "<<<" then here($c)
      elif $f.c == "base" then cmd($c)
      elif $c == "$(" then cmd($c) | push({c: "p", ms: after($c), hd: []}; after($c))
      elif $c == "(" then cmd($c) | push({c: "g", ms: after($c), hd: []}; null)
      elif $c == ")" then pop | cmd($c)
      elif $c == "`" then cmd($c) | push({c: "b"}; after($c))
      else cmd($c) end;
    def lex($c):
      .k[-1] as $f
      | if .x then
          .x = false | lit($c[:1]) | .p += 1 | reduce ($c[1:] | scan(tok)) as $u (.; lex($u))
        elif ($c | length) > 1 and ($c | ord | not)
          and (if $f.c == "base" then $c == "$(" elif $f.c == "d" then $c != "$("
               else $f.c | IN("s", "a", "b") end)
        then reduce ($c | explode[] | [.] | implode) as $ch (.; lex($ch))
        else act($c; $f) | .p += ($c | length) end;
    [($L | length) - 1, ($L[-1] | length)] as $end
    | reduce range(0; $L | length) as $i (
        {k: [{c: "base", ms: [0, 0], hd: []}], l: 0, p: 0, ed: [], o: [], e: null, x: false};
        .l = $i | .p = 0
        | (if top == "h" and (.k[-1].q or ($L[$i] | test("[$`\\\\]") | not)) then .p = ($L[$i] | length)
           else reduce ($L[$i] | scan(tok)) as $c (.; lex($c)) end)
        | if $i < ($L | length) - 1 then lex("\n") else . end)
    | (if .e != null then emit($end) else . end)
    | (if n > 1 and .k[1].c == "h" then .ed += [[.k[1].hs, $end, ""]] else . end)
    | .ed as $ed
    | {o, t: ([range(0; $ed | length) as $j
               | cut(if $j == 0 then [0, 0] else $ed[$j - 1][1] end; $ed[$j][0]), $ed[$j][2]]
              + [cut(if $ed == [] then [0, 0] else $ed[-1][1] end; $end)] | add)};
# Lines %{ and %} enclose a subshell, a substitution or a body, so a cd inside stays there.
# Backticks in the base text alternate between opening and closing one.
# %P marks a pipe and %A a background &; a cd next to either does not persist. %N marks &&
# and %O ||.
def split_t:
  gsub("(?<=\\S)%E|%E(?=\\S)"; "") | gsub("&&"; "\n%N\n") | gsub("\\|\\|"; "\n%O\n") | gsub("(?<![|])\\|(?![|&])"; "\n%P\n") | gsub("(?<![&>|])&(?![&>])"; "\n%A\n")
  | gsub("[;&|\\n]"; "\n")
  | [splits("`")] | reduce .[1:][] as $p ({t: .[0], i: 1}; .t += (if .i % 2 == 1 then "\n%{\n" else "\n%}\n" end) + $p | .i += 1)
  | .t | gsub("\\("; "\n%{\n") | gsub("\\)"; "\n%}\n");
# %< and %> enclose a substitution body; it runs where the guard cannot place it in order.
# An unquoted $(...) or backtick substitution stays one word of its command, spelled $ plus
# its encoded text, and its body joins the bodies; innermost first.
def subst:
  {t: ., o: []}
  | until(.t | test("\\$\\([^()]*\\)|`[^`]*`") | not;
      (.t | match("\\$\\((?<b>[^()]*)\\)|`(?<c>[^`]*)`")) as $m
      | ([$m.captures[] | select(.string != null) | .string][0] // "") as $body
      | .o += [$body]
      | .t = .t[:$m.offset] + "$" + ("(" + $body + ")" | enc) + .t[$m.offset + $m.length:]);
def segs: fix | scan_cmd | (.t | subst) as $s | ($s.t | split_t), ((.o + $s.o)[] | "%<", segs, "%>");
. as $raw | (try fromjson catch null) as $j
| (if $j == null then $raw else ($j.tool_input.command // "") end) as $c
| ($j.cwd // ""),
  ("\u0001G " + ($c | gsub("[\\\\'\"\n]"; "") | if test("git") then "1" else "0" end)),
  ($c | segs)
JQ
parsed="$(printf '%s' "$payload" | jq -Rrs "$JQ_PROG")" ||
  { echo 'git-guard: jq failed on the payload; Bash is blocked.' >&2; exit 2; }
mapfile -t lines <<< "$parsed"


gopt='-[Cc]|--git-dir|--work-tree|--namespace|--config-env|--super-prefix|--attr-source'
g="(^|[[:space:]]|/)git([[:space:]]+($gopt)[[:space:]]+[^[:space:]]+|[[:space:]]+-[^[:space:]]+)*[[:space:]]+"
# Git takes any unique prefix of a long option: --m is --mirror, --no-veri is --no-verify.
push_bad='(^|[[:space:]])(--force[^[:space:]]*|--m[a-z]*|--no-veri[a-z]*|-[46nquv]*f[^[:space:]]*|\+[^[:space:]]+)'
commit_bad='(^|[[:space:]])(--no-veri[a-z]*|-[aeiopqsvz]*n[^[:space:]]*)'
# Matched against the lower-cased segment plus every GIT_CONFIG_* assignment before it.
# A key counts only after a carrier: -c, --config-env, GIT_CONFIG_KEY_n or GIT_CONFIG_PARAMETERS.
q="['\"]"
cfg="(^|[[:space:]])(-c[[:space:]]+|--config-env[[:space:]=]+|git_config_key_[0-9]+=$q?|git_config_parameters=[^[:space:]]*$q?)"
hooks_path="${cfg}core\\.hookspath([[:space:]=]|$q|\$)"
push_cfg="${cfg}remote\\.[^[:space:]]+\\.(mirror|push$q?=$q?\\+)|(^|[[:space:]])(git_config_value_[0-9]+=$q?\\+|--config-env[[:space:]=]+remote\\.)"
alias_cfg="${cfg}alias\\.[^[:space:]=]+$q?=|(^|[[:space:]])git_config_key_[0-9]+=$q?alias\\."

tmp=""
trap 'rm -rf "$tmp"' EXIT

# Undoes the jq encoding of a quoted word.
dec() { # dec <word>
  local s="$1"
  [[ "$s" == "%E" ]] && return 0
  s="${s//\\/\\\\}"
  printf '%b' "${s//%/\\x}"
}

resolve() { # resolve <base> <path>
  case "$2" in
    /*) printf '%s' "$2" ;;
    \~) printf '%s' "$HOME" ;;
    \~/*) printf '%s/%s' "$HOME" "${2#\~/}" ;;
    *) printf '%s/%s' "$1" "$2" ;;
  esac
}

# Finds the git call in a segment: words holds its words, si the subcommand index (-1 for
# none), gdir the repo after each -C, --git-dir and --work-tree, and wrap the first word
# before git that is no assignment.
gitcmd() { # gitcmd <base> <segment>
  local w v i base="$1"
  gdir="$1"
  si=-1
  gd=false
  read -ra words <<< "$2"
  wrap=""
  for ((i = 0; i < ${#words[@]}; i++)); do
    [[ "${words[i]}" =~ (^|/)git$ ]] && break
    [[ -n "$wrap" || "${words[i]}" =~ ^([A-Za-z_][A-Za-z0-9_]*=.*|$prefix_re)$ ]] || wrap="${words[i]}"
  done
  for ((i++; i < ${#words[@]}; i++)); do
    w="${words[i]}"
    case "$w" in
      -C) i=$((i + 1)); base="$(resolve "$base" "$(dec "${words[i]:-.}")")"; gdir="$base" ;;
      --git-dir | --work-tree | --git-dir=* | --work-tree=*)
        gd=true
        if [[ "$w" == *=* ]]; then v="${w#*=}"; else i=$((i + 1)); v="${words[i]:-.}"; fi
        gdir="$(resolve "$base" "$(dec "$v")")"
        [[ "$w" == --git-dir* ]] && gdir="${gdir%/.git}"
        ;;
      -c | --namespace | --config-env | --super-prefix | --attr-source) i=$((i + 1)) ;;
      -*) ;;
      *) si=$i; return 0 ;;
    esac
  done
  return 0
}

# Sets cdir to the repo a commit segment runs in.
# Sets wide when the commit also takes working-tree content: -a, --all or paths.
commit_scope() { # commit_scope <base> <segment>
  local w i j
  gitcmd "$1" "$2"
  cdir="$gdir"
  wide=false
  for ((i = si + 1; si >= 0 && i < ${#words[@]}; i++)); do
    w="${words[i]}"
    case "$w" in
      --) ((i + 1 < ${#words[@]})) && wide=true; return 0 ;;
      --all | --pathspec-from-file*) wide=true ;;
      --author | --date | --message | --file | --reuse-message | --reedit-message | \
        --template | --cleanup | --trailer | --fixup | --squash) i=$((i + 1)) ;;
      --*) ;;
      -?*)
        for ((j = 1; j < ${#w}; j++)); do
          case "${w:j:1}" in
            a) wide=true ;;
            [mFCct]) ((j + 1 == ${#w})) && i=$((i + 1)); break ;;
          esac
        done
        ;;
      # A redirection and its target are no paths.
      [0-9]\>* | \>* | [0-9]\<* | \<*) [[ ! "$w" =~ ^[0-9]*(\>\>?|\<)$ ]] || i=$((i + 1)) ;;
      *) wide=true; return 0 ;;
    esac
  done
  return 0
}

# Records the paths a git add -f stages in fdir and fpath; the scratch index replays them.
forced_add() { # forced_add <base> <segment>
  local w i force=false rest=false paths=()
  gitcmd "$1" "$2"
  for ((i = si + 1; si >= 0 && i < ${#words[@]}; i++)); do
    w="${words[i]}"
    if $rest; then paths+=("$(dec "$w")"); continue; fi
    case "$w" in
      --) rest=true ;;
      --f*) force=true ;;
      --pathspec-from-file=*) paths+=(":/") ;;
      --*) ;;
      -*f*) force=true ;;
      -*) ;;
      *) paths+=("$(dec "$w")") ;;
    esac
  done
  $force || return 0
  ((${#paths[@]})) || paths=(":/")
  for w in "${paths[@]}"; do
    fdir+=("$gdir")
    fpath+=("$w")
  done
}

# True when a git config call writes a key that disables hooks, defines an alias, forces a push,
# lets clean delete without -f, or turns on autostash; also an edit, or an unset or section
# change that drops core.hooksPath.
config_write() { # config_write <segment>
  local w i n=0 key="" mode=set
  gitcmd . "${1,,}"
  ((si >= 0)) && [[ "${words[si]}" == config ]] || return 1
  for ((i = si + 1; i < ${#words[@]}; i++)); do
    w="${words[i]}"
    case "$w" in
      --get* | -l | --list | get | list) return 1 ;;
      -e | --edit | edit) return 0 ;;
      --unset* | unset) mode="unset" ;;
      remove-section | rename-section) mode=section ;;
      -f | --file | --blob | --type | --default | --comment | --value | --url) i=$((i + 1)) ;;
      [0-9]\>* | \>* | \<*) break ;;
      set) ;;
      -*) if abbr "$w" --remove-section 5 || abbr "$w" --rename-section 5; then mode=section; fi ;;
      *) ((n++)) || key="$(dec "$w")" ;;
    esac
  done
  # Any write to core.hooksPath blocks: unsetting it, or its section, drops a protective hook path.
  case "$mode" in
    unset) [[ "$key" == core.hookspath ]] ;;
    section) [[ "$key" == core ]] ;;
    *) ((n >= 2)) && [[ "$key" =~ ^(core\.hookspath|alias\..+|remote\..+\.(push|mirror)|clean\.requireforce|(rebase|merge)\.autostash)$ ]] ;;
  esac
}

# True when a word after the subcommand matches the regex.
has() { # has <regex>
  local w
  for w in "${words[@]:si+1}"; do [[ "$w" =~ $1 ]] && return 0; done
  return 1
}

# True for a relative path that stays strictly below the cwd: no absolute path, glob, ~,
# :-magic, or . or .. that reaches the cwd or above.
plain() { # plain <word> <base>
  local p part abs top d=0 parts=()
  p="$(dec "$1")"
  [[ -n "$p" && "$p" != /* && "$p" != :* && "$p" != \~* && "$p" != *[\$\`\{\}\*\?\[]* && "$2" != *[\$\`]* ]] || return 1
  IFS=/ read -ra parts <<< "$p"
  for part in "${parts[@]}"; do
    case "$part" in
      '' | .) ;;
      ..) d=$((d - 1)); ((d >= 0)) || return 1 ;;
      *) d=$((d + 1)) ;;
    esac
  done
  ((d > 0)) || return 1
  # Measured from the effective base after -C and cd: the path must sit strictly inside the
  # repo there, and must not be a repo root itself.
  abs="$(realpath -m "$2/$p")"
  top="$(git -C "$2" rev-parse --show-toplevel 2>/dev/null)" || top="$(realpath -m "$2")"
  [[ "$abs" == "$top"/* ]] || return 1
  [[ ! -d "$abs" || "$(git -C "$abs" rev-parse --show-toplevel 2>/dev/null)" != "$abs" ]]
}

# True when a word is an unambiguous-length prefix of a long option.
abbr() { # abbr <word> <long option> <shortest prefix length>
  ((${#1} >= $3)) && [[ "$2" == "${1%%=*}"* ]]
}

# True when every argument word of a checkout or restore is a plain path or a ref; option
# values are skipped, and --pathspec-from-file counts as whole-tree.
plain_args() { # plain_args, after gitcmd
  local w i
  for ((i = si + 1; i < ${#words[@]}; i++)); do
    w="${words[i]}"
    if [[ "$w" == --pathspec* ]]; then return 1; fi
    if [[ "$w" == -b || "$w" == -B || "$w" == -s ]] || { [[ "$w" != *=* ]] &&
      { abbr "$w" --orphan 4 || abbr "$w" --source 4 || abbr "$w" --conflict 5; }; }; then
      i=$((i + 1))
      continue
    fi
    [[ "$w" == -?* ]] || plain "$w" "$gdir" || return 1
  done
}

# Blocks a git call that hides or discards work.
hazard() { # hazard <base> <segment>
  local force='^(-[A-Za-z]*f[A-Za-z]*|--f(o(r(ce?)?)?)?)$' why="" wide=false
  gitcmd "$1" "$2"
  ((si >= 0)) || return 0
  case "${words[si]}" in
    stash)
      [[ "${words[si + 1]:-}" =~ ^(list|show|create)$ ]] ||
        why='Blocked: git stash hides work. Commit instead, or compare against HEAD in git worktree add --detach ../<repo>-wt/base HEAD.'
      ;;
    # rebase.autoStash and merge.autoStash from -c or GIT_CONFIG_* stash like --autostash.
    pull | rebase | merge)
      if has '^--autos(t[a-z]*)?$' || [[ "$ctx" =~ (rebase|merge)\.autostash ]]; then
        why='Blocked: --autostash or autoStash stashes work. Commit first, then pull, rebase or merge.'
      fi
      ;;
    reset)
      if has '^--h(a(rd?)?)?$' || has "$nonlit_re"; then
        why='Blocked: git reset --hard or a non-literal reset argument discards work. Commit, then git revert.'
      fi
      ;;
    checkout | restore | clean | switch)
      case "${words[si]}" in
        # clean.requireForce=false from -c or GIT_CONFIG_* makes clean delete without -f.
        clean) { has "$force" || [[ "$ctx" == *clean.requireforce* || "$ctx" == *git_config_* ]]; } && wide=true ;;
        switch) { has "$force" || has '^--di(s(c(a(r(d(-(c(h(a(n(g(es?)?)?)?)?)?)?)?)?)?)?)?)?$'; } && wide=true ;;
        checkout) { has "$force" || ! plain_args; } && wide=true ;;
        # --staged alone only unstages; --worktree or -W with it still discards.
        restore)
          ! plain_args && { ! has '^(--st(a(g(ed?)?)?)?|-[A-Za-z]*S[A-Za-z]*)$' ||
            has '^(--w(o(r(k(t(r(ee?)?)?)?)?)?)?|-[A-Za-z]*W[A-Za-z]*)$'; } && wide=true ;;
      esac
      ! $wide || why='Blocked: a whole-tree discard loses work. Commit, then git revert; single-path discards stay allowed.'
      ;;
    rm | checkout-index | read-tree | submodule)
      # A forced rm of plain paths inside the repo removes only those files.
      if { [[ "${words[si]}" == rm ]] && has "$force" && ! plain_args; } ||
        { [[ "${words[si]}" == checkout-index ]] && has "$force"; } ||
        { [[ "${words[si]}" == read-tree ]] && has '^-[A-Za-z]*u[A-Za-z]*$' &&
          { has '^--reset$' || has '^-[A-Za-z]*m[A-Za-z]*$'; }; } ||
        { [[ "${words[si]}" == submodule && "${words[si + 1]:-}" =~ ^(deinit|update)$ ]] && has "$force"; }; then
        why='Blocked: a forced rm, checkout-index, read-tree -u or submodule deinit or update discards work. Commit, then git revert.'
      fi
      ;;
    worktree)
      [[ "${words[si + 1]:-}" != remove ]] || ! has "$force" ||
        why='Blocked: git worktree remove --force discards staged work. Use plain git worktree remove and read its refusal.'
      ;;
  esac
  [[ -z "$why" ]] || { echo "$why" >&2; exit 2; }
}

# True when a word holds an expansion, glob or brace expansion with no literal prefix, or a
# literal prefix that starts with -, so it can expand into an option or a subcommand.
optlike() { # optlike <word>
  local pre
  [[ "$1" =~ $nonlit_re ]] || return 1
  pre="${1%%[\$\`*?[{]*}"
  [[ -z "$pre" || "$pre" == -* ]]
}

# Blocks a commit-creating call whose repo the guard cannot name.
notliteral() { # notliteral <subcommand> <cause>
  printf 'Blocked: git %s, repo not literal (%s). A git call that creates commits or discards work needs a literal repo path: git -C <path> %s, or cd <path> && git %s.\n' "$1" "$2" "$1" "$1" >&2
  exit 2
}

# True when a git segment creates a commit: commit, commit-tree, merge or pull without --ff-only,
# cherry-pick, revert, am, rebase, pull, or any --continue.
creates_commit() { # creates_commit <base> <segment>
  local w
  gitcmd "$1" "$2"
  ((si >= 0)) || return 1
  # The last of --ff-only, --ff and --no-ff wins; only a final --ff-only creates no commit.
  if [[ "${words[si]}" == merge || "${words[si]}" == pull ]]; then
    local ff=""
    for w in "${words[@]:si+1}"; do
      if abbr "$w" --ff-only 6; then ff=only; elif [[ "$w" == --ff || "$w" == --no-ff ]]; then ff="$w"; fi
    done
    [[ "$ff" != only ]] || return 1
  fi
  [[ "${words[si]}" =~ ^(commit|commit-tree|merge|cherry-pick|revert|am|rebase|pull)$ ]] || has '^--continue$'
}

# Runs the whole guard on a command git runs itself; a commit inside it blocks there.
nested_check() { # nested_check <command> <cwd>
  local out rc=0
  out="$(jq -nc --arg c "$1" --arg d "$2" '{cwd: $d, tool_input: {command: $c}}' |
    GIT_GUARD_NESTED=1 bash "${BASH_SOURCE[0]}" 2>&1)" || rc=$?
  ((rc == 0)) && return 0
  printf 'Blocked: git rebase --exec or git submodule foreach would run a blocked command.\n%s\n' "$out" >&2
  exit 2
}

# Checks the commands of git rebase --exec and git submodule foreach, after gitcmd.
nested() { # nested
  local w i cmd=""
  for ((i = si + 1; si >= 0 && i < ${#words[@]}; i++)); do
    w="${words[i]}"
    if [[ "${words[si]}" == submodule && "$w" == foreach ]]; then
      for ((i++; i < ${#words[@]}; i++)); do
        [[ "${words[i]}" == -q || "${words[i]}" == --quiet ]] || abbr "${words[i]}" --recursive 4 || break
      done
      for w in "${words[@]:i}"; do cmd+="$(dec "$w") "; done
      nested_check "$cmd" "$gdir"
      return 0
    fi
    [[ "${words[si]}" == rebase ]] || continue
    if [[ "$w" =~ ^-[A-Za-z]*x$ ]] || { [[ "$w" != *=* ]] && abbr "$w" --exec 4; }; then
      i=$((i + 1))
      w="${words[i]:-}"
    elif [[ "$w" =~ ^-[A-Za-z]*x(.+)$ ]]; then
      w="${BASH_REMATCH[1]}"
    elif [[ "$w" == --e*=* ]] && abbr "$w" --exec 4; then
      w="${w#*=}"
    else
      continue
    fi
    nested_check "$(dec "$w")" "$gdir"
  done
}

# Blocks a commit the guard cannot scan.
unscanned() { # unscanned <cause> [output]
  printf 'git-guard: commit not scanned (%s). Install the pinned gitleaks with scripts/setup-dev-machine.sh, or commit in a call of its own from a literal repo path.\n' "$1" >&2
  [[ -z "${2:-}" ]] || printf '%s\n' "$2" >&2
  exit 2
}

# Scans the git diff of the repo, or with --staged its staged diff; a finding blocks.
leaks() { # leaks <repo> [--staged]
  local out rc=0
  out="$("$GITLEAKS" git --pre-commit ${2:+"$2"} --no-banner --redact -v \
    --log-level error --exit-code 42 -- "$1" 2>&1)" || rc=$?
  if [[ "$rc" -eq 42 ]]; then
    printf 'Blocked: gitleaks found secrets in this commit.\n%s\n' "$out" >&2
    exit 2
  elif [[ "$rc" -ne 0 ]]; then
    unscanned "gitleaks failed with exit $rc" "$out"
  fi
}

# Scans what the commit can contain. Hook time precedes the whole Bash call, so an earlier
# git add has not run yet: a scratch index with untracked files as intent-to-add covers it.
scan() { # scan <repo> <wide> <added> <subcommand>
  [[ "$1" != *[\$\`]* ]] || notliteral "$4" "path $1"
  command -v "$GITLEAKS" >/dev/null 2>&1 || unscanned "gitleaks not found"
  local top
  # gitleaks git scans only the diff under the path it gets, so a subdirectory would hide the rest.
  top="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" || unscanned "$1 is not a git repo"
  leaks "$top" --staged
  if [[ "$3" == true ]]; then
    local index k
    tmp="$(mktemp -d)"
    index="$(git -C "$top" rev-parse --path-format=absolute --git-path index 2>/dev/null)" || index=""
    [[ -f "$index" ]] && cp "$index" "$tmp/index"
    GIT_INDEX_FILE="$tmp/index" git -C "$top" add -N -A >/dev/null 2>&1 || true
    for k in "${!fpath[@]}"; do
      GIT_INDEX_FILE="$tmp/index" git -C "${fdir[k]}" add -N -f -- "${fpath[k]}" >/dev/null 2>&1 || true
    done
    GIT_INDEX_FILE="$tmp/index" leaks "$top"
    rm -rf "$tmp"
  elif [[ "$2" == true ]]; then
    leaks "$top"
  fi
}

cwd="${lines[0]:-}"
[[ -n "$cwd" ]] || cwd="$PWD"

# Fail closed, in a call whose text names git, where an expansion can change which hazard runs:
# a command word, a word before the git subcommand, a word of a hazard subcommand that can
# expand into an option, and a builtin that can change a later git call.
nonlit_re='[$`*?[]|\{[^{}]*(,|\.\.)[^{}]*\}'
# Words that keep the next word in command position.
prefix_re='if|then|else|elif|do|while|until|!|\{|time|command|builtin|exec'
hazards=" push send-pack commit commit-tree merge cherry-pick revert am rebase pull checkout restore switch clean reset stash config submodule worktree rm checkout-index read-tree "
struct=""
gitcall=false
for ((n = 1; n < ${#lines[@]}; n++)); do
  line="${lines[n]}"
  case "$line" in
    $'\x01G 1') gitcall=true; continue ;;
    $'\x01'* | '%'[{}\<\>PAON]) continue ;;
  esac
  read -ra ws <<< "$line"
  if ((${#ws[@]} == 0)); then
    # A substitution in command position spells the command word.
    if [[ "${lines[n + 1]:-}" == '%{' ]]; then
      depth=0
      for ((m = n + 1; m < ${#lines[@]}; m++)); do
        case "${lines[m]}" in '%{') depth=$((depth + 1)) ;; '%}') depth=$((depth - 1)) ;; esac
        ((depth)) || break
      done
      [[ ! "${lines[m + 1]:-}" =~ [^[:space:]] ]] || struct="${struct:-a command word from a substitution}"
    fi
    continue
  fi
  for ((i = 0; i < ${#ws[@]}; i++)); do
    [[ "${ws[i]}" =~ ^([A-Za-z_][A-Za-z0-9_]*)= ]] || break
    [[ "${BASH_REMATCH[1]}" != PATH ]] || struct="${struct:-an assignment of PATH}"
    if ((${#ws[@]} == 1)) && [[ "${BASH_REMATCH[1]}" == GIT_* ]]; then struct="${struct:-an assignment of ${BASH_REMATCH[1]}}"; fi
  done
  cw="${ws[i]:-}"
  [[ -n "$cw" ]] || continue
  if [[ "$cw" != '[' && "$cw" != '[[' && "$cw" =~ $nonlit_re ]]; then
    struct="${struct:-command word $cw}"
    # A glob or brace command word that can expand to git makes this a git call.
    # shellcheck disable=SC2053 # the right side is a glob on purpose
    if [[ "$cw" =~ \{[^{}]*,[^{}]*\} ]] || { [[ "$cw" != *[\$\`]* ]] && [[ git == $cw ]]; }; then gitcall=true; fi
  fi
  case "$cw" in
    alias | eval | source | . | shopt | enable | trap) struct="${struct:-builtin $cw}" ;;
    export | declare | local | readonly | typeset | unset)
      for w in "${ws[@]:i+1}"; do
        [[ ! "$w" =~ (^|=)(GIT_[A-Z_]*|PATH)(=|$) && ! "$w" =~ $nonlit_re ]] || struct="${struct:-$cw $w}"
      done
      ;;
  esac
  [[ "$line" =~ $g ]] || continue
  gitcmd . "$line"
  for ((i = 0; i < ${#words[@]}; i++)); do
    [[ "${words[i]}" =~ (^|/)git$ ]] && break
  done
  # Global options and the subcommand: -c values must be literal, others must not expand to an option.
  for ((i++; i < ${#words[@]} && (si < 0 || i <= si); i++)); do
    w="${words[i]}"
    if [[ "$w" == -c || "$w" == --config-env ]]; then
      i=$((i + 1))
      [[ ! "${words[i]:-}" =~ $nonlit_re ]] || struct="${struct:-git -c ${words[i]}}"
    elif [[ "$w" == -C ]]; then
      # A -C value names a directory; a commit under a non-literal one blocks at the scan.
      i=$((i + 1))
    elif ((i == si)) && [[ "$w" =~ $nonlit_re ]]; then
      struct="${struct:-git subcommand $w}"
    elif optlike "$w"; then
      struct="${struct:-git option $w}"
    fi
  done
  if ((si < 0)) || [[ "$hazards" != *" ${words[si]} "* ]]; then continue; fi
  [[ "${words[si]}" != worktree || "${words[si + 1]:-}" == remove ]] || continue
  for ((i = si + 1; i < ${#words[@]}; i++)); do
    w="${words[i]}"
    # A message, file or exec value is data; the heredoc message idiom puts $( there.
    if [[ "$w" =~ ^(--message|--file|--exec|-x|-[A-Za-z]*[mF])$ ]]; then i=$((i + 1)); continue; fi
    [[ ! "$w" =~ ^(--message=|--file=|--exec=|-[A-Za-z]*m.) ]] || continue
    if optlike "$w"; then struct="${struct:-git ${words[si]} argument $w}"; fi
  done
done
if $gitcall && [[ -n "$struct" ]]; then
  printf 'Blocked: non-literal command structure (%s). Spell the word literally or quote it with a literal prefix.\n' "$struct" >&2
  exit 2
fi

added=false
env_cfg=""
fdir=()
fpath=()
# dir follows the literal cd sequence; ? marks a directory the guard cannot follow: a cd behind a
# keyword, after ||, inside an if, case, loop or brace body, with a redirection or a non-literal
# argument, in a pipeline or background, cd -, pushd and popd. A substitution body starts in the cwd only while no cd came before.
dir="$cwd"
stack=()
cdseen=false
pending=false
depth=0
for ((n = 1; n < ${#lines[@]}; n++)); do
  seg="${lines[n]}"
  case "$seg" in
    $'\x01'* | '%P' | '%A' | '%O' | '%N') continue ;;
    '%{' | '%<')
      stack+=("$dir")
      if [[ "$seg" == '%<' ]] && $cdseen; then dir="?"; fi
      continue
      ;;
    '%}' | '%>') if ((${#stack[@]})); then dir="${stack[-1]}"; unset 'stack[-1]'; fi; continue ;;
  esac
  # sep is the &&, || or | that joins this command to the one before, if any.
  sep=""
  for ((m = n - 1; m > 0; m--)); do
    [[ "${lines[m]}" =~ ^[[:space:]]*$ || "${lines[m]}" == '%{' ]] || break
  done
  [[ "${lines[m]}" != %[NOP] ]] || sep="${lines[m]}"
  # A cd that was not first in its and-or list may not have run once that list ends; a
  # pipeline stays inside the list.
  if $pending && [[ "$sep" != %[NP] ]]; then dir="?"; pending=false; fi
  read -ra ws <<< "$seg"
  pre=0
  envrepo=false
  for ((i = 0; i < ${#ws[@]}; i++)); do
    [[ "${ws[i]}" =~ ^([A-Za-z_][A-Za-z0-9_]*=.*|$prefix_re)$ ]] || break
    pre=$((pre + 1))
    [[ ! "${ws[i]}" =~ ^GIT_(DIR|WORK_TREE|INDEX_FILE)= ]] || envrepo=true
  done
  # A cd inside an if, case, loop or brace body, or after ||, may not run: the repo is unknown.
  for w in "${ws[@]}"; do
    case "$w" in
      if | case | for | while | until | select | \{) depth=$((depth + 1)) ;;
      fi | 'esac' | done | \}) ((depth == 0)) || depth=$((depth - 1)) ;;
      then | else | elif | do | \! | time | command | builtin | exec) continue ;;
    esac
    break
  done
  case "${ws[i]:-}" in
    cd)
      cdseen=true
      if ((pre == 0 && depth == 0 && ${#ws[@]} <= 2)) && [[ "$sep" != '%O' ]] && [[ ! "${ws[1]:-~}" =~ $nonlit_re && "${ws[1]:-~}" != -* &&
        "${lines[n - 1]}" != '%P' && "${lines[n + 1]:-}" != %[PA\{] ]]; then
        dir="$(resolve "$dir" "$(dec "${ws[1]:-~}")")"
        [[ "$sep" != %N ]] || pending=true
      else
        dir="?"
      fi
      continue
      ;;
    pushd | popd) cdseen=true; dir="?"; continue ;;
  esac
  low="${seg,,}"
  [[ "$low" =~ git_config_(parameters|count|key_[0-9]+|value_[0-9]+)= ]] && env_cfg+=" $low"
  [[ "$seg" =~ $g ]] || continue
  ctx="$low$env_cfg"
  hooks_off=false
  [[ "$ctx" =~ $hooks_path ]] && hooks_off=true
  if config_write "$seg"; then
    echo 'Blocked: git config may not write core.hooksPath, alias.*, remote.*.push, remote.*.mirror, clean.requireForce or an autoStash key.' >&2
    exit 2
  fi
  if [[ "$ctx" =~ $alias_cfg ]]; then
    echo 'Blocked: git -c, --config-env and GIT_CONFIG_* may not define an alias.' >&2
    exit 2
  fi
  hazard "$dir" "$seg"
  if [[ "$seg" =~ ${g}(push|send-pack)([[:space:]]|$) ]] &&
    { [[ "$seg" =~ $push_bad ]] || [[ "$ctx" =~ $push_cfg ]] || $hooks_off; }; then
    echo 'Blocked: git push with force, +refspec, --mirror, --no-verify, a forcing (+) push refspec or mirror override, or core.hooksPath is not allowed.' >&2
    exit 2
  fi
  # A substitution right after the git word or a global option can spell the subcommand or the repo.
  gitcmd "$dir" "$seg"
  if ((si < 0)) && [[ "${lines[n + 1]:-}" == '%{' ]]; then
    notliteral "<subcommand>" "a substitution before the git subcommand"
  fi
  # A wrapper (timeout, nice, sudo, nohup, flock, find -exec ...) runs git out of the guard's sight.
  if [[ -n "$wrap" && si -ge 0 && "${words[si]}" =~ ^(checkout|restore|switch|clean|reset|stash|rm|checkout-index|read-tree)$ ]] ||
    { [[ -n "$wrap" ]] && creates_commit "$dir" "$seg"; }; then
    notliteral "${words[si]}" "git under $wrap"
  fi
  nested
  if [[ "$seg" =~ ${g}(add|stage)([[:space:]]|$) ]]; then
    added=true
    forced_add "$dir" "$seg"
  fi
  creates_commit "$dir" "$seg" || continue
  [[ -z "${GIT_GUARD_NESTED:-}" ]] || notliteral "${words[si]}" "a commit inside rebase --exec or submodule foreach"
  [[ "$gdir" != \?* ]] || notliteral "${words[si]}" "a cd the guard cannot follow"
  ! $envrepo || notliteral "${words[si]}" "GIT_DIR, GIT_WORK_TREE or GIT_INDEX_FILE"
  ! $gd || notliteral "${words[si]}" "--git-dir or --work-tree"
  if [[ "${words[si]}" =~ ^(merge|am|rebase|cherry-pick|pull)$ ]] && { has '^--no-veri(fy?)?$' || $hooks_off; }; then
    echo "Blocked: git ${words[si]} with --no-verify or core.hooksPath skips the commit hooks." >&2
    exit 2
  fi
  if [[ "${words[si]}" == commit ]]; then
    if [[ "$seg" =~ $commit_bad ]] || $hooks_off; then
      echo 'Blocked: git commit with -n, --no-verify or core.hooksPath is not allowed.' >&2
      exit 2
    fi
    commit_scope "$dir" "$seg"
  else
    cdir="$gdir"
    wide=false
  fi
  scan "$cdir" "$wide" "$added" "${words[si]}"
done
exit 0
