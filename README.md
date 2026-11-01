# Brainrot Rush

Roblox game backups and readable script history for Ronaldo and collaborators.

## What is saved here

- `places/BrainrotRush.rbxl`: the full Studio place recovery snapshot.
- `src/`: optional script review copies, when an XML export is available.
- `docs/script-manifest.json`: generated locations and classes for optional extracted scripts.
- `tools/extract_scripts.py`: extracts scripts from an optional Studio XML (.rbxlx) export.

The place file is the recovery copy. The scripts are for comparison and review; editing these files does **not** automatically update Roblox Studio. Roblox-hosted images, meshes, sounds, saved player data, and permissions are separate from the place backup.

## Save a version

1. In the shared Studio editor, stop the playtest and save the game to Roblox.
2. Choose **File → Download a Copy**. Save as `places/BrainrotRush.rbxl` in this folder.
3. If you also exported XML, run `python3 tools/extract_scripts.py path/to/your-export.rbxlx` to refresh readable scripts.
4. Review the changed files and commit them with a short description of what changed.
5. Push the commit to GitHub.

GitHub tracks exported versions. It does not automatically capture live Studio edits.

## Work together

Use Studio collaboration for building the same map together. Before changing a shared script, agree who is editing it. Save a backup before large changes, then test before publishing.

For code work in GitHub, use a separate branch for each change and a pull request for review. Avoid independently editing the full place snapshot on two branches: geometry changes in a place file can be difficult to merge safely.

See [COLLABORATING.md](docs/COLLABORATING.md) for recovery steps.

