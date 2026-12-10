#!/usr/bin/env bash
# Guard: a PreToolUse hook. Reads the tool call on stdin and denies it when it
# matches a rule below. Prints nothing (no decision) when the call is fine.
# It is a seatbelt, not a sandbox: see the README for what it cannot catch.
# No set -u: bash 3.2 (macOS) treats empty arrays as unset.

command -v jq >/dev/null 2>&1 || { echo "guard: jq not found, checks skipped" >&2; exit 0; }

input=$(cat)
printf '%s' "$input" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')

deny() {
  jq -n --arg r "Guard blocked this: $1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: $r
    }
  }'
  exit 0
}

unquote() { local s=${1//\"/}; s=${s//\'/}; printf '%s' "$s"; }

# Is this path a secret file? .env files (not templates), private SSH keys,
# anything else in .ssh except public material, and .pem files.
is_secret() {
  local p b
  p=$(unquote "$1")
  [ -n "$p" ] || return 1
  b=${p##*/}
  case "$b" in
    .env.example|.env.sample|.env.template|.env.dist|.env.defaults) return 1 ;;
    .env|.env.*|*.env) return 0 ;;
    *.pem) return 0 ;;
    *.pub|known_hosts|known_hosts.old|authorized_keys|config) ;;
    id_rsa|id_dsa|id_ecdsa|id_ed25519|id_ecdsa_sk|id_ed25519_sk) return 0 ;;
  esac
  case "$p" in
    */.ssh/*|.ssh/*)
      case "$b" in *.pub|known_hosts|known_hosts.old|authorized_keys|config) return 1 ;; esac
      return 0 ;;
  esac
  return 1
}

secret_msg="that path holds secrets (.env, SSH key or .pem). Ask the user to share the specific value you need instead of reading the file."

case "$tool" in
  Read|Edit|MultiEdit|Write|NotebookEdit)
    path=$(printf '%s' "$input" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty')
    if is_secret "$path"; then deny "$tool on $path: $secret_msg"; fi
    exit 0 ;;
  Grep)
    path=$(printf '%s' "$input" | jq -r '.tool_input.path // empty')
    glob=$(printf '%s' "$input" | jq -r '.tool_input.glob // empty')
    if is_secret "$path" || is_secret "$glob"; then deny "Grep over ${path:-$glob}: $secret_msg"; fi
    exit 0 ;;
  Bash) ;;
  *) exit 0 ;;
esac

cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
[ -n "$cmd" ] || exit 0
flat=$(printf '%s' "$cmd" | tr '\n\t' '  ')

# Whole-command patterns first: downloads piped or substituted into an interpreter.
# Regexes live in variables and use bracket classes so bash 3.2 (macOS) and
# bash 5 read them the same way.
interp='(sudo[[:space:]]+)?((ba|z|da|k|fi)?sh|python3?|perl|ruby|node)'
re_pipe="(curl|wget)[^|]*[|][[:space:]]*${interp}([[:space:]]|$)"
re_procsub='(ba|z)?sh[[:space:]]+(-[a-z]+[[:space:]]+)*[<][(][[:space:]]*(curl|wget)'
re_cmdsub="(ba|z)?sh[[:space:]]+-c[[:space:]]+[\"']?[\$][(][[:space:]]*(curl|wget)"
if [[ $flat =~ $re_pipe ]] || [[ $flat =~ $re_procsub ]] || [[ $flat =~ $re_cmdsub ]]; then
  deny "a downloaded script would run straight from the network. Download it to a file, read it, then run it if it is safe."
fi
if [[ $flat == *--no-preserve-root* ]]; then
  deny "rm with --no-preserve-root can delete the whole filesystem."
fi

read_verbs=' cat less more head tail bat nl grep egrep fgrep rg ag awk sed cut sort uniq strings xxd od hexdump base64 cp mv scp rsync tar zip gzip source . vi vim nvim nano emacs code open diff cmp '
home_target='^(/|/[*]|~|~/|~/[*]|[$]HOME|[$]HOME/|[$]HOME/[*]|[$][{]HOME[}]|[$][{]HOME[}]/|[$][{]HOME[}]/[*]|/Users/[^/]+/?|/home/[^/]+/?|/root/?)$'

# Split into simple commands on ; && || | & newlines, subshells and backticks.
segments=$(printf '%s\n' "$cmd" | awk '{ gsub(/\|\||&&|;|\||&|\$\(|\(|\)|`/, "\n"); print }')

while IFS= read -r seg; do
  read -ra w <<< "$seg"
  [ ${#w[@]} -gt 0 ] || continue
  # Skip env assignments and harmless prefixes to find the real command.
  i=0
  while [ $i -lt ${#w[@]} ]; do
    case "${w[$i]}" in
      *=*|command|builtin|exec|nohup|time|env) i=$((i + 1)) ;;
      *) break ;;
    esac
  done
  [ $i -lt ${#w[@]} ] || continue
  first=$(unquote "${w[$i]}")
  first=${first##*/}
  args=("${w[@]:$((i + 1))}")

  case "$first" in
    sudo|doas)
      deny "$first runs with root rights. Ask the user to run it themselves if it is really needed." ;;
    rm)
      r=0 f=0
      for a in "${args[@]}"; do
        case "$a" in
          --recursive) r=1 ;;
          --force) f=1 ;;
          --*) ;;
          -*) [[ $a == *[rR]* ]] && r=1; [[ $a == *f* ]] && f=1 ;;
        esac
      done
      if [ $r -eq 1 ] && [ $f -eq 1 ]; then
        for a in "${args[@]}"; do
          [[ $a == -* ]] && continue
          t=$(unquote "$a")
          if [[ $t =~ $home_target ]]; then deny "rm -rf on $t would delete the root or home directory."; fi
        done
      fi ;;
    git)
      sub="" j=0
      while [ $j -lt ${#args[@]} ]; do
        a=${args[$j]}
        case "$a" in
          -C|-c|--git-dir|--work-tree) j=$((j + 2)); continue ;;
          -*) j=$((j + 1)); continue ;;
          *) sub=$a; break ;;
        esac
      done
      rest=("${args[@]:$((j + 1))}")
      if [ "$sub" = push ]; then
        for a in "${rest[@]}"; do
          case "$a" in
            --force|-f) deny "git push --force rewrites remote history. Use --force-with-lease if the user agrees." ;;
            --force-with-lease*|--force-if-includes) ;;
            --*) ;;
            -*) [[ $a == *f* ]] && deny "git push -f rewrites remote history. Use --force-with-lease if the user agrees." ;;
            +*) deny "pushing a +refspec force-overwrites the remote branch." ;;
          esac
        done
      fi
      if [ "$sub" = reset ]; then
        for a in "${rest[@]}"; do
          [ "$a" = --hard ] && deny "git reset --hard throws away uncommitted work. Use git stash first, or ask the user."
        done
      fi ;;
  esac

  # Reading a secret file from the shell.
  if [[ $read_verbs == *" $first "* ]]; then
    # For copy-style commands the last path is the destination, not a read.
    srcs=()
    for a in "${args[@]}"; do [[ $a == -* ]] || srcs+=("$a"); done
    case "$first" in
      cp|mv|scp|rsync) [ ${#srcs[@]} -gt 1 ] && srcs=("${srcs[@]:0:$((${#srcs[@]} - 1))}") ;;
    esac
    for a in ${srcs[@]+"${srcs[@]}"}; do
      if is_secret "$a"; then deny "$first $(unquote "$a"): $secret_msg"; fi
    done
  fi
  for a in "${args[@]}"; do
    if [[ $a == \<* ]] && is_secret "${a#<}"; then deny "reading ${a#<}: $secret_msg"; fi
  done
  for ((k = 0; k < ${#args[@]}; k++)); do
    if [ "${args[$k]}" = "<" ] && [ $((k + 1)) -lt ${#args[@]} ] && is_secret "${args[$((k + 1))]}"; then
      deny "reading ${args[$((k + 1))]}: $secret_msg"
    fi
  done
done <<< "$segments"

exit 0
