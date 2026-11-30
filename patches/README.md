# Patches

These are local patches, not copies of upstream commits. Every patch here
is the output of `git format-patch`, so it carries its author and its commit
message. The TODO that applies a patch names the change upstream would have
to make, and the patch is dropped once nixpkgs builds a revision that makes
it.

The commit message is the one place that says why a patch is needed. The
comment that applies the patch says only when to drop it.

Generate a patch against the revision that nixpkgs builds, not against
upstream's main branch. A commit from main often fails to apply to that
older revision. For example:

```bash
rev=$(nix eval --raw .#nixosConfigurations.laptop.pkgs.unstable.ladybird.src.rev)
git -C ~/src/ladybird worktree add --detach /tmp/ladybird-$rev "$rev"
cd /tmp/ladybird-$rev
git cherry-pick <commit>
git format-patch -1 --zero-commit --no-signature -o ~/nixos/patches
```

When nixpkgs moves to a newer revision and a patch stops applying, check
out the new revision as above and try `git am -3` on the old patch first.
The index lines in a patch name the file versions it was made against, so
`git am -3` can merge it three ways where `patch` refuses it. That needs
those versions in the repository, so use a clone of upstream, not an
unpacked tarball. If it still conflicts, resolve the conflicts, run
`git am --continue` and export the patch again.

Name each file after the package and what the patch does, such as
`ladybird-sandbox.patch`, not the numbered name that `format-patch` gives it.

Once upstream makes that change but nixpkgs doesn't build a revision with
it yet, fetch the upstream commit with `fetchpatch` instead of keeping a
local patch, as `flake.nix` does for its nixpkgs patch. Keep the local patch
only if the upstream commit doesn't apply to the revision that nixpkgs
builds.
