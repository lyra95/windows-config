# AGENTS.md

Personal Windows dotfiles. No build, test suite, or CI. Preserve nearby Korean comment and commit-message style. Keep files UTF-8 without BOM.

## Configuration

Use native DSC 3.4.0-preview.5 with `dsc config` from the repository root. The only exception is `bootstrap/winget.yaml`, which uses WinGet Configuration 0.2 to install PowerShell 7, DSC and OpenDsc.Resources. Install the Visual C++ x64 runtime first on fresh machines. See `readme.md` for the file map, prerequisites and commands.

- Run `bootstrap/system.yaml` elevated for the runtime and Developer Mode. Use `personal.yaml` or `work.yaml` from the intended user's normal shell. Never elevate the entire user configuration. Package installers may request UAC.
- Both user entry points load bootstrap before the common user environment. Pass the entry point profile (personal or work) to `lyra95/Apps` and `lyra95/Git`. Keep app selection and Git identity mapping inside the respective resources. Use `default.yaml` for ordinary features and `default.dsc.configResource.yaml` for configuration resources. Make discovers resource directories under `features/*` and `resources/*` for `DSC_RESOURCE_PATH`. For direct DSC commands follow `readme.md`. Configuration resources resolve relative paths from their own directory. Bootstrap and profile scripts use the repository root.
- Keep optional configurations separate. Use `directives.securityContext` on the document to require elevated or restricted execution. This does not trigger UAC. Standalone optional documents resolve assets from their own directory.
- Keep WSL and Hyper-V independent. Reboot manually before verification. Hyper-V requires firmware virtualization and a supported Windows edition. Do not create VMs or change the Podman provider.
- Use `dsc config test -f .\personal.yaml` or the matching entry point to verify. Check nested `inDesiredState` as well as `hadErrors`. Do not run `set` just to validate edits.

## Hyper-V troubleshooting

On Windows build 26300.9711, both the CLI and elevated module path stalled while DISM logged `DismHostManager` COM activation error `0x80040154`. This is different from the WSL CLI parsing error above. Do not repeatedly start concurrent applies. If this occurs, stop the stalled attempt and try native DISM from an elevated shell, without automatic reboot:

```powershell
dism.exe /Online /Enable-Feature /FeatureName:Microsoft-Hyper-V-All /All /NoRestart
dism.exe /Online /Get-Features /Format:Table /English
```

Check all seven `Microsoft-Hyper-V*` features for `Enabled` or `Enable Pending`. Exit code `3010` means success with a reboot required. Native DISM verification is separate from a successful YAML apply/test; do not report DSC verification as passed if its COM path still fails.

On this build, native DISM succeeded from elevated Windows PowerShell (`C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe`): exit `3010`, all seven features `Enabled`. If launching elevation through the Store `pwsh.exe` app execution alias does not show a usable UAC prompt, use the explicit Windows PowerShell executable path.

## Game setup

Run `features/games/default.yaml` as the normal user. Only `features/games/locale.yaml` needs elevation. Keep `-ErrorAction Stop` on `Set-WinSystemLocale` and verify after reboot with `dsc config test -f .\features\games\locale.yaml`.

## Editing conventions

- Keep `~/.gitconfig` a local regular file. Use one ordered `lyra95.Git/GitConfigSet` value array for the `~/.common.gitconfig` and the selected profile (`~/.home.gitconfig` or `~/.work.gitconfig`) includes. Keep host-specific credential providers out of the repository.

- Follow [General Coding Style](docs/coding-style/general.md) for all code changes, including PowerShell embedded in DSC YAML.
- Use `Microsoft.WinGet/Package`, `Microsoft.Windows/Registry`, `Microsoft.Windows/OptionalFeatureList` and `Microsoft.DSC/Include`. Use `Microsoft.DSC.Transitional/PowerShellScript` only when no existing resource or tool covers the task. Use resource-level `dependsOn` with DSC `resourceId()` expressions. Script tests return a Boolean. Keep set operations idempotent.
- Use separate `OpenDsc.FileSystem/SymbolicLink` resources for `~/.common.gitconfig` and the selected profile (`~/.home.gitconfig` or `~/.work.gitconfig`). Leave conflicting regular files in place. Preserve dynamic paths and backups for PowerShell profile and Podman links. Register Carapace only for Claude in `features/powershell/profile.ps1` so other CLI completers stay intact.
- Check helpers under `Set-StrictMode -Version Latest`. Registry entries may lack properties such as DisplayName.
- Add personal shell scripts to `~/.config/my-ps-scripts/`; the profile dot-sources `*.ps1` in filename order and warns on failures. Avoid expanding the profile for these scripts.
- Run `make fmt` for treefmt and `make check` for static checks (`make lint` and `make validate`). After editing the profile, run `Reload` in the live PowerShell session. Use `make test CONFIG=personal.yaml` or the appropriate entry point for machine state checks. A mismatch returns a nonzero exit code.
- When changing non-WinGet installers, update the Makefile update targets in the same change if reliable automation exists. Otherwise document the update path beside the resource or in the README. Keep WinGet apps and speculative package managers out of these targets.

## Non-WinGet updates

Run from the repository root with GNU Make and PowerShell 7.

```powershell
make -n update
make update
```

Handles PowerShell Gallery modules, global npm packages (including Codex), and the installed NVIDIA App. `features/nvidia/nvidia.ps1` resolves the official x64/ARM64 download link, skips equal/newer versions, verifies the NVIDIA signature, and checks installer exit code and installed version. A changed page/link format fails explicitly; keep it synchronized with NVIDIA's download page. Update Podman CLI through Podman Desktop.
