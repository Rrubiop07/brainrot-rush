# Working and recovering safely

## Before a large change

Save a version of the current place and commit it. Describe the intended change to the other builder. Agree who owns any shared scripts being edited.

## Before publishing

Test spawning in the lobby, both map boards, the first three waves, enemy attacks, the SMG, reloading, and returning to the lobby. Check Studio Output for new errors.

## Recover an older game version

1. Keep a separate copy of the current Studio place first.
2. Choose the desired Git commit and recover its `places/BrainrotRush.rbxlx` into a separate folder.
3. Open that file in Studio and inspect it before replacing or publishing the shared game.
4. For a small script regression, compare the extracted scripts and copy back only the intended change.

Never overwrite the shared place just to inspect a backup. Keep the repository private unless Ronaldo decides otherwise. Do not commit passwords, API keys, cookies, or player data.

