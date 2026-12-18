# Maintainer release checklist

1. Match the short version in Info.plist, the changelog and both README files. Increment the bundle build number.
2. Run the tests in [CONTRIBUTING.md](../CONTRIBUTING.md). Check a fresh build of the tagged sources. Verify the app on a second Mac, including keyboard navigation, VoiceOver, Finder Services and physical external drives.
3. Run `./Scripts/release.sh` for a local universal archive in `dist/<version>/`. This stays on your Mac and is signed ad hoc. Do not label it as notarized.
4. For a public build, use a Developer ID Application identity and an existing notarytool Keychain profile. Set DEVELOPER_ID to the full identity name and NOTARY_PROFILE to the profile name. Run `./Scripts/release.sh --notarize` only when authorized to submit the built app to Apple. This mode signs with hardened runtime, submits, staples, validates and assesses the app before packaging. See [Apple’s notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).
5. Verify the final ZIP and SHA-256 file. Test a genuine browser download on a separate Mac. Confirm the application starts and that the Finder service is visible. Publish the release from the matching Git tag after checking the release notes and licensing. No repository push or GitHub publication is performed by these scripts.
