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

# Tests scripts/release/deploy.sh against stubs (mvn, gpg, pgrep) in a scratch repository with a bare origin
# (docs/design/reference/maven-central.md, section 5, "Tests"). Nothing is built or uploaded.
# Usage: scripts/tests/test-deploy.sh

set -euo pipefail

root=$(git rev-parse --show-toplevel)
failures=0
ran=0
fail() {
    echo "FAIL: $*" >&2
    failures=$((failures + 1))
}

scratch=$(mktemp -d "${TMPDIR:-/tmp}/test-deploy.XXXXXX")
trap 'rm -rf "$scratch"' EXIT

# --- The stubs: mvn records its arguments and stages the bundle $BUNDLE_KIND names; gpg is only looked for. ---
stubs="$scratch/stubs"
mkdir -p "$stubs"
cat > "$stubs/mvn" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$MVN_ARGS_FILE"
if [[ "${BUNDLE_KIND:-good}" != none ]]; then
    mkdir -p target/central-publishing
    python3 -I "$MAKE_BUNDLE" target/central-publishing/central-bundle.zip "${BUNDLE_VERSION}" "${BUNDLE_KIND:-good}"
fi
exit "${MVN_EXIT:-0}"
EOF
printf '#!/usr/bin/env bash\nexit 0\n' > "$stubs/gpg"
# pgrep finds no Maven build unless PGREP_FINDS is set, so that a build elsewhere on the machine does not fail the test
printf '#!/usr/bin/env bash\n[[ -n "${PGREP_FINDS:-}" ]]\n' > "$stubs/pgrep"
chmod +x "$stubs/mvn" "$stubs/gpg" "$stubs/pgrep"

# Writes a bundle: good (with every checksum), or with one fault, or with no checksums.
make_bundle="$scratch/make_bundle.py"
cat > "$make_bundle" <<'EOF'
import io, sys, zipfile
path, version, kind = sys.argv[1:]
if kind == "none":        # a build that failed before it staged anything
    sys.exit(0)
if kind == "not-a-zip":   # a damaged bundle, which the checker cannot open
    open(path, "w").write("not a zip")
    sys.exit(0)
def jar(names):
    b = io.BytesIO()
    with zipfile.ZipFile(b, "w") as z:
        for n in names:
            z.writestr(n, "x")
    return b.getvalue()
a = "soliscode-test"
base = f"com/soliscode/{a}/{version}/{a}-{version}"
files = {base + ".pom": b"<project/>", base + ".jar": jar(["x.class"])}
if kind != "no-sources":
    files[base + "-sources.jar"] = jar(["x.java"])
files[base + "-javadoc.jar"] = jar(["META-INF/MANIFEST.MF"] + ([] if kind == "empty-javadoc" else ["index.html"]))
with zipfile.ZipFile(path, "w") as z:
    z.writestr("com/", "")                  # directory entries, which the check ignores
    z.writestr(f"com/soliscode/{a}/", "")
    for name, data in files.items():
        z.writestr(name, data)
        if not (kind == "unsigned" and name == base + ".jar"):
            z.writestr(name + ".asc", "sig")
        if kind != "no-checksums":
            for s in (".md5", ".sha1", ".sha256", ".sha512"):   # the checksums the plugin writes
                z.writestr(name + s, "sum")
                z.writestr(name + ".asc" + s, "sum")
    if kind == "other-version":
        z.writestr(f"com/soliscode/{a}/1.0.9/{a}-1.0.9.pom", b"<project/>")
    if kind == "other-artifact":
        z.writestr(f"com/soliscode/soliscode-common/{version}/soliscode-common-{version}.pom", b"<project/>")
    if kind == "other-file":
        z.writestr(f"com/soliscode/{a}/{version}/notes.txt", "x")
EOF

# --- The scratch repository: the scripts, a POM in the 1.0 series, a bare origin, and a 0.1 release before. ---
repo="$scratch/repo"
git init -q -b main "$repo"
git -C "$repo" config user.email test@example.com
git -C "$repo" config user.name test
git -C "$repo" config commit.gpgSign false
git -C "$repo" config tag.gpgSign false
mkdir -p "$repo/scripts/release" "$repo/scripts/lib"
cp "$root/scripts/release/deploy.sh" "$repo/scripts/release/"
cp "$root/scripts/lib/records.sh" "$repo/scripts/lib/"
echo '<project><properties><revision>0.1-SNAPSHOT</revision></properties></project>' > "$repo/pom.xml"
echo '# Releases' > "$repo/RELEASES.md"
git -C "$repo" add -A
git -C "$repo" commit -q -m one
echo '## 0.1.8' >> "$repo/RELEASES.md"
git -C "$repo" commit -q -am "Release 0.1.8"
git -C "$repo" tag -a -m 0.1.8 v0.1.8
echo '<project><properties><revision>1.0-SNAPSHOT</revision></properties></project>' > "$repo/pom.xml"
git -C "$repo" commit -q -am two
git init -q --bare "$scratch/origin.git"
git -C "$repo" remote add origin "$scratch/origin.git"
git -C "$repo" push -q origin main refs/tags/v0.1.8
records="$repo/.git/soliscode/verified"
mkdir -p "$records"

# A record for a tree, as verify.sh writes one.
record() {
    printf 'date=x\ncommit=x\ntests=1\n' > "$records/$1"
}

# Runs deploy.sh in the scratch repository; prints its output and exit status as the last line.
deploy() {
    local status=0 out
    out=$(cd "$repo" && PATH="$stubs:$PATH" MVN_ARGS_FILE="$scratch/mvn-args" MAKE_BUNDLE="$make_bundle" \
          BUNDLE_VERSION="${BUNDLE_VERSION:-1.0.0}" BUNDLE_KIND="${BUNDLE_KIND:-good}" \
          bash scripts/release/deploy.sh "$@" 2>&1) || status=$?
    printf '%s\nexit=%s\n' "$out" "$status"
}

check() {   # <name> <condition result: 0 or 1>
    ran=$((ran + 1))
    [[ "$2" == 0 ]] || fail "$1"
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

# --- The version. ---
expect "a 0.1 version (the history, never deployed)" fail "with a major of 1 or more" "$(deploy 0.1.8)"
expect "a malformed version" fail "is not MAJOR.MINOR.PATCH" "$(deploy 1.0)"
expect "a snapshot" fail "is not MAJOR.MINOR.PATCH" "$(deploy 1.0-SNAPSHOT)"
expect "no version" fail "usage" "$(deploy)"
expect "an unknown option" fail "unknown option" "$(deploy --force 1.0.0)"

# --- A dry run: HEAD, for the next, unreleased version only. ---
head_tree=$(git -C "$repo" rev-parse 'HEAD^{tree}')
expect "a dry run with no record" fail "no green full verify on record for tree $head_tree" "$(deploy --dry-run 1.0.0)"
record "$head_tree"
expect "a dry run of a version not the next" fail "a dry run is for the next release, 1.0.0, not 1.0.1" "$(BUNDLE_VERSION=1.0.1 deploy --dry-run 1.0.1)"
expect "a dry run" 0 "the dry run of 1.0.0 passed the Portal's validation. Drop the deployment" "$(deploy --dry-run 1.0.0)"
echo dirty > "$repo/dirty.txt"
expect "a dry run of a dirty working copy" fail "not clean" "$(deploy --dry-run 1.0.0)"
rm "$repo/dirty.txt"
# A stale clone: v1.0.0 is on origin, not here.
git -C "$repo" tag -a -m 1.0.0 v1.0.0 HEAD~1
git -C "$repo" push -q origin refs/tags/v1.0.0
git -C "$repo" tag -d v1.0.0 > /dev/null
expect "a dry run of a version tagged on origin only" fail "v1.0.0 exists on origin" "$(deploy --dry-run 1.0.0)"
git -C "$repo" push -q origin --delete refs/tags/v1.0.0
# The next version numerically: after 1.0.0 to 1.0.10, 1.0.11 (1.0.10 sorts below 1.0.9 as text).
for n in 0 1 2 3 4 5 6 7 8 9 10; do git -C "$repo" tag "v1.0.$n" HEAD~1; done
expect "a dry run with tags here only" fail "the tag v1.0.0 is here but not on origin" "$(BUNDLE_VERSION=1.0.11 deploy --dry-run 1.0.11)"
git -C "$repo" push -q origin --tags
expect "a dry run after 1.0.10, of 1.0.10" fail "v1.0.10 exists" "$(BUNDLE_VERSION=1.0.10 deploy --dry-run 1.0.10)"
expect "a dry run after 1.0.10" 0 "the dry run of 1.0.11 passed" "$(BUNDLE_VERSION=1.0.11 deploy --dry-run 1.0.11)"
for n in 0 1 2 3 4 5 6 7 8 9 10; do
    git -C "$repo" push -q origin --delete "refs/tags/v1.0.$n"
    git -C "$repo" tag -d "v1.0.$n" > /dev/null
done
origin_url=$(git -C "$repo" remote get-url origin)
git -C "$repo" remote set-url origin "$scratch/no-such-origin.git"
expect "a dry run with origin unreachable" fail "cannot read the tags on origin" "$(deploy --dry-run 1.0.0)"
git -C "$repo" remote set-url origin "$origin_url"

# --- A real deploy needs the tag, here and on origin. ---
expect "no tag" fail "no tag v1.0.0 here" "$(deploy 1.0.0)"
echo '## 1.0.0' >> "$repo/RELEASES.md"
git -C "$repo" commit -q -am "Release 1.0.0"
git -C "$repo" tag -a -m 1.0.0 v1.0.0
expect "a tag missing on origin" fail "v1.0.0 is not on origin" "$(deploy 1.0.0)"
expect "a dry run of a released version" fail "v1.0.0 exists" "$(deploy --dry-run 1.0.0)"
git -C "$repo" push -q origin main refs/tags/v1.0.0

# --- The record, for the tree of the tag's parent. ---
rm -f "$records"/*
verified=$(git -C "$repo" rev-parse 'v1.0.0^^{tree}')
expect "no record" fail "no green full verify on record for tree $verified" "$(deploy 1.0.0)"
record "$(git -C "$repo" rev-parse 'v1.0.0^{tree}')"
expect "a record of the tag's own tree, not its parent's" fail "no green full verify on record for tree $verified" "$(deploy 1.0.0)"
record "$verified"

# --- A deploy that passes, and its command line. ---
expect "a good deploy" 0 "passed the Portal's validation. Check the deployment 'com.soliscode 1.0.0'" "$(deploy 1.0.0)"
want=$'-Drevision=1.0.0\n-B\n-P\nsoliscode-publish,!soliscode-merge,!soliscode-iterate\nclean\ndeploy'
ran=$((ran + 1))
[[ "$(cat "$scratch/mvn-args")" == "$want" ]] || fail "the Maven command line: $(cat "$scratch/mvn-args")"
ran=$((ran + 1))
[[ -z "$(git -C "$repo" worktree list | sed -n '2p')" ]] || fail "the worktree was left behind"
expect "a bundle with no checksums" 0 "passed the Portal's validation" "$(BUNDLE_KIND=no-checksums deploy 1.0.0)"
expect "Maven failed" fail "the build or the upload failed" "$(MVN_EXIT=1 deploy 1.0.0)"
expect "Maven failed before a bundle" fail "the build failed before it staged a bundle (Maven's exit 1)" "$(MVN_EXIT=1 BUNDLE_KIND=none deploy 1.0.0)"

# --- The bundle check. ---
expect "a missing signature" fail "no signature for com/soliscode/soliscode-test/1.0.0/soliscode-test-1.0.0.jar" "$(BUNDLE_KIND=unsigned deploy 1.0.0)"
expect "a missing sources jar" fail "lacks com/soliscode/soliscode-test/1.0.0/soliscode-test-1.0.0-sources.jar" "$(BUNDLE_KIND=no-sources deploy 1.0.0)"
expect "an empty Javadoc jar" fail "the Javadoc jar has no index.html" "$(BUNDLE_KIND=empty-javadoc deploy 1.0.0)"
expect "another version" fail "holds com/soliscode/soliscode-test/1.0.9/soliscode-test-1.0.9.pom" "$(BUNDLE_KIND=other-version deploy 1.0.0)"
expect "another artifact" fail "holds com/soliscode/soliscode-common/1.0.0/soliscode-common-1.0.0.pom" "$(BUNDLE_KIND=other-artifact deploy 1.0.0)"
expect "another file" fail "holds com/soliscode/soliscode-test/1.0.0/notes.txt" "$(BUNDLE_KIND=other-file deploy 1.0.0)"
expect "a failed check says Drop" fail "Drop the deployment 'com.soliscode 1.0.0'" "$(BUNDLE_KIND=other-file deploy 1.0.0)"
expect "a bundle the checker cannot open" fail "the bundle check could not complete" "$(BUNDLE_KIND=not-a-zip deploy 1.0.0)"

# --- A tag on origin at another commit. ---
git -C "$repo" tag -d v1.0.0 > /dev/null
git -C "$repo" tag -a -m moved v1.0.0 HEAD~1
expect "a tag at another commit on origin" fail "v1.0.0 on origin names" "$(deploy 1.0.0)"
git -C "$repo" tag -d v1.0.0 > /dev/null
git -C "$repo" fetch -q origin refs/tags/v1.0.0:refs/tags/v1.0.0

# --- A tag whose commit changes more than RELEASES.md. ---
echo extra > "$repo/other.txt"
git -C "$repo" add other.txt
echo '## 1.0.1' >> "$repo/RELEASES.md"
git -C "$repo" commit -q -am "Release 1.0.1"
git -C "$repo" tag -a -m 1.0.1 v1.0.1
git -C "$repo" push -q origin main refs/tags/v1.0.1
expect "a release commit that changes other files" fail "v1.0.1 changes other.txt" "$(BUNDLE_VERSION=1.0.1 deploy 1.0.1)"

# --- The environment. ---
expect "MAVEN_OPTS with a property" fail "MAVEN_OPTS sets a property" "$(MAVEN_OPTS=-Dx=y deploy 1.0.0)"
expect "MAVEN_ARGS" fail "MAVEN_ARGS is set" "$(MAVEN_ARGS=-q deploy 1.0.0)"
out=$(MAVEN_ARGS=-Dtoken=hunter2 MAVEN_OPTS=-Dkey=hunter3 deploy 1.0.0)
check "MAVEN_ARGS's value not shown" "$([[ "$out" != *hunter2* ]]; echo $?)"
out=$(JAVA_TOOL_OPTIONS=-Dkey=hunter3 deploy 1.0.0)
expect "JAVA_TOOL_OPTIONS with a property" fail "JAVA_TOOL_OPTIONS sets a property" "$out"
check "JAVA_TOOL_OPTIONS's value not shown" "$([[ "$out" != *hunter3* ]]; echo $?)"
expect "another Maven build" fail "another Maven build is running" "$(PGREP_FINDS=1 deploy 1.0.0)"

if [[ $failures -gt 0 ]]; then
    echo "test-deploy.sh: $failures of $ran checks failed" >&2
    exit 1
fi
echo "test-deploy.sh: all $ran checks passed"
