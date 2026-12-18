# Contributing to morphe-to-nexfusion

## Development Setup

```bash
# Clone and build
git clone https://github.com/a092devs/morphe-to-nexfusion
cd morphe-to-nexfusion
./gradlew :converter:installDist
```

## Architecture

### Converter Pipeline

```
MorphePatch (Kotlin DSL) 
    │
    ▼
MorpheParser.parseDirectory()
    │
    ▼
List<MorphePatch> (structured data)
    │
    ▼
NexFusionGenerator.convert()
    │
    ▼
List<NexFusionPatch> (NexFusion DSL code strings)
    │
    ▼
BundleBuilder.build()
    │
    ▼
Gradle project → .nxb APK
```

### Key Components

| Component | Purpose |
|-----------|---------|
| `MorpheParser` | Extracts patch metadata from Morphe Kotlin files |
| `NexFusionGenerator` | Transforms Morphe DSL → NexFusion DSL |
| `BundleBuilder` | Generates Gradle project & builds APK |

## Adding Support for New Apps

1. **Add app config** in `ConversionConfig` (app name, package, icon color)
2. **Map Morphe extensions** in `NexFusionGenerator.importMappings`
3. **Map dependencies** in `NexFusionGenerator.mapDependency()`
4. **Add fingerprint mappings** for app-specific hooks

## Patch Conversion Guidelines

### Morphe → NexFusion DSL Mapping

| Morphe | NexFusion |
|--------|-----------|
| `patch(name, description) { ... }` | `patch(name, description, use) { ... }` |
| `dependsOn(patch1, patch2)` | `dependsOn(Patch1, Patch2)` |
| `SwitchPreference("key")` | `SwitchPreference("key")` (same) |
| `Fingerprint.method.apply { ... }` | `Fingerprint.hookMethod { ... }` |
| `instructionMatches[index]` | `instructionMatches[index]` (same) |
| `methodCall(name)` | `hookMethod { before { ... } }` |
| `replaceInstruction` | `hookMethod { replace { ... } }` |

### Extension Class Mapping

Morphe uses extension classes like `app.morphe.extension.music.patches.HideAdsPatch`.
NexFusion uses the same classes but accessed via the bundle's classloader.

```kotlin
// Morphe
invoke-static { }, $EXTENSION_CLASS->hideGetPremiumLabel()Z

// NexFusion (uses actual class reference)
HideAdsPatch.hideGetPremiumLabel()
```

## Testing

```bash
# Run converter tests
./gradlew :converter:test

# Test conversion locally
./converter/build/install/converter/bin/converter \
  --input ../Nexfusion-Patches/morphe-patches \
  --output ./test-output \
  --app "YouTube Music" \
  --package com.google.android.apps.youtube.music \
  --version 5.1.67
```

## Release Process

1. Update version in `converter/build.gradle.kts`
2. Tag release: `git tag v1.0.0 && git push origin v1.0.0`
3. GitHub Actions builds and publishes automatically

## Troubleshooting

### Gradle Build Fails
- Ensure Android SDK is installed (API 34)
- Check `local.properties` has `sdk.dir`
- Increase JVM heap: `GRADLE_OPTS="-Xmx4g"`

### Patch Not Converting
- Check parser regex patterns in `MorpheParser.kt`
- Verify Morphe patch uses supported DSL patterns
- Add missing import/class mappings in `NexFusionGenerator.kt`

### Bundle Not Loading in NexFusion
- Verify `nexfusionBundle.entry` matches generated `BundleEntry` class
- Check `resourcePackageId` doesn't conflict (0x4e is NexFusion default)
- Ensure `compatibilitySeries` matches target NexFusion version