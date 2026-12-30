---
name: expo-cloud-mac-builds
description: Environment-level failures when building or running an Expo + EAS app, especially on a rented/cloud Mac over SSH (Metro unreachable, Apple login or PREPARE_CREDENTIALS failures, brew missing) and in EAS builds generally (env vars missing or failing validation, Sentry upload phase, offline builds without Metro). Use when one of these looks like an app bug or a bad password.
---

# Expo on a cloud Mac, and EAS builds

These failures look like app bugs or wrong credentials but come from the host, the session type, or how eas-cli reads the project.

## Cloud Mac

**Simulator can't reach Metro** ("Could not connect to development server", bundle URL on a LAN IP). The Mac is behind NAT and Expo advertises its unreachable LAN IP. Start with:

```bash
REACT_NATIVE_PACKAGER_HOSTNAME=127.0.0.1 npx expo start
```

Not `--localhost`: on macOS it binds IPv6 `[::1]` only, and the React Native client connects over IPv4. Put the variable in the Mac's shell profile or the start script so every start inherits it. It serves only a simulator on the same Mac; a physical device needs `--tunnel` or a reachable host.

**Apple says "wrong password" but it is right.** Apple blocks datacenter IP ranges and reports it as a password failure, so retyping never helps. Do every step that authenticates to Apple (Apple ID login, `eas credentials`, creating or fetching certs and profiles) from a machine on a home IP. The build on the Mac then uses the credentials stored in EAS and does not log in to Apple again.

**Cert import, `security`, or `eas build --local` fails over SSH, often at `PREPARE_CREDENTIALS`.** An SSH login has no unlocked login keychain and no Security Server session. Run these from a Terminal inside the Mac's desktop (AnyDesk, VNC, Screen Sharing). SSH is fine for editing, `expo start` and logs. This is independent of the IP block; you can hit both.

**`brew`, `node`, `bun` or `watchman` not found in a Termius/SSH shell.** The installer only affects its own shell. Persist it with `echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile`. Unattended installs need `NONINTERACTIVE=1` on the installer, or it hangs on a keypress.

## EAS builds

**Env validation (Zod, t3-env) throws while eas-cli reads `app.config.ts`** (`expo config --json exited with non-zero code: 1`). eas-cli evaluates the config without loading `.env*`, by two paths that identify themselves differently: a spawned `expo config` has `EXPO_NO_DOTENV` set; an in-process `@expo/config` read does not, and only `process.argv` gives it away. Checking the variable alone fixes `eas build` and still throws on `eas init`, so join the signals with OR, never AND:

```ts
const underEasCli =
  !!process.env.EXPO_NO_DOTENV ||
  (process.argv[1] ?? "")
    .split(/[\\/]/)
    .some((seg) => seg === "eas" || seg === "eas-cli");
```

When true, `console.warn` the issues instead of throwing; keep throwing everywhere else so a genuinely missing var fails loudly. Match whole path segments: `.includes("eas")` also matches `/Users/x/leasehold/`.

**A var from `.env.local` is undefined in the build.** EAS copies the project respecting `.gitignore`, so ignored env files never arrive. Keep the file ignored and push the vars to each EAS environment (`development`, `preview`, `production`) that a build profile uses:

```bash
eas env:push --environment production --path .env.local
eas env:create --environment production --name FOO --value "bar"
```

An empty `KEY=` line fails the push: remove it or give it a placeholder. Values are baked in at build time, so rebuild after a change.

**The Xcode build dies in the `@sentry/react-native` upload phase** (`react-native-xcode.sh` wrapper, auth/org error). Without a Sentry org and token the upload step fails the whole build. Until a real Sentry project exists, set `"env": { "SENTRY_DISABLE_AUTO_UPLOAD": "true" }` in every `eas.json` profile, including new ones; one profile without it fails as soon as it reaches that phase.

**A debug-like build that runs without Metro.**
- Android: with product flavors and the default `debuggableVariants`, the debug APK silently embeds the JS bundle and already runs offline. To make a flavored debug variant use Metro, list it in `debuggableVariants`.
- iOS: use an EAS profile that omits `developmentClient`. Omitting it gives a Release build with the bundle embedded; `developmentClient: true` is what makes a build expect Metro. There is no "embed" flag to add. Check `eas.json` for an existing `dev-standalone` profile before creating one:

```json
"dev-standalone": {
  "distribution": "internal",
  "channel": "development",
  "environment": "development",
  "env": { "APP_VARIANT": "dev", "SENTRY_DISABLE_AUTO_UPLOAD": "true" }
}
```
