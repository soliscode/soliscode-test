#!/usr/bin/env bash
# Copyright 2026 Evan Bergstrom
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# Tests scripts/release/release.sh's choice of version (docs/design/reference/maven-central.md, section 4): the series
# from the POM's revision, the tags that count, the agreement with origin's tags, and where the entry goes in
# RELEASES.md. Maven is a stub; nothing is built or installed.
# Usage: scripts/tests/test-release.sh

set -euo pipefail

root=$(git rev-parse --show-toplevel)
failures=0
ran=0
fail() {
    echo "FAIL: $*" >&2
    failures=$((failures + 1))
}

scratch=$(mktemp -d "${TMPDIR:-/tmp}/test-release.XXXXXX")
trap 'rm -rf "$scratch"' EXIT

stubs="$scratch/stubs"
mkdir -p "$stubs"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > "$MVN_ARGS_FILE"\n' > "$stubs/mvn"
chmod +x "$stubs/mvn"
changes="$scratch/changes.md"
echo '- A change.' > "$changes"

# A scratch repository with the scripts, a POM of the given revision, a v0.1.8 release and the renamed old tags.
make_repo() {   # <dir> <revision>
    local repo=$1
    git init -q -b main "$repo"
    git -C "$repo" config user.email test@example.com
    git -C "$repo" config user.name test
    git -C "$repo" config commit.gpgSign false
    git -C "$repo" config tag.gpgSign false
    mkdir -p "$repo/scripts/release" "$repo/scripts/lib"
    cp "$root/scripts/release/release.sh" "$repo/scripts/release/"
    cp "$root/scripts/lib/records.sh" "$repo/scripts/lib/"
    printf '<project>\n  <properties>\n    <revision>%s</revision>\n  </properties>\n</project>\n' "$2" > "$repo/pom.xml"
    printf '# Releases\n\n## Unreleased\n\n## 0.1.8 — 2026-12-07\n\nOld.\n' > "$repo/RELEASES.md"
    git -C "$repo" add -A
    git -C "$repo" commit -q -m one
    git -C "$repo" tag -a -m 0.1.8 v0.1.8
    git -C "$repo" tag old-v1.0.14
    git -C "$repo" tag v1.0.x-not-a-release
    git init -q --bare "$repo.origin.git"
    git -C "$repo" remote add origin "$repo.origin.git"
    git -C "$repo" push -q origin main --tags
}

# Records a green full verify for HEAD's tree, as verify.sh does.
verified() {
    local dir
    dir="$1/.git/soliscode/verified"
    mkdir -p "$dir"
    printf 'date=x\ncommit=x\ntests=7\n' > "$dir/$(git -C "$1" rev-parse 'HEAD^{tree}')"
}

# Runs release.sh in a repository; prints its output and exit status as the last line.
release() {
    local status=0 out
    out=$(cd "$1" && PATH="$stubs:$PATH" MVN_ARGS_FILE="$scratch/mvn-args" \
          bash scripts/release/release.sh --changes "$changes" 2>&1) || status=$?
    printf '%s\nexit=%s\n' "$out" "$status"
}

expect() {   # <name> <expected exit: 0 or fail> <text the output must hold> <output>
    ran=$((ran + 1))
    local name=$1 want=$2 text=$3 out=$4
    if [[ "$want" == 0 ]]; then
        [[ "$out" == *$'\nexit=0' ]] || { fail "$name: expected success, got: $out"; return; }
    else
        [[ "$out" != *$'\nexit=0' ]] || { fail "$name: expected a refusal, got success: $out"; return; }
    fi
    [[ "$out" == *"$text"* ]] || fail "$name: the output lacks '$text': $out"
}

check() {   # <name> <condition result: 0 or 1>
    ran=$((ran + 1))
    [[ "$2" == 0 ]] || fail "$1"
}

# --- The first release of a series is .0; v0.1.*, old-v1.0.* and other v1.0.* names do not count. ---
a="$scratch/a"
make_repo "$a" 1.0-SNAPSHOT
verified "$a"
expect "the first 1.0 release" 0 "released 1.0.0" "$(release "$a")"
check "the tag v1.0.0" "$(git -C "$a" rev-parse -q --verify refs/tags/v1.0.0 > /dev/null; echo $?)"
check "the Maven build is 1.0.0" "$(grep -qx -- '-Drevision=1.0.0' "$scratch/mvn-args"; echo $?)"
check "the entry's coordinates" "$(grep -q 'Maven Central coordinates: `com.soliscode:soliscode-test:1.0.0`' "$a/RELEASES.md"; echo $?)"
check "the entry above 0.1.8" "$(awk '/^## 1\.0\.0 /{n=NR} /^## 0\.1\.8 /{o=NR} END{exit !(n && o && n < o)}' "$a/RELEASES.md"; echo $?)"

# --- The next is one past the highest, numerically (1.0.11 after 1.0.10, which sorts below 1.0.9 as text). ---
git -C "$a" push -q origin main refs/tags/v1.0.0
for n in 1 2 3 4 5 6 7 8 9 10; do git -C "$a" tag "v1.0.$n"; done
git -C "$a" push -q origin --tags
verified "$a"
expect "the release after 1.0.10" 0 "released 1.0.11" "$(release "$a")"

# --- Without an Unreleased section, the entry goes above the newest release of any series. ---
b="$scratch/b"
make_repo "$b" 1.0-SNAPSHOT
printf '# Releases\n\n## 1.0.0 — 2026-12-20\n\nFirst.\n\n## 0.1.8 — 2026-12-07\n\nOld.\n' > "$b/RELEASES.md"
git -C "$b" tag v1.0.0
git -C "$b" commit -q -am "no unreleased"
git -C "$b" push -q origin main --tags
verified "$b"
expect "a release with no Unreleased section" 0 "released 1.0.1" "$(release "$b")"
check "the entry above 1.0.0 without Unreleased" "$(awk '/^## 1\.0\.1 /{n=NR} /^## 1\.0\.0 /{o=NR} END{exit !(n && o && n < o)}' "$b/RELEASES.md"; echo $?)"

# --- A new series takes its .0, whatever the older series has. ---
c="$scratch/c"
make_repo "$c" 1.1-SNAPSHOT
git -C "$c" tag v1.0.0
git -C "$c" push -q origin --tags
verified "$c"
expect "the first 1.1 release" 0 "released 1.1.0" "$(release "$c")"

# --- Agreement with origin. ---
d="$scratch/d"
make_repo "$d" 1.0-SNAPSHOT
verified "$d"
git -C "$d" tag v1.0.0
git -C "$d" push -q origin refs/tags/v1.0.0
git -C "$d" tag -d v1.0.0 > /dev/null
rm -f "$scratch/mvn-args"
expect "a clone missing a tag on origin" fail "origin has the tag v1.0.0, which this clone lacks" "$(release "$d")"
check "nothing built for a stale clone" "$([[ ! -e "$scratch/mvn-args" ]]; echo $?)"
git -C "$d" commit -q --allow-empty -m other
git -C "$d" tag v1.0.0 HEAD
verified "$d"
expect "a tag at another commit on origin" fail "the tag v1.0.0 is at" "$(release "$d")"
git -C "$d" remote set-url origin "$scratch/no-such-origin.git"
expect "origin unreachable" fail "could not read origin's tags" "$(release "$d")"
# A tag of the series only here (an old one origin no longer has) would move the version past origin's.
f="$scratch/f"
make_repo "$f" 1.0-SNAPSHOT
verified "$f"
git -C "$f" tag v1.0.14
rm -f "$scratch/mvn-args"
expect "a tag here and not on origin" fail "the tag v1.0.14 is here but not on origin" "$(release "$f")"
check "nothing built with a local-only tag" "$([[ ! -e "$scratch/mvn-args" ]]; echo $?)"
git -C "$f" tag -d v1.0.14 > /dev/null
# v1.0.1 only here, v1.0.10 only on origin: the name must match whole.
git -C "$f" tag v1.0.10
git -C "$f" push -q origin refs/tags/v1.0.10
git -C "$f" tag v1.0.1
expect "a tag here whose name begins one on origin" fail "the tag v1.0.1 is here but not on origin" "$(release "$f")"
git -C "$f" tag -d v1.0.1 v1.0.10 > /dev/null
git -C "$f" push -q origin --delete refs/tags/v1.0.10
out=$(MAVEN_OPTS=-Dkey=hunter3 release "$f")
expect "MAVEN_OPTS with a property" fail "MAVEN_OPTS sets a property" "$out"
check "MAVEN_OPTS's value not shown" "$([[ "$out" != *hunter3* ]]; echo $?)"
out=$(MAVEN_ARGS=-Dtoken=hunter2 release "$f")
expect "MAVEN_ARGS" fail "MAVEN_ARGS is set" "$out"
check "MAVEN_ARGS's value not shown" "$([[ "$out" != *hunter2* ]]; echo $?)"

# --- The revision. ---
e="$scratch/e"
make_repo "$e" 1.0.3
verified "$e"
expect "a revision that is not MAJOR.MINOR-SNAPSHOT" fail "is not MAJOR.MINOR-SNAPSHOT" "$(release "$e")"

if [[ $failures -gt 0 ]]; then
    echo "test-release.sh: $failures of $ran checks failed" >&2
    exit 1
fi
echo "test-release.sh: all $ran checks passed"
