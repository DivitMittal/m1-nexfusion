______________________________________________________________________

## description: Project knowledge for morphe-nexfusion applyTo: "\*\*"

# Project Knowledge

## What This Repo Is

morphe-nexfusion converts Morphe patch repositories (currently
hxreborn/morphe-patches) into NexFusion `.nxb` bundles and publishes them as
GitHub Releases. The bundles cover the Morphe-patched apps on the M1 Android
device managed in DivitMittal/infra-nixCfg (`hosts/android/M1/morphe.nix`).
It started as a copy of a092devs/morphe-to-nexfusion.

## Layout

- `converter/` is the Kotlin (JVM 17) converter: `parser/` reads Morphe
  patches, `converter/` maps them to the NexFusion DSL (`AiPorter.kt` ports
  complex patches through an OpenAI-compatible API), `generator/` writes the
  bundle sources and `builder/` packs the `.nxb`.
- `.github/workflows/convert.yml` runs the whole pipeline on workflow_dispatch
  only, from a pinned `patch_ref`. Inputs reach shell steps through `env:`
  only, and actions are pinned by commit SHA; keep it so.
- Releases are tagged with the plain bundle version and carry `m1-<version>.nxb`
  plus its `.sha256`, so NexFusion can use this repo as a patch source.
- `flake.nix` uses flake-parts and import-tree; flake modules live under
  `flake/`. All GitHub workflows (`convert.yml`, `flake-check.yml`,
  `flake-lock-update.yml`) are generated from `flake/actions/` by actions.nix;
  don't edit them by hand.

## Common Commands

```bash
nix develop
nix fmt
nix flake check
./gradlew :converter:installDist
```

Run `./gradlew :converter:installDist` after Kotlin changes and `nix flake check`
after Nix changes.
