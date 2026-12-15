# Releases

Every version of Dungeonbound is kept here as a complete, playable Godot
project archive, so an older version can still be opened after the game has
moved on. The newest version is always the project in the repository root.

| Version | Date | Source commit | Archive | Notes |
|---|---|---|---|---|
| 2.0.0 | 2026-12-15 | `49f2a01` | [Dungeonbound-2.0.0-source.zip](v2.0.0/Dungeonbound-2.0.0-source.zip) | [Release notes](v2.0.0/RELEASE_NOTES.md) |
| 1.0.0 | 2026-12-14 | `07a0812` | [Dungeonbound-1.0.0-source.zip](v1.0.0/Dungeonbound-1.0.0-source.zip) | [Release notes](v1.0.0/RELEASE_NOTES.md) |

To play an archived version: unzip it and open the `project.godot` inside it
with Godot 4.5.1. This folder has a `.gdignore`, so Godot does not import the
archives into the current project.

What changed between versions is listed in [CHANGELOG.md](../CHANGELOG.md).

## Git tags and GitHub releases

The build environment was not allowed to push tags or create GitHub releases,
so the tags exist only as the commits above. To publish them from a clone that
can push:

```bash
git tag -a v1.0.0 07a0812 -m "Dungeonbound 1.0.0"
git tag -a v2.0.0 49f2a01 -m "Dungeonbound 2.0.0"
git push origin v1.0.0 v2.0.0
```

A GitHub release can then be made from each tag (Releases → Draft a new
release), with the matching zip and release notes from this folder attached.
