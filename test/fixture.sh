#!/bin/sh
# builds the fixture repositories the tests read, in a fresh directory $1:
#   repo/          a work tree whose history has loose objects only
#   packed.git     the same, gc'd: packs with OFS deltas and packed-refs
#   refdelta.git   the same, repacked with REF deltas, refs left loose, and
#                  HEAD on the branch topic/nested
#   detached.git   the same with HEAD detached at tag v1's commit
#   ofs.pack       HEAD's objects as a fetch would send them, OFS deltas
#   ref.pack       the same with REF deltas
#   head, v1, v2   the commit ids of HEAD, tag v1 and tag v2
#   tags           `<name> <commit>` per tag, sorted, as tags() reports them
#   heads          `<name> <commit>` per branch, sorted, as refs() reports them
#   <repo>.head    `<name> <commit>` of each repository's HEAD, as head() reports it
#   v1-big.txt     big.txt as tag v1 holds it
#   expect         the listing compare.sh writes for HEAD's tree
set -eu
here=$(cd "$(dirname "$0")" && pwd)
dir=$1
rm -rf "$dir"
mkdir -p "$dir"
cd "$dir"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=fixture GIT_AUTHOR_EMAIL=fixture@example.com
export GIT_COMMITTER_NAME=fixture GIT_COMMITTER_EMAIL=fixture@example.com
export GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z
git init -q -b main repo
cd repo
git config gc.auto 0
i=0
while [ $i -lt 400 ]; do
    echo "line $i of a file that changes a little in every commit"
    i=$((i + 1))
done > big.txt
mkdir -p src/deep/er "with space"
printf '#!/bin/sh\necho hi\n' > run.sh
chmod +x run.sh
ln -s big.txt link
ln -s ../../big.txt src/deep/uplink
: > empty
cp big.txt src/deep/er/copy.txt
echo "spaced" > "with space/file name.txt"
git add -A
git commit -q -m one
git tag -a v1 -m first
for n in 2 3 4 5 6; do
    awk -v n=$n '{ if (NR == n * 50) print "changed in commit " n; else print }' big.txt > big.new
    mv big.new big.txt
    echo "tail $n" >> src/deep/er/copy.txt
    git commit -q -am "commit $n"
done
chmod -x run.sh
chmod +x src/deep/er/copy.txt
git commit -q -am "modes"
git tag light
git tag -a v2 -m second
git -c advice.nestedTag=false tag -a nested -m "a tag of a tag" v2
git tag -a deep/name -m "a tag under a directory"
git branch side v1
git branch topic/nested HEAD~2
cd ..
git -C repo rev-parse HEAD > head
git -C repo rev-parse 'v1^{commit}' > v1
git -C repo rev-parse 'v2^{commit}' > v2
git -C repo for-each-ref --format='%(refname:strip=2) %(*objectname)%(objectname)' refs/tags \
    | awk '{ print $1, substr($2, 1, 40) }' | LC_ALL=C sort > tags
git -C repo for-each-ref --format='%(refname:strip=2) %(objectname)' refs/heads | LC_ALL=C sort > heads
git -C repo show 'v1:big.txt' > v1-big.txt
git clone -q --bare --no-local repo packed.git
git -C packed.git gc -q
git -C packed.git pack-refs --all
git clone -q --bare --no-local repo refdelta.git
git -C refdelta.git -c repack.useDeltaBaseOffset=false repack -adfq
git -C refdelta.git for-each-ref --format='%(refname) %(objectname)' refs/tags refs/heads > refdelta.refs
rm -f refdelta.git/packed-refs
while read -r name id; do
    mkdir -p "refdelta.git/$(dirname "$name")"
    echo "$id" > "refdelta.git/$name"
done < refdelta.refs
rm refdelta.refs
git -C refdelta.git symbolic-ref HEAD refs/heads/topic/nested
git clone -q --bare --no-local repo detached.git
git -C detached.git update-ref --no-deref HEAD "$(cat v1)"
echo "refs/heads/main $(cat head)" > repo.head
echo "refs/heads/main $(cat head)" > packed.git.head
echo "refs/heads/topic/nested $(git -C repo rev-parse topic/nested)" > refdelta.git.head
echo "HEAD $(cat v1)" > detached.git.head
git -C repo rev-list --objects HEAD | git -C repo pack-objects -q --stdout --delta-base-offset > ofs.pack
git -C repo rev-list --objects HEAD | git -C repo pack-objects -q --stdout > ref.pack
sh "$here/compare.sh" repo > expect
