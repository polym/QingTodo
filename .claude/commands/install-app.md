---
description: Push the current branch, then build and install it on the iPhones attached to another Mac
argument-hint: <host> <dir>
---

Run `scripts/remote-install.sh $ARGUMENTS` from the repo root and report the result.

- If the script warns about uncommitted changes, tell the user those changes were not installed.
- If the build fails with `errSecInternalComponent`, the login keychain on the remote Mac is locked over SSH. Tell the user to run `security unlock-keychain ~/Library/Keychains/login.keychain-db` on that Mac (or log in on it once), then retry.
- If install fails because `DEVICE_IDS` is not set, tell the user to create `.env` from `.env.example` in the remote checkout.
- If install fails on some devices, name which ones failed and which succeeded. A common cause is a phone that is not connected or not paired with that Mac.
- Do not try to fix build errors on the remote Mac yourself; show the relevant error lines.
