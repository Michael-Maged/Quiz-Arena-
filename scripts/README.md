# Android automated test run

Run the Part 5 test package from the repository root in PowerShell or Command Prompt:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run_tests.ps1
```

## Requirements

- Flutter and Dart installed and available on `PATH`.
- Android SDK platform-tools installed, with `adb` available on `PATH`.
- One authorized Android phone or running emulator connected. If more than one device is
  connected, the script stops rather than selecting one unexpectedly.
- Firebase configuration and credentials are only needed for checks that use live Firebase;
  unit and widget tests use their configured fakes/mocks.

The script does not prompt for input. It restores dependencies, builds the debug APK with
`ENV=dev`, installs it on the connected device, runs unit and widget tests, runs available
integration tests, and captures that device's logcat. If dependencies or the APK build fail,
the script records the failure and continues with independent checks where possible.

This checkout currently has no `integration_test/*_test.dart` files. The integration-test step
is therefore reported as skipped; the script will run those tests automatically once such
files are added.

## Logs and results

Each run creates:

- `logs\test_run_<date>_<time>.log` — commands, output, step results and a final summary.
- `logs\logcat_<date>_<time>.txt` — logcat output from the selected Android device.

The summary counts passed, failed and skipped **checks/steps**. Review the expanded Flutter test
output in the main log for individual test results. Any failed check makes the script exit with
code `1`; an all-successful run exits with code `0`. A skipped integration-test step is called
out separately and is not treated as a failure.
