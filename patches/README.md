# Patches

Every patch here is the output of `git format-patch`, so it carries its
author, its commit message and the title of the upstream commit it stands in
for. The TODO that applies a patch names that title, and the patch is dropped
once a release contains it.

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

When nixpkgs moves to a newer revision and a patch stops applying, repeat
these steps on the new revision and resolve any conflicts there.

Name each file after the package and what the patch does, such as
`ladybird-sandbox.patch`, not the numbered name that `format-patch` gives it.
