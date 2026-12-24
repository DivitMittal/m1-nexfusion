<h1 align='center'>morphe-nexfusion</h1>
<div align='center'>
  <p>One NexFusion source. <a href="https://github.com/hxreborn/morphe-patches">hxreborn/morphe-patches</a> is converted into a single <code>.nxb</code> and published the way <a href="https://github.com/a092devs/NexFusion-Extras">NexFusion Extras</a> publishes, so the manager can see a newer release.</p>
  <a href='https://github.com/DivitMittal/morphe-nexfusion/blob/main/LICENSE'>
    <img src='https://img.shields.io/static/v1.svg?style=for-the-badge&label=License&message=GPL-3.0&logo=unlicense'/>
  </a>
</div>

______________________________________________________________________

<div align='center'>
  <a href="https://github.com/DivitMittal/morphe-nexfusion/actions/workflows/convert.yml">
    <img src="https://github.com/DivitMittal/morphe-nexfusion/actions/workflows/convert.yml/badge.svg" alt="convert"/>
  </a>
  <a href="https://github.com/DivitMittal/morphe-nexfusion/actions/workflows/flake-check.yml">
    <img src="https://github.com/DivitMittal/morphe-nexfusion/actions/workflows/flake-check.yml/badge.svg" alt="nix-flake-check"/>
  </a>
</div>

______________________________________________________________________

Add `DivitMittal/morphe-nexfusion` as a source in NexFusion. The manager compares the latest release tag with the installed bundle's `versionName`. A tag is only an update when it is a plain version newer than that `versionName`. `compat-series` in the notes is checked against the manager's own `major.minor` (5.1 on the current app), not the bundle series, so a `3.6` marker makes the release invisible and an older dashed tag gets picked instead.

The bundle id stays `io.github.a092devs.nexfusion.bundle.m1`. The release tag, the asset (`m1-<version>.nxb`), and `versionName` are the same version. `versionCode` is that version's digits. Several Morphe targets go into that one bundle; the workflow input is `Name|package|version` per line. The same release also carries `spotify-<version>.nxb`, converted from [spicetify/morphe-patches](https://github.com/spicetify/morphe-patches) for Spotify 9.2.4.2644.

Started from [a092devs/morphe-to-nexfusion](https://github.com/a092devs/morphe-to-nexfusion). The converter and the optional OpenAI-compatible porter are still that tool. This repo changes how the result is versioned and released, and runs only by hand: `convert.yml` takes a `patch_ref` (tag or commit of the patch repo) and publishes `m1-<version>.nxb` with an `m1-<version>.nxb.sha256` beside it.

## Development

```bash
nix develop
nix fmt
nix flake check
./gradlew :converter:installDist
```

## License

GPL-3.0-or-later: see [LICENSE](LICENSE), and [NOTICE](NOTICE) for the upstream copyright and the projects this includes code from.
