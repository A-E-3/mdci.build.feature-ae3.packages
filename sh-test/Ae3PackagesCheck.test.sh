#!/usr/bin/env bash
rigHere="$( cd "$( dirname "$0" )" && pwd -P )" || exit 1
rigBuilder="${1:-$rigHere/../builders/source-process/2201-ae3-packages.sh}"
rigRoot="$( mktemp -d "$rigHere/.rig-ae3-packages.XXXXXX" )" || exit 1
trap 'chmod -R u+rw "$rigRoot" ; rm -rf -- "$rigRoot"' EXIT

export MMDAPP="$rigRoot" MDSC_SOURCE="$rigRoot/sources" MDSC_OUTPUT="$rigRoot/.local/output-cache"
rigPackage="$MDSC_SOURCE/rig/svc/ae3-packages/pkg.rig"
rigArchive="$MDSC_OUTPUT/distro/rig/svc/pkg.rig.tar.gz"
rigRegistry="$MDSC_OUTPUT/output-problems.index.txt"
mkdir -p "$rigPackage/resources/sub" "$MDSC_OUTPUT"
echo '{}' > "$rigPackage/package.json"
echo data > "$rigPackage/resources/sub/file.txt"
echo hidden > "$rigPackage/resources/sub/.hidden"
echo hidden > "$rigPackage/.top-hidden"

. "${MDLT_ORIGIN:?}/myx/myx.distro-system/sh-scripts/DistroBuildProblems.fn.sh" || exit 1
Distro(){ "$@" ; }
Require(){ : ; }
ListDistroProvides(){ echo "rig/svc ae3-packages" ; }

rigPassCount=0 rigFailCount=0
rigAssert(){
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRows(){ cut -f2- "$rigRegistry" 2>/dev/null | tr '\t\n' ' ;' ; }
rigRun(){ ( set -e -o pipefail ; . "$rigBuilder" ) > "$rigRoot/run.log" 2>&1 ; }

rigRun
rigAssert "the archive holds the package files and no dot files" \
	"$( tar -tzf "$rigArchive" 2>/dev/null | grep -v '/$' | sort | tr '\n' ' ' )" "package.json resources/sub/file.txt "
rigAssert "a good build registers nothing" "$( rigRows )" ""

cp "$rigArchive" "$rigRoot/good.tar.gz" 2>/dev/null
chmod 000 "$rigPackage/resources/sub/file.txt"
rigRun
rigAssert "a failed tar is registered" "$( rigRows )" "rig/svc ae3-packages/pkg.rig package not built 2201-ae3-packages;"
rigAssert "and leaves the last good archive in place" "$( cmp -s "$rigArchive" "$rigRoot/good.tar.gz" && echo same )" "same"
rigAssert "and no part file" "$( ls "${rigArchive%/*}" | tr '\n' ' ' )" "pkg.rig.tar.gz "

chmod 600 "$rigPackage/resources/sub/file.txt"
rigRun
rigAssert "a clean rebuild clears the entry" "$( rigRows )" ""

if [ "$rigFailCount" -eq 0 ] ; then
	echo "AE3 PACKAGES CHECK PASSED: $rigPassCount assertion(s)"
	exit 0
fi
echo "AE3 PACKAGES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)"
exit 1
