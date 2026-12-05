#!/bin/bash
set -euo pipefail


case "${PLATFORM_NAME:-}" in
    iphoneos)
        EXPECTED_PLATFORM="ios"
        EXPECTED_VARIANT=""
        ;;
    iphonesimulator)
        EXPECTED_PLATFORM="ios"
        EXPECTED_VARIANT="simulator"
        ;;
    *)
        echo "[Embed llama] Skipping unsupported platform: ${PLATFORM_NAME:-unknown}"
        exit 0
        ;;
esac

if [[ -z "${BUILD_DIR:-}" ]]; then
    echo "error: [Embed llama] BUILD_DIR is not set."
    exit 1
fi

DERIVED_DATA_ROOT="$(cd "${BUILD_DIR}/../.." && pwd)"
ARTIFACTS_ROOT="${DERIVED_DATA_ROOT}/SourcePackages/artifacts"
if [[ ! -d "$ARTIFACTS_ROOT" ]]; then
    echo "error: [Embed llama] Swift Package artifacts directory was not found: $ARTIFACTS_ROOT"
    echo "Resolve the llama.swift package in Xcode, then build again."
    exit 1
fi

PLIST_BUDDY="/usr/libexec/PlistBuddy"
XCFRAMEWORK_PATH=""

while IFS= read -r candidate; do
    info_plist="${candidate}/Info.plist"
    [[ -f "$info_plist" ]] || continue
    index=0
    while "$PLIST_BUDDY" -c "Print :AvailableLibraries:${index}:LibraryPath" "$info_plist" >/dev/null 2>&1; do
        library_path="$("$PLIST_BUDDY" -c "Print :AvailableLibraries:${index}:LibraryPath" "$info_plist" 2>/dev/null || true)"
        if [[ "$library_path" == "llama.framework" ]]; then
            XCFRAMEWORK_PATH="$candidate"
            break 2
        fi
        index=$((index + 1))
    done
done < <(/usr/bin/find "$ARTIFACTS_ROOT" -type d -name '*.xcframework' -print)

if [[ -z "$XCFRAMEWORK_PATH" ]]; then
    echo "error: [Embed llama] Could not find an XCFramework containing llama.framework under: $ARTIFACTS_ROOT"
    exit 1
fi

INFO_PLIST="${XCFRAMEWORK_PATH}/Info.plist"
SELECTED_IDENTIFIER=""
FALLBACK_IDENTIFIER=""
INDEX=0

while "$PLIST_BUDDY" -c "Print :AvailableLibraries:${INDEX}:LibraryIdentifier" "$INFO_PLIST" >/dev/null 2>&1; do
    identifier="$("$PLIST_BUDDY" -c "Print :AvailableLibraries:${INDEX}:LibraryIdentifier" "$INFO_PLIST")"
    platform="$("$PLIST_BUDDY" -c "Print :AvailableLibraries:${INDEX}:SupportedPlatform" "$INFO_PLIST")"
    variant="$("$PLIST_BUDDY" -c "Print :AvailableLibraries:${INDEX}:SupportedPlatformVariant" "$INFO_PLIST" 2>/dev/null || true)"

    if [[ "$platform" == "$EXPECTED_PLATFORM" && "$variant" == "$EXPECTED_VARIANT" ]]; then
        if [[ -z "$FALLBACK_IDENTIFIER" ]]; then
            FALLBACK_IDENTIFIER="$identifier"
        fi

        if [[ -z "${CURRENT_ARCH:-}" || "${CURRENT_ARCH:-}" == "undefined_arch" ]]; then
            SELECTED_IDENTIFIER="$identifier"
            break
        fi

        supported_arches="$("$PLIST_BUDDY" -c "Print :AvailableLibraries:${INDEX}:SupportedArchitectures" "$INFO_PLIST" 2>/dev/null | sed '1d;$d' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        if printf '%s\n' "$supported_arches" | grep -Fxq "${CURRENT_ARCH}"; then
            SELECTED_IDENTIFIER="$identifier"
            break
        fi
    fi

    INDEX=$((INDEX + 1))
done

if [[ -z "$SELECTED_IDENTIFIER" ]]; then
    SELECTED_IDENTIFIER="$FALLBACK_IDENTIFIER"
fi

if [[ -z "$SELECTED_IDENTIFIER" ]]; then
    echo "error: [Embed llama] No XCFramework slice matches platform=${EXPECTED_PLATFORM}, variant=${EXPECTED_VARIANT:-device}, arch=${CURRENT_ARCH:-unknown}."
    exit 1
fi

SLICE_PATH="${XCFRAMEWORK_PATH}/${SELECTED_IDENTIFIER}"
FRAMEWORKS_DIR="${TARGET_BUILD_DIR}/${FRAMEWORKS_FOLDER_PATH}"
mkdir -p "$FRAMEWORKS_DIR"

EMBEDDED_COUNT=0
while IFS= read -r -d '' framework; do
    framework_name="$(basename "$framework")"
    destination="${FRAMEWORKS_DIR}/${framework_name}"

    rm -rf "$destination"
    /usr/bin/ditto "$framework" "$destination"

    if [[ "${CODE_SIGNING_ALLOWED:-NO}" == "YES" ]]; then
        signing_identity="${EXPANDED_CODE_SIGN_IDENTITY:--}"
        /usr/bin/codesign --force --sign "$signing_identity" "$destination"
    fi

    echo "[Embed llama] Embedded ${framework_name} from ${SELECTED_IDENTIFIER}"
    EMBEDDED_COUNT=$((EMBEDDED_COUNT + 1))
done < <(/usr/bin/find "$SLICE_PATH" -maxdepth 1 -type d -name '*.framework' -print0)

if [[ "$EMBEDDED_COUNT" -eq 0 ]]; then
    echo "error: [Embed llama] No frameworks found in XCFramework slice: $SLICE_PATH"
    exit 1
fi
