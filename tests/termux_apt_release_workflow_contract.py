#!/usr/bin/env python3
"""Contract tests for owner-gated v3.6.0 stable APT publication."""
from pathlib import Path

workflow = Path(".github/workflows/termux-apt-release.yml").read_text()
assert "publish-stable" in workflow
assert "withdraw-v2" not in workflow and "withdraw_v2" not in workflow
assert "      confirm_stable_release:\n        description:" in workflow
assert "        type: boolean\n        default: false" in workflow
assert "inputs.confirm_stable_release == true" in workflow
assert "github.actor == 'soobujmiah'" in workflow
# A re-run keeps github.actor as the original owner; the re-runner is the
# triggering actor, so both build and deploy gates must check it.
assert workflow.count("github.triggering_actor == 'soobujmiah'") == 2
assert 'test "${GITHUB_TRIGGERING_ACTOR}" = soobujmiah' in workflow
assert "github.ref == 'refs/tags/v3.6.0'" in workflow
assert "github.ref == 'refs/heads/main'" in workflow
assert "test \"$version\" = 3.6.0" in workflow
assert 'ternux_${version}_all.deb' in workflow
assert 'test "$(dpkg-deb --field "$deb" Version)" = "$version"' in workflow
assert "printf 'package_version=%s\\n' \"$version\"" in workflow
assert "preserve-pages-apt.sh dist rc" in workflow
assert "test ! -L dist/apt" in workflow
assert "rm -rf -- dist/apt" in workflow
assert "install -d dist/apt" in workflow
assert "cp -a artifacts/ternux-apt/repository/. dist/apt/" in workflow
assert "test -s dist/apt/dists/stable/InRelease" in workflow
assert "test -s dist/apt/ternux-archive-key.asc" in workflow
assert "inputs.mode == 'publish-stable'" in workflow
assert "needs: [build]" in workflow
assert "environment: apt-release" in workflow
assert "name: github-pages" in workflow
assert "pages: write" in workflow
assert "workflow_dispatch:" in workflow
assert "publish-stable" not in Path(".github/workflows/termux-apt-package.yml").read_text()
print("Termux APT v3.6.0 workflow contract passed")
