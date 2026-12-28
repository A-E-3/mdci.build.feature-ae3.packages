#!/usr/bin/env bash

[ full != "$MDSC_DETAIL" ] || set -x

type Prefix >/dev/null 2>&1 || . "$( myx.common which lib/prefix )"
type Parallel >/dev/null 2>&1 || . "$( myx.common which lib/parallel )"

MakeCachedProjectAe3Packages(){
	local projectName="$1"
	if [ -z "$projectName" ] ; then
		echo "⛔ ERROR: MakeCachedProjectAe3Packages: 'projectName' argument is required!" >&2 ; return 1
	fi

	local sourceDir="$MDSC_SOURCE/$projectName/ae3-packages"
	if [ ! -d "$sourceDir" ] ; then
		echo "skipping: $projectName, no ae3-packages folder" >&2
		return 0
	fi

	local packageDir packageName packageTarget packageStatus=0
	for packageDir in "$sourceDir"/*/ ; do
		packageDir="${packageDir%/}"
		packageName="${packageDir##*/}"
		if [ ! -f "$packageDir/package.json" ] ; then
			echo "skipping: $packageDir, no package.json" >&2
			continue
		fi
		packageTarget="$MDSC_OUTPUT/distro/$projectName/$packageName.tar.gz"
		Distro DistroBuildProblems --clear output 2201-ae3-packages "$projectName" "ae3-packages/$packageName"
		echo "tarring: $packageDir..." >&2
		mkdir -p "$MDSC_OUTPUT/distro/$projectName"
		if (
			cd "$packageDir" && tar -czf "$packageTarget.new" \
				--format=posix \
				--no-xattrs \
				$( if tar --version 2>/dev/null | grep -q GNU ; then
					echo --no-acls --no-selinux
				fi ) \
				$( if tar --version 2>/dev/null | grep -qi bsdtar ; then
					echo --disable-copyfile $( [ "$(uname)" != FreeBSD ] || echo --no-mac-metadata )
				fi ) \
				--exclude='*/.*' \
				--exclude='Icon?' \
				--exclude='CVS' \
				*
		) ; then
			mv -f -- "$packageTarget.new" "$packageTarget"
		else
			rm -f -- "$packageTarget.new"
			echo "⛔ ERROR: package not built: $projectName $packageName" >&2
			Distro DistroBuildProblems --add output 2201-ae3-packages "$projectName" "ae3-packages/$packageName" "package not built"
			packageStatus=1
		fi
	done
	return $packageStatus
}

Require ListDistroProvides
ListDistroProvides --select-changed --filter-and-cut "source-process" \
| { grep -e " ae3-packages$" || : ; } \
| cut -d" " -f1 \
| Parallel -v Prefix -2 MakeCachedProjectAe3Packages
