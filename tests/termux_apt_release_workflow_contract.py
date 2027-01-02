#!/usr/bin/env python3
"""Contract tests for signed APT publication across stable, RC, and dev channels."""
from pathlib import Path

workflow = Path(".github/workflows/termux-apt-release.yml").read_text()
deploy = Path(".github/workflows/deploy.yml").read_text()
assert "publish-dev" in workflow
assert "publish-rc" in workflow
assert "publish-stable" in workflow
assert "verify-signing" in workflow
assert "withdraw-v2" not in workflow and "withdraw_v2" not in workflow
# Publication follows the current version; no release version stays frozen.
assert "3.6.0" not in workflow
# Development builds publish automatically from payload-changing main pushes.
assert "branches:\n      - main" in workflow
assert "github.event_name == 'push'" in workflow
assert "mode=publish-dev" in workflow
assert "package_name=ternux-dev" in workflow
assert "channel_dir=apt-dev" in workflow
assert 'version="${base_version}+git.${GITHUB_SHA:0:7}"' in workflow
# Stable stays owner-gated and tied to the current version's tag.
assert "      confirm_stable_release:\n        description:" in workflow
assert "        type: boolean\n        default: false" in workflow
assert "inputs.confirm_stable_release == true" in workflow
assert "github.actor == 'soobujmiah'" in workflow
# A re-run keeps github.actor as the original owner; the re-runner is the
# triggering actor, so both build and deploy gates must check it.
assert workflow.count("github.triggering_actor == 'soobujmiah'") >= 1
assert 'test "${GITHUB_TRIGGERING_ACTOR}" = soobujmiah' in workflow
assert "startsWith(github.ref, 'refs/tags/v')" in workflow
assert 'test "${GITHUB_REF_NAME}" = "v${base_version}"' in workflow
assert 'bash packaging/termux/build.sh --package "$PACKAGE_NAME" --version "$PACKAGE_VERSION"' in workflow
assert 'bash packaging/termux/build-repository.sh --package "$PACKAGE_NAME" --version "$PACKAGE_VERSION" --sign' in workflow
assert 'test "$(dpkg-deb --field "$deb" Package)" = "$PACKAGE_NAME"' in workflow
assert 'test "$(dpkg-deb --field "$deb" Version)" = "$PACKAGE_VERSION"' in workflow
assert 'test "$(dpkg-deb --field "$deb" Conflicts)" = "ternux (>= 0)"' in workflow
assert 'rm -rf -- "dist/$CHANNEL_DIR"' in workflow
assert 'cp -a artifacts/ternux-apt/repository/. "dist/$CHANNEL_DIR/"' in workflow
assert 'test -s "dist/$CHANNEL_DIR/dists/stable/InRelease"' in workflow
assert 'test -s "dist/$CHANNEL_DIR/ternux-archive-key.asc"' in workflow
assert 'test -x "dist/$CHANNEL_DIR/bootstrap.sh"' in workflow
assert "needs.build.outputs.publish == '1'" in workflow
assert "environment: apt-release" in workflow
assert "name: github-pages" in workflow
assert "pages: write" in workflow
assert "workflow_dispatch:" in workflow
# The website deploy must preserve the dev channel as well, or the next
# documentation-only push would silently unpublished it.
assert "bash packaging/termux/preserve-pages-apt.sh dist dev" in deploy
assert "bash packaging/termux/preserve-pages-apt.sh dist stable" in deploy
assert "bash packaging/termux/preserve-pages-apt.sh dist rc" in deploy
assert "publish-stable" not in Path(".github/workflows/termux-apt-package.yml").read_text()
print("Termux APT channel workflow contract passed")
