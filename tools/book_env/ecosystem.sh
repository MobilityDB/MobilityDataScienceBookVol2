#!/bin/bash
#
# This MobilityDB code is provided under The PostgreSQL License.
# Copyright (c) 2025-2026, Université libre de Bruxelles and MobilityDB
# contributors
#
# Permission to use, copy, modify, and distribute this software and its
# documentation for any purpose, without fee, and without a written
# agreement is hereby granted, provided that the above copyright notice and
# this paragraph and the following two paragraphs appear in all copies.
#
# IN NO EVENT SHALL UNIVERSITE LIBRE DE BRUXELLES BE LIABLE TO ANY PARTY FOR
# DIRECT, INDIRECT, SPECIAL, INCIDENTAL, OR CONSEQUENTIAL DAMAGES, INCLUDING
# LOST PROFITS, ARISING OUT OF THE USE OF THIS SOFTWARE AND ITS DOCUMENTATION,
# EVEN IF UNIVERSITE LIBRE DE BRUXELLES HAS BEEN ADVISED OF THE POSSIBILITY
# OF SUCH DAMAGE.
#
# UNIVERSITE LIBRE DE BRUXELLES SPECIFICALLY DISCLAIMS ANY WARRANTIES,
# INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY
# AND FITNESS FOR A PARTICULAR PURPOSE. THE SOFTWARE PROVIDED HEREUNDER IS ON
# AN "AS IS" BASIS, AND UNIVERSITE LIBRE DE BRUXELLES HAS NO OBLIGATIONS TO
# PROVIDE MAINTENANCE, SUPPORT, UPDATES, ENHANCEMENTS, OR MODIFICATIONS.
#

# Build MobilityDB, MEOS and the bindings the book uses from their GitHub repositories, each as
# its continuous integration builds it, and install them where the chapters find them:
#
#   bash tools/book_env/ecosystem.sh [--ref <Repo>=<ref>]... [--skip-tests] [--only <Repo>]...
#
# Every repository is a clone under SRC (default: ~/src), made when missing. A clone is only
# fetched into, never reset: each build runs in a detached worktree SRC/ecosystem/<Repo> at the
# default branch of https://github.com/MobilityDB/<Repo>, or at the ref --ref names, such as
# --ref PyMEOS=pull/127/head for a pull request. The bindings are built and tested by
# tools/refresh-binding.sh of MEOS-API, which reads the tools/refresh.conf of each binding, the
# definition its CI uses; they all bind one libmeos built from the MobilityDB worktree.
#
# What is installed, and where:
# - PyMEOS-CFFI and PyMEOS: into the Python on PATH (the venv BOOK_ENV/venv once env.sh is
#   sourced);
# - JMEOS, MobilitySpark and MobilityFlink: into the Maven repository of env.sh (BOOK_ENV/m2);
# - MobilityDuck: into the extension directory of its DuckDB version, ~/.duckdb/extensions;
# - MEOS and the MobilityDB extension of PostgreSQL: into /usr/local, which needs root, so the
#   script runs SRC/ecosystem/install-system.sh with sudo when sudo needs no password and
#   otherwise prints the command to run.
#
# SRC/ecosystem/STATE lists the commit each repository was built at.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
. "$REPO/tools/book_env/env.sh"
SRC=${SRC:-$HOME/src}
ECO=$SRC/ecosystem
CHAIN=$ECO/meos-chain
PG_CONFIG=${PG_CONFIG:-$(command -v pg_config)}
# A MobilityDB build needs the H3 release its CMakeLists.txt requires; H3_LIBRARY and
# H3_INCLUDE_DIR name it when the system H3 is another release
H3=()
[ -n "${H3_LIBRARY:-}" ] && H3+=(-DH3_LIBRARY="$H3_LIBRARY")
[ -n "${H3_INCLUDE_DIR:-}" ] && H3+=(-DH3_INCLUDE_DIR="$H3_INCLUDE_DIR")
export H3_LIBRARY H3_INCLUDE_DIR

BINDINGS=(PyMEOS-CFFI PyMEOS JMEOS MobilitySpark MobilityFlink MobilityDuck)
declare -A REF=()
ONLY=()
while [ $# -gt 0 ]; do
  case "$1" in
    --ref) REF[${2%%=*}]=${2#*=}; shift 2 ;;
    --only) ONLY+=("$2"); shift 2 ;;
    --skip-tests) export SKIP_TESTS=1; shift ;;
    -h|--help) sed -n '/^# Build MobilityDB/,/^set -euo/p' "$0" | sed '$d;s/^# \{0,1\}//'; exit 0 ;;
    *) echo "ecosystem.sh: unknown argument $1" >&2; exit 2 ;;
  esac
done
[ ${#ONLY[@]} -gt 0 ] && BINDINGS=("${ONLY[@]}")
mkdir -p "$ECO"
: > "$ECO/STATE.new"

# checkout <Repo>: the worktree ECO/<Repo> at the ref asked for, else the default branch
checkout() {
  local name=$1 url=https://github.com/MobilityDB/$1 clone=$SRC/$1 wt=$ECO/$1 ref
  ref=${REF[$name]:-$(git ls-remote --symref "$url" HEAD | sed -n 's#^ref: refs/heads/\(.*\)\tHEAD#\1#p')}
  [ -d "$clone/.git" ] || git clone -q "$url" "$clone"
  git -C "$clone" fetch -q "$url" "$ref"
  if [ -e "$wt/.git" ]; then
    git -C "$wt" checkout -q --detach FETCH_HEAD 2>/dev/null ||
      git -C "$wt" checkout -q --detach "$(git -C "$clone" rev-parse FETCH_HEAD)"
  else
    git -C "$clone" worktree add -q --detach "$wt" FETCH_HEAD
  fi
  git -C "$wt" submodule update -q --init --recursive
  printf '%s\t%s\t%s\n' "$name" "$ref" "$(git -C "$wt" rev-parse HEAD)" >> "$ECO/STATE.new"
}

echo "== MobilityDB and MEOS-API"
checkout MobilityDB
checkout MEOS-API
MDB=$ECO/MobilityDB
# The extension of PostgreSQL and libmeos, built for the system install; the bindings build
# their own libmeos from the same worktree through refresh-binding.sh
cmake -S "$MDB" -B "$ECO/build-mobilitydb" -DALL=ON -DCMAKE_BUILD_TYPE=Release \
  -DPOSTGRESQL_PG_CONFIG="$PG_CONFIG" "${H3[@]}" > "$ECO/build-mobilitydb.log"
cmake --build "$ECO/build-mobilitydb" -j "$(nproc)" >> "$ECO/build-mobilitydb.log"
cmake -S "$MDB" -B "$ECO/build-meos" -DMEOS=ON -DALL=ON -DCMAKE_BUILD_TYPE=Release \
  "${H3[@]}" > "$ECO/build-meos.log"
cmake --build "$ECO/build-meos" -j "$(nproc)" >> "$ECO/build-meos.log"

# refresh <Repo> [args]: build and test one binding as its CI does, by calling MEOS-API's
# #refresh-binding.sh (the runner the chain step of setup.sh reaches through MobilityFlink's
# tools/refresh-from-master.sh); --mdb "$MDB" binds it to the libmeos of the MobilityDB worktree
refresh() {
  local name=$1; shift
  echo "== $name"
  bash "$ECO/MEOS-API/tools/refresh-binding.sh" --binding "$ECO/$name" --work-dir "$CHAIN" \
    --meos-api "$ECO/MEOS-API" "$@" 2>&1 | tee "$ECO/$name.log" | tail -5
}

for b in "${BINDINGS[@]}"; do
  case "$b" in
    PyMEOS-CFFI) checkout PyMEOS-CFFI; refresh PyMEOS-CFFI --mdb "$MDB" ;;
    PyMEOS)
      [ -e "$ECO/PyMEOS-CFFI/.git" ] || checkout PyMEOS-CFFI
      checkout PyMEOS
      refresh PyMEOS --mdb "$MDB" --depends "$ECO/PyMEOS-CFFI"
      python3 -m pip install -q --no-deps "$ECO/PyMEOS" ;;
    JMEOS) checkout JMEOS; refresh JMEOS --mdb "$MDB" ;;
    MobilitySpark|MobilityFlink)
      [ -e "$ECO/JMEOS/.git" ] || checkout JMEOS
      checkout "$b"
      refresh "$b" --mdb "$MDB" --jmeos "$ECO/JMEOS"
      (cd "$ECO/$b" && LD_LIBRARY_PATH="$CHAIN/prefix/lib" \
        mvn -B -q -Dmeos.lib.dir="$CHAIN/prefix/lib" -DskipTests install) ;;
    MobilityDuck)
      checkout MobilityDuck
      # MobilityDuck pins the MEOS it builds (vcpkg_ports/meos/portfile.cmake): without --mdb,
      # refresh-binding.sh clones MobilityDB at that pin into a chain of its own
      CHAIN_SAVED=$CHAIN; CHAIN=$ECO/meos-chain-duck
      refresh MobilityDuck
      CHAIN=$CHAIN_SAVED
      ext=$(find "$ECO/MobilityDuck/build/release" -name 'mobilityduck.duckdb_extension' | head -1)
      ver=$(git -C "$ECO/MobilityDuck/duckdb" describe --tags --abbrev=0)
      mkdir -p "$HOME/.duckdb/extensions/$ver/linux_amd64"
      cp "$ext" "$HOME/.duckdb/extensions/$ver/linux_amd64/" ;;
    *) echo "ecosystem.sh: unknown binding $b" >&2; exit 2 ;;
  esac
done

# The system part: MEOS and the extension of PostgreSQL into /usr/local
# The H3 release MobilityDB requires goes first, built from its tag by MobilityDB's own script as
# its CI does: the libraries load the libh3 the loader finds, and /usr/local/lib comes before the
# system directories
cat > "$ECO/install-system.sh" <<EOF
#!/bin/bash
set -euo pipefail
bash "$MDB/.github/scripts/install-h3.sh" /usr/local
cmake --install "$ECO/build-meos"
cmake --install "$ECO/build-mobilitydb"
ldconfig
EOF
if sudo -n true 2>/dev/null; then
  sudo bash "$ECO/install-system.sh"
else
  echo "== to install MEOS and the MobilityDB extension in /usr/local, run: sudo bash $ECO/install-system.sh"
fi
# STATE keeps the last build of each repository
touch "$ECO/STATE"
awk -F'\t' 'NR==FNR { new[$1] = $0; next } !($1 in new) { print } END { for (k in new) print new[k] }' \
  "$ECO/STATE.new" "$ECO/STATE" | sort > "$ECO/STATE.tmp"
mv "$ECO/STATE.tmp" "$ECO/STATE"; rm -f "$ECO/STATE.new"
echo "== done"; cat "$ECO/STATE"
