# Shared by tests/e2e*.sh. The caller sets root and stack, then sources this file.
# E2E_SETUP_HOOK (optional): a command run inside each fresh repo, for a machine-specific
# workaround (e.g. retarget an SDK the machine cannot run); the repo files stay untouched.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
r="$work/repo"
failures=0
skips=0

# setup: a fresh repo = fixture + kit + stack, installed the way README says.
setup() {
  rm -rf "$r" && mkdir -p "$r"
  cp -r "$root/fixtures/$stack-sample/." "$root/kit/." "$root/stacks/$stack/." "$r/"
  mkdir "$r/.claude" && cp -r "$r/.agents/skills" "$r/.claude/skills"
  if [ -n "${E2E_SETUP_HOOK:-}" ]; then (cd "$r" && sh -c "$E2E_SETUP_HOOK"); fi
}

# expect <name> <ok|fail> <text the output must contain>; runs $script (default scripts/check)
expect() {
  out=$(cd "$r" && sh "${script:-scripts/check}" 2>&1); code=$?
  if [ "$2" = ok ] && [ $code -ne 0 ]; then verdict="want exit 0, got $code"
  elif [ "$2" = fail ] && [ $code -eq 0 ]; then verdict="want non-zero exit, got 0"
  elif ! printf '%s' "$out" | grep -qF -- "$3"; then verdict="output lacks: $3"
  else echo "PASS $1"; return; fi
  echo "FAIL $1: $verdict"; printf '%s\n' "$out" | sed 's/^/    /'
  failures=$((failures + 1))
}

# expect_missing <text> <tool>...: with only /usr/bin:/bin on PATH, check fails with <text>.
# Skipped when one of the tools lives there (e.g. apt-installed Go on Linux CI).
expect_missing() {
  want=$1; shift
  for tool in "$@"; do
    if PATH=/usr/bin:/bin command -v "$tool" >/dev/null 2>&1; then
      echo "SKIP $tool missing: $tool is in /usr/bin or /bin on this machine"; skips=$((skips + 1)); return
    fi
  done
  out=$(cd "$r" && PATH=/usr/bin:/bin sh scripts/check 2>&1); code=$?
  if [ $code -ne 0 ] && printf '%s' "$out" | grep -qF -- "$want"; then echo "PASS $1 missing"
  else echo "FAIL $1 missing: exit $code"; printf '%s\n' "$out" | sed 's/^/    /'; failures=$((failures + 1)); fi
}

finish() {
  echo "failures: $failures skipped: $skips"
  [ $failures -eq 0 ]
}
