# Maintainer release checklist

1. Match the short version in Info.plist, the changelog and both README files. Increment the bundle build number.
2. Run the tests in [CONTRIBUTING.md](../CONTRIBUTING.md). Check a fresh build of the tagged sources. Verify the app on a second Mac, including keyboard navigation, VoiceOver, Finder Services and physical external drives.
3. Run `./Scripts/release.sh` for a local universal archive in `dist/<version>/`. This stays on your Mac and is signed ad hoc. Do not label it as notarized.
4. For a public build, use a Developer ID Application identity and an existing notarytool Keychain profile. Set DEVELOPER_ID to the full identity name and NOTARY_PROFILE to the profile name. Run `./Scripts/release.sh --notarize` only when authorized to submit the built app to Apple. This mode signs with hardened runtime, submits, staples, validates and assesses the app before packaging. See [Apple’s notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).
5. Verify the final ZIP and SHA-256 file. Test a genuine browser download on a separate Mac using the first-launch checklist below. Confirm the application starts and that the Finder service is visible. Publish the release from the matching Git tag after checking the release notes and licensing. No repository push or GitHub publication is performed by these scripts.

## First-launch checks on another Mac

- Move the app to Applications and start it from Finder. Choose **Continue**. Check that the ordinary per-folder flow works and that reopening the app does not show the setup again.
- Choose **Pathbar → Folder Access…**. Check the displayed path, select **Set Up Full Disk Access…** and confirm that Finder highlights that copy and System Settings opens. Leave permissions unchanged unless the tester specifically opts in.
- For an opt-in test, use a test account with synthetic files. Confirm the permission in macOS, relaunch if required, and open Desktop, Documents and Downloads. Revoke the grant after testing and confirm the restricted behavior again.
- Verify the Finder Services menu in a second language. Check the dialog at increased contrast with VoiceOver. Try copying, cancelling and undoing a disposable transfer on an external drive.
- Record hardware, macOS version, app version and build, signing method and results. Keep personal paths out of public reports.
