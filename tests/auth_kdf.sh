#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/auth.sh"

fail() { printf 'not ok - %s\n' "$1" >&2; exit 1; }
pass() { printf 'ok - %s\n' "$1"; }

command -v argon2 >/dev/null 2>&1 || fail "Argon2 CLI must be installed for KDF tests"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
config="$HOME/.config/ternux"
file="$config/startup-password"
mkdir -p "$config"
chmod 0700 "$HOME" "$HOME/.config" "$config"

salt=0123456789abcdef0123456789abcdef
phc="$(_tnx_argon2_hash 'correct horse' "$salt")" || fail "Argon2id hash generation"
expected_phc='$argon2id$v=19$m=32768,t=3,p=1$MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY$VPWxrI6cgBXGBu+A4gdOKVdvsRvoe5KlOa72Fw3wihY'
[[ "$phc" == "$expected_phc" ]] || fail "fixed Argon2id v=19 test vector"
[[ "$phc" =~ ^\$argon2id\$v=19\$m=32768,t=3,p=1\$[A-Za-z0-9+/]{43}\$[A-Za-z0-9+/]{43}$ ]] || fail "PHC parameters and version"
short_password="$(printf '%1024s' '' | tr ' ' x)"
long_password="$(printf '%1025s' '' | tr ' ' x)"
_tnx_auth_password_within_limit "$short_password" || fail "1024-byte password must be accepted"
if _tnx_auth_password_within_limit "$long_password"; then fail "passwords over 1024 bytes must be rejected"; fi
if _tnx_argon2_hash "$long_password" "$salt" >/dev/null 2>&1; then fail "Argon2 hashing must reject over-limit input"; fi
pass "fixed Argon2id vector and 1024-byte input boundary"
_tnx_argon2_verify 'correct horse' "$phc" || fail "Argon2id correct-password verification"
if _tnx_argon2_verify 'wrong horse' "$phc"; then fail "Argon2id wrong-password rejection"; fi
pass "Argon2id v=19 PHC generation and verification"

probe="$(printf '%s' 'ternux-kdf-contract-check' | argon2 "$salt" -id -t 1 -m 15 -p 1 -l 32 -e -v 13 2>/dev/null)" || fail "guest CLI contract probe"
printf '%s\n' "$probe" | awk -F '\044' 'NF == 6 && $1 == "" && $2 == "argon2id" && $3 == "v=19" && $4 == "m=32768,t=1,p=1" && length($5) == 43 && length($6) == 43 { ok=1 } END { exit !ok }' || fail "guest CLI PHC contract"
pass "guest Argon2 CLI stdin and PHC contract probe"

# _tnx_auth_guest_ready used to build its verification script as a plain
# single-quoted `sh -c '...'` argument containing its own embedded single
# quotes (the argon2 salt literal, the awk program) -- bash has no quote
# nesting, so the first embedded quote silently closed the outer one and
# truncated the script mid-command-substitution. This only failed on a
# real device with real guests prepared; nothing in CI exercised the real
# function (the rest of this file replaces it with a mock below), so the
# bug shipped in #437 until a real run of `tx auth migrate` hit it.
captured_script=""
tnx_guest_run_script() { captured_script="$1"; return 0; }
tnx_distro_installed_managed_list() { printf 'debian\nalpine\n'; }
tnx_distro_user() { [ "$1" = alpine ] && printf 'different-user\n' || printf 'sbj\n'; }
_tnx_auth_guest_ready || fail "guest readiness check must succeed once the guest script is well-formed"
[ -n "$captured_script" ] || fail "guest readiness check must build a verification script"
bash -n <<< "$captured_script" || fail "guest readiness verification script must be syntactically valid bash"
printf '%s' "$captured_script" | grep -Fq "getent passwd 'different-user'" || fail "guest readiness script must substitute the resolved per-guest username"
printf '%s' "$captured_script" | grep -Fq '[ "alpine" != alpine ]' || fail "guest readiness script must compare against the real distro name, not a stale value"
unset -f tnx_guest_run_script tnx_distro_installed_managed_list tnx_distro_user
pass "guest readiness verification script is well-formed bash and substitutes the right user/distro"

legacy_salt=abcdef0123456789abcdef0123456789
legacy_digest="$(printf '%s:%s' "$legacy_salt" 'legacy password' | sha256sum | awk '{print $1}')"
printf '%s %s\n' "$legacy_salt" "$legacy_digest" > "$file"
chmod 0600 "$file"
_tnx_auth_verify_record 'legacy password' "$file" || fail "legacy SHA-256 compatibility"
if _tnx_auth_verify_record 'wrong password' "$file"; then fail "legacy wrong-password rejection"; fi
source_hash="$(sha256sum "$file" | awk '{print $1}')"
_tnx_auth_write_v2 "$file" 'legacy password' "$source_hash" || fail "atomic legacy-to-v2 promotion"
grep -Eq '^v2 \$argon2id\$v=19\$m=32768,t=3,p=1\$' "$file" || fail "v2 record format"
[ "$(stat -c '%a' "$file")" = 600 ] || fail "v2 record mode 0600"
_tnx_auth_verify_record 'legacy password' "$file" || fail "v2 record verification"
if _tnx_auth_verify_record 'wrong password' "$file"; then fail "v2 wrong-password rejection"; fi
pass "legacy compatibility and atomic v2 promotion"

printf '%s %s\n' "$legacy_salt" "$legacy_digest" > "$file"
chmod 0600 "$file"
stale_hash="$(sha256sum "$file" | awk '{print $1}')"
printf 'concurrent replacement\n' > "$file"
chmod 0600 "$file"
before="$(sha256sum "$file" | awk '{print $1}')"
if _tnx_auth_write_v2 "$file" 'legacy password' "$stale_hash"; then fail "stale source fingerprint rejection"; fi
after="$(sha256sum "$file" | awk '{print $1}')"
[ "$before" = "$after" ] || fail "stale migration must preserve the current record"
ln -s "$file" "$tmp/startup-password-link"
if _tnx_auth_read_record "$tmp/startup-password-link" >/dev/null 2>&1; then fail "symlink verifier rejection"; fi
pass "stale-source and symlink protections"

check_auth_lock() {
  local TNX_AUTH_LOCK_FD
  _tnx_auth_lock "$config"
  [ -n "${TNX_AUTH_LOCK_FD:-}" ]
}
check_auth_lock || fail "startup verifier lock"
[ "$(stat -c '%a' "$config/startup-password.lock")" = 600 ] || fail "lock file mode 0600"
pass "startup verifier lock"

# A non-interactive password change must not prepare guests or install packages.
source "$ROOT/lib/password.sh"
tnx_fail() { :; }
tnx_ok() { :; }
tnx_confirm() { printf 'confirm-called\n' >> "$tmp/side-effects"; return 0; }
_tnx_auth_guest_ready() { printf 'guest-ready-called\n' >> "$tmp/side-effects"; return 1; }
_tnx_auth_prepare_guests() { printf 'guest-prepare-called\n' >> "$tmp/side-effects"; return 0; }
if tnx_cmd_password startup </dev/null; then fail "non-interactive password change must be rejected"; fi
[ ! -s "$tmp/side-effects" ] || fail "non-interactive password change must not prepare guests"
pass "non-interactive password change is rejected before guest side effects"
