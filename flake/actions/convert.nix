{ghaPins, ...}: let
  # Action pins not shared in infra-nixCfg's gha-pins.nix; pinned by commit SHA.
  setupJava = "actions/setup-java@cf277c60eb25467037889841efdb72551f06f6c3"; # v4.9.1
  setupAndroid = "android-actions/setup-android@be39fa834029ff78f1a44aa3bb0819b8fc2bd8fd"; # v4.0.4
  downloadArtifact = "actions/download-artifact@d3f86a106a0bac45b974a628896c90dbdf5c8093"; # v4.3.0
  ghRelease = "softprops/action-gh-release@3bb12739c298aeb8a4eeaf626c5b8d85266b0e65"; # v2.6.2
in {
  # Runs only by hand (workflow_dispatch), so only people with write access can
  # start it. Every input reaches a shell through `env:`, never through `${{ }}`
  # inside `run:`. Third-party actions are pinned by commit SHA.
  flake.actions-nix.workflows.".github/workflows/convert.yml" = {
    name = "Convert Morphe Patches to .nxb Bundle";

    on.workflow_dispatch.inputs = {
      patch_repo_url = {
        description = "GitHub URL to Morphe patch repo (e.g., https://github.com/hxreborn/morphe-patches)";
        required = true;
        type = "string";
      };
      patch_ref = {
        description = "Tag or commit of the patch repo to build from (e.g., v1.104.0)";
        required = true;
        type = "string";
      };
      app_name = {
        description = "Target app name (YouTube, YouTube Music, Reddit, Spotify, etc.)";
        required = true;
        type = "string";
        default = "YouTube Music";
      };
      package_name = {
        description = "Target app package name";
        required = true;
        type = "string";
        default = "com.google.android.apps.youtube.music";
      };
      patch_version = {
        description = "Release version (plain semver; defaults to the patch repo gradle.properties version)";
        required = false;
        type = "string";
      };
      target_versions = {
        description = "Comma-separated target app versions (newest first, experimental last)";
        required = false;
        type = "string";
        default = "";
      };
      app_icon_color = {
        description = "App icon color as 0xRRGGBB (optional)";
        required = false;
        type = "string";
        default = "";
      };
      create_release = {
        description = "Create GitHub Release with the bundle";
        required = false;
        type = "boolean";
        default = true;
      };
      apps = {
        description = "Optional. One bundle for every line: Name|package|version. Overrides the single app.";
        required = false;
        type = "string";
        default = "";
      };
    };

    permissions.contents = "read";

    env.JAVA_VERSION = "21";

    jobs = {
      validate = {
        name = "Validate Inputs";
        outputs = {
          app_name = "\${{ steps.validate.outputs.app_name }}";
          package_name = "\${{ steps.validate.outputs.package_name }}";
          patch_version = "\${{ steps.validate.outputs.patch_version }}";
          target_versions = "\${{ steps.validate.outputs.target_versions }}";
          app_icon_color = "\${{ steps.validate.outputs.app_icon_color }}";
          create_release = "\${{ steps.validate.outputs.create_release }}";
          timestamp = "\${{ steps.validate.outputs.timestamp }}";
          patch_repo_url = "\${{ steps.validate.outputs.patch_repo_url }}";
          patch_ref = "\${{ steps.validate.outputs.patch_ref }}";
        };
        steps = [
          {
            name = "Validate and normalize inputs";
            id = "validate";
            env = {
              APP_NAME = "\${{ inputs.app_name }}";
              PACKAGE_NAME = "\${{ inputs.package_name }}";
              PATCH_VERSION = "\${{ inputs.patch_version }}";
              TARGET_VERSIONS = "\${{ inputs.target_versions }}";
              APP_ICON_COLOR = "\${{ inputs.app_icon_color }}";
              CREATE_RELEASE = "\${{ inputs.create_release }}";
              PATCH_REPO_URL = "\${{ inputs.patch_repo_url }}";
              PATCH_REF = "\${{ inputs.patch_ref }}";
            };
            run = ''
              set -euo pipefail
              fail() { echo "::error::$1"; exit 1; }

              PATCH_REPO_URL="''${PATCH_REPO_URL%/}"
              PATCH_REPO_URL="''${PATCH_REPO_URL%.git}"
              [[ "$PATCH_REPO_URL" =~ ^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] \
                || fail "patch_repo_url must look like https://github.com/OWNER/REPO"
              [[ "$PATCH_REF" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ ]] || fail "patch_ref has unexpected characters"
              [[ "$PACKAGE_NAME" =~ ^[A-Za-z0-9_]+(\.[A-Za-z0-9_]+)+$ ]] || fail "package_name is not a package name"
              [[ -z "$PATCH_VERSION" || "$PATCH_VERSION" =~ ^[0-9]+(\.[0-9]+){1,3}$ ]] \
                || fail "patch_version must be a plain version like 1.2.3"
              [[ -z "$APP_ICON_COLOR" || "$APP_ICON_COLOR" =~ ^0x[0-9A-Fa-f]{6}$ ]] || fail "app_icon_color must be 0xRRGGBB"
              [[ -z "$TARGET_VERSIONS" || "$TARGET_VERSIONS" =~ ^[A-Za-z0-9.,_\ -]+$ ]] || fail "target_versions has unexpected characters"
              [[ "$APP_NAME" =~ ^[A-Za-z0-9\ ._()+-]*$ ]] || fail "app_name has unexpected characters"

              {
                echo "app_name=$APP_NAME"
                echo "package_name=$PACKAGE_NAME"
                echo "patch_version=$PATCH_VERSION"
                echo "target_versions=$TARGET_VERSIONS"
                echo "app_icon_color=$APP_ICON_COLOR"
                echo "create_release=$CREATE_RELEASE"
                echo "timestamp=$(date -u +%Y%m%d)"
                echo "patch_repo_url=$PATCH_REPO_URL"
                echo "patch_ref=$PATCH_REF"
              } >> "$GITHUB_OUTPUT"

              echo "Validated: $APP_NAME ($PACKAGE_NAME) from $PATCH_REPO_URL at $PATCH_REF"
            '';
          }
        ];
      };

      convert = {
        name = "Convert & Build Bundle";
        needs = ["validate"];
        timeout-minutes = 60;
        outputs = {
          app_name = "\${{ steps.resolve_version.outputs.app_name }}";
          patch_version = "\${{ steps.resolve_version.outputs.patch_version }}";
          bundle_name = "\${{ steps.resolve_version.outputs.bundle_name }}";
          patch_commit = "\${{ steps.clone.outputs.patch_commit }}";
        };
        steps = [
          {
            name = "Checkout this repo";
            uses = ghaPins.checkout;
            "with".persist-credentials = false;
          }
          {
            name = "Clone Morphe patch repository";
            id = "clone";
            env = {
              PATCH_REPO_URL = "\${{ needs.validate.outputs.patch_repo_url }}";
              PATCH_REF = "\${{ needs.validate.outputs.patch_ref }}";
            };
            run = ''
              set -euo pipefail
              git init -q morphe-patches
              git -C morphe-patches fetch -q --depth 1 "$PATCH_REPO_URL" "$PATCH_REF"
              git -C morphe-patches checkout -q FETCH_HEAD
              echo "patch_commit=$(git -C morphe-patches rev-parse HEAD)" >> "$GITHUB_OUTPUT"
              echo "PATCH_REPO_PATH=$PWD/morphe-patches" >> "$GITHUB_ENV"
            '';
          }
          {
            name = "Resolve patch version and bundle name";
            id = "resolve_version";
            env = {
              APP_NAME = "\${{ needs.validate.outputs.app_name }}";
              PACKAGE_NAME = "\${{ needs.validate.outputs.package_name }}";
              PATCH_VERSION = "\${{ needs.validate.outputs.patch_version }}";
              TIMESTAMP = "\${{ needs.validate.outputs.timestamp }}";
            };
            run = ''
              set -euo pipefail
              if [[ -z "$APP_NAME" ]]; then
                # Try extracting Compatibility(name = "...") from the file(s) referencing PACKAGE_NAME
                COMPAT_FILE=$(grep -rlF "\"$PACKAGE_NAME\"" morphe-patches/patches/src/main/kotlin 2>/dev/null | head -n1 || true)
                if [[ -n "$COMPAT_FILE" ]]; then
                  COMPAT_DIR=$(dirname "$COMPAT_FILE")
                  APP_NAME=$(grep -rnE 'name\s*=\s*"[^"]+"' "$COMPAT_DIR" 2>/dev/null | grep -i -E 'Compatibility|compatible' -A5 -B2 | grep -oE 'name\s*=\s*"[^"]+"' | head -n1 | sed 's/.*"\([^"]*\)".*/\1/' || true)
                  if [[ -z "$APP_NAME" ]]; then
                    APP_NAME=$(grep -oE 'name\s*=\s*"[^"]+"' "$COMPAT_FILE" 2>/dev/null | head -n1 | sed 's/.*"\([^"]*\)".*/\1/' || true)
                  fi
                fi
                if [[ -z "$APP_NAME" ]]; then
                  LEAF="''${PACKAGE_NAME##*.}"
                  APP_NAME="$(tr '[:lower:]' '[:upper:]' <<< "''${LEAF:0:1}")''${LEAF:1}"
                fi
              fi
              # APP_NAME may come from the patch repo: keep only safe characters.
              APP_NAME=$(printf '%s' "$APP_NAME" | tr -cd 'A-Za-z0-9 ._()+-' | head -c 64)
              SAFE_APP_NAME=$(echo "$APP_NAME" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g' | sed 's/--*/-/g' | sed 's/^-//;s/-$//')
              if [[ -z "$PATCH_VERSION" ]] && [[ -f morphe-patches/gradle.properties ]]; then
                PATCH_VERSION=$(grep -E '^version=' morphe-patches/gradle.properties | head -n1 | cut -d'=' -f2 | tr -d '\r' | xargs)
              fi
              PATCH_VERSION="''${PATCH_VERSION:-1.0.0}"
              [[ "$PATCH_VERSION" =~ ^[0-9]+(\.[0-9]+){1,3}$ ]] || { echo "::error::version '$PATCH_VERSION' is not a plain version"; exit 1; }
              BUNDLE_NAME="nexfusion-''${SAFE_APP_NAME}-''${PATCH_VERSION}-''${TIMESTAMP}"
              {
                echo "app_name=$APP_NAME"
                echo "patch_version=$PATCH_VERSION"
                echo "bundle_name=$BUNDLE_NAME"
              } >> "$GITHUB_OUTPUT"
              echo "Resolved app_name=$APP_NAME, patch_version=$PATCH_VERSION, bundle_name=$BUNDLE_NAME"
            '';
          }
          {
            name = "Set up JDK";
            uses = setupJava;
            "with" = {
              distribution = "temurin";
              java-version = "21";
              cache = "gradle";
            };
          }
          {
            name = "Set up Android SDK";
            uses = setupAndroid;
            "with".packages = "platforms;android-36 build-tools;36.0.0 platform-tools";
          }
          {
            name = "Build converter";
            run = "./gradlew :converter:installDist --no-daemon";
          }
          {
            name = "Run converter";
            id = "convert";
            env = {
              PATCH_REPO = "\${{ env.PATCH_REPO_PATH }}";
              APP_NAME = "\${{ steps.resolve_version.outputs.app_name }}";
              PACKAGE_NAME = "\${{ needs.validate.outputs.package_name }}";
              PATCH_VERSION = "\${{ steps.resolve_version.outputs.patch_version }}";
              TARGET_VERSIONS = "\${{ needs.validate.outputs.target_versions }}";
              APP_ICON_COLOR = "\${{ needs.validate.outputs.app_icon_color }}";
              BUNDLE_NAME = "\${{ steps.resolve_version.outputs.bundle_name }}";
              OUTPUT_DIR = "\${{ runner.temp }}/bundle-output";
              OPENAI_API_KEY = "\${{ secrets.OPENAI_API_KEY }}";
              OPENAI_API_KEYS = "\${{ secrets.OPENAI_API_KEYS }}";
              OPENAI_BASE_URL = "\${{ secrets.OPENAI_BASE_URL }}";
              OPENAI_MODEL = "\${{ secrets.OPENAI_MODEL }}";
              OPENAI_MODELS = "\${{ secrets.OPENAI_MODELS }}";
              NVIDIA_NIM_API_KEY = "\${{ secrets.NVIDIA_NIM_API_KEY }}";
              NVIDIA_NIM_API_KEYS = "\${{ secrets.NVIDIA_NIM_API_KEYS }}";
              CLOUDFLARE_API_TOKEN = "\${{ secrets.CLOUDFLARE_API_TOKEN }}";
              CLOUDFLARE_ACCOUNT_ID = "\${{ secrets.CLOUDFLARE_ACCOUNT_ID }}";
              OPENCODE_API_KEY = "\${{ secrets.OPENCODE_API_KEY }}";
              APPS = "\${{ inputs.apps }}";
            };
            run = ''
              mkdir -p "$OUTPUT_DIR"
              APPS_ARG=()
              if [[ -n "$APPS" ]]; then
                printf '%s\n' "$APPS" > "$OUTPUT_DIR/apps.txt"
                APPS_ARG=(--apps-file "$OUTPUT_DIR/apps.txt")
              fi
              set +e
              ./converter/build/install/converter/bin/converter \
                --input "$PATCH_REPO" \
                --output "$OUTPUT_DIR" \
                --app "$APP_NAME" \
                --package "$PACKAGE_NAME" \
                --version "$PATCH_VERSION" \
                ''${TARGET_VERSIONS:+--targets "$TARGET_VERSIONS"} \
                ''${APP_ICON_COLOR:+--icon-color "$APP_ICON_COLOR"} \
                --bundle-name "$BUNDLE_NAME" \
                "''${APPS_ARG[@]}" 2>&1 | tee "$OUTPUT_DIR/converter.log"
              EXIT_CODE=''${PIPESTATUS[0]}
              set -e
              exit "$EXIT_CODE"
            '';
          }
          {
            name = "Verify bundle";
            env.BUNDLE = "\${{ runner.temp }}/bundle-output/\${{ steps.resolve_version.outputs.bundle_name }}.nxb";
            run = ''
              if [[ ! -f "$BUNDLE" ]]; then
                echo "Bundle not found at $BUNDLE"
                ls -la "$(dirname "$BUNDLE")"
                exit 1
              fi
              echo "Bundle verified: $BUNDLE ($(( $(stat -c%s "$BUNDLE") / 1024 )) KB)"
            '';
          }
          {
            name = "Upload bundle artifact";
            uses = ghaPins.uploadArtifact;
            "with" = {
              name = "\${{ steps.resolve_version.outputs.bundle_name }}";
              path = ''
                ''${{ runner.temp }}/bundle-output/''${{ steps.resolve_version.outputs.bundle_name }}.nxb
                ''${{ runner.temp }}/bundle-output/conversion-report.md
              '';
              retention-days = 30;
            };
          }
        ];
      };

      release = {
        name = "Create Release";
        needs = ["validate" "convert"];
        "if" = "needs.validate.outputs.create_release == 'true'";
        permissions.contents = "write";
        steps = [
          {
            name = "Download bundle artifact";
            uses = downloadArtifact;
            "with" = {
              name = "\${{ needs.convert.outputs.bundle_name }}";
              path = "\${{ runner.temp }}/release";
            };
          }
          {
            name = "Name the asset, checksum it and write the release notes";
            id = "notes";
            env = {
              DIR = "\${{ runner.temp }}/release";
              VERSION = "\${{ needs.convert.outputs.patch_version }}";
              APP_NAME = "\${{ needs.convert.outputs.app_name }}";
              PATCH_REPO_URL = "\${{ needs.validate.outputs.patch_repo_url }}";
              PATCH_REF = "\${{ needs.validate.outputs.patch_ref }}";
              PATCH_COMMIT = "\${{ needs.convert.outputs.patch_commit }}";
              PACKAGE_NAME = "\${{ needs.validate.outputs.package_name }}";
              TIMESTAMP = "\${{ needs.validate.outputs.timestamp }}";
              TARGET_VERSIONS = "\${{ needs.validate.outputs.target_versions }}";
            };
            run = ''
              set -euo pipefail
              src=$(find "$DIR" -maxdepth 1 -name "*.nxb" | head -n1)
              asset="m1-''${VERSION}.nxb"
              mv "$src" "$DIR/$asset"
              (cd "$DIR" && sha256sum "$asset" > "$asset.sha256")
              sum=$(cut -d' ' -f1 "$DIR/$asset.sha256")
              {
                echo "<!-- compat-series: 3.6 -->"
                echo "## NexFusion Bundle: $APP_NAME"
                echo
                echo "**Converted from:** $PATCH_REPO_URL at \`$PATCH_REF\` (\`$PATCH_COMMIT\`)"
                echo
                echo "**Version:** $VERSION"
                echo "**Target app:** $PACKAGE_NAME"
                echo "**Built:** $TIMESTAMP"
                echo "**SHA-256 of \`$asset\`:** \`$sum\`"
                echo
                [[ -f "$DIR/conversion-report.md" ]] && cat "$DIR/conversion-report.md"
                echo
                echo "### Installation"
                echo "Add \`''${GITHUB_REPOSITORY}\` as a source in NexFusion, or import \`$asset\` under Bundles."
                echo
                echo "### Supported Target Versions"
                echo "''${TARGET_VERSIONS:-Auto-detected from the Morphe repo}"
              } > "$DIR/notes.md"
              rm -f "$DIR/conversion-report.md"
            '';
          }
          {
            name = "Create GitHub Release";
            uses = ghRelease;
            "with" = {
              tag_name = "\${{ needs.convert.outputs.patch_version }}";
              name = "\${{ needs.convert.outputs.patch_version }}";
              body_path = "\${{ runner.temp }}/release/notes.md";
              files = ''
                ''${{ runner.temp }}/release/*.nxb
                ''${{ runner.temp }}/release/*.nxb.sha256
              '';
              draft = false;
              prerelease = false;
            };
          }
        ];
      };
    };
  };
}
