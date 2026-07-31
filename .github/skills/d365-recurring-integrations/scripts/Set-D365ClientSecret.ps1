#requires -Version 7.4

<#
.SYNOPSIS
    Creates (or rotates) the GPG-encrypted D365 client secret, then holds the decrypted value in
    memory and serves it over a local named pipe for the d365-recurring-integrations skill runner
    — part of the d365-recurring-integrations skill library.

.DESCRIPTION
    Run this script in your OWN interactive PowerShell window — never paste your passphrase or
    secret into a chat with Copilot, and never let Copilot invoke this script inline (it prompts
    interactively, and an automated, non-interactive caller cannot answer those prompts). It IS
    fine for Copilot/your agent to launch a NEW, separate console window that runs this script on
    your behalf (e.g. via Start-Process) — the passphrase and secret are typed into THAT window's
    own console, never into the agent's tool output.

    What it does, in order:

      1. CREATE  (skipped if the encrypted file already exists and -Rotate is not passed)
         - Confirms GnuPG (gpg) is installed, offering to install it via winget if it's missing.
         - Asks you to choose a passphrase (entered twice, to catch typos) and to enter the
           client secret value. Neither is ever echoed to the screen, written to disk in
           plaintext, or logged.
         - Symmetrically encrypts the secret with that passphrase (AES256) into the encrypted
           file (default: %USERPROFILE%\.d365fo\D365_CLIENT_SECRET.gpg).

      2. HOLD  (always runs — this is what the skill actually reads, and it never touches disk)
         - Decrypts the encrypted file using the passphrase you just set (or, if the file already
           existed, asks for the existing passphrase) directly into memory — the decrypted value
           is never written to any file.
         - Starts a local named pipe, restricted by ACL to your own Windows user account, and
           serves the decrypted secret to any process on this machine, running as you, that
           connects to it. This is how the skill's runner script
           (Invoke-D365RecurringIntegration.ps1) reads the secret without either script ever
           writing it to disk.
         - This window must stay open for as long as you want the secret available. It exits
           automatically after -TimeoutMinutes of no requests (default: 5; the timer
           resets on every request), or you can close the window at any time to discard the
           secret immediately (Ctrl+C should also work, but closing the window is the most
           certain way to stop it right away). Once this process exits, the secret is gone —
           there is nothing left to clean up on disk.

    Re-run this script (without -Rotate) whenever the holder has exited — e.g. at the start of a
    new working session, after it timed out, or after you closed its window — such as when a run
    fails with "no secret holder is running." Re-running just re-prompts for the passphrase; it
    does not touch the encrypted file.

    Use -Rotate to change the secret value or passphrase for an existing encrypted file.

.PARAMETER EncryptedSecretFile
    Path to the GPG-encrypted secret file. Defaults to the skill's conventional default path.
    Use a distinct path per D365 environment if you are configuring more than one — the named
    pipe this script serves on is derived from a hash of this file's full path, so distinct
    encrypted files never collide, even when they share the same filename in different folders.

.PARAMETER Rotate
    Force step 1 (create) to run even if the encrypted file already exists, so you can change the
    secret value and/or passphrase. The old encrypted file is overwritten.

.PARAMETER TimeoutMinutes
    Minutes of inactivity (no requests from the runner) before this holder exits automatically and
    discards the secret from memory. Default: 5. Each successful request resets the
    timer.

.PARAMETER MinPassphraseLength
    Minimum length required for a new passphrase during CREATE/-Rotate. Default: 12. A new
    passphrase must also contain at least 3 of: uppercase letters, lowercase letters, digits,
    symbols. You get up to 5 attempts before the script gives up; existing passphrases (when just
    holding an already-encrypted file) are never re-validated against this rule.

.EXAMPLE
    # First-time setup for the default environment secret, then hold it in memory for this session
    & '.\scripts\Set-D365ClientSecret.ps1'

.EXAMPLE
    # Set up a second, separately named secret for another D365 environment
    & '.\scripts\Set-D365ClientSecret.ps1' -EncryptedSecretFile '%USERPROFILE%\.d365fo\D365_CLIENT_SECRET_TEST.gpg'

.EXAMPLE
    # Change the secret value or passphrase for an existing encrypted file
    & '.\scripts\Set-D365ClientSecret.ps1' -Rotate

.EXAMPLE
    # Have an agent launch this in a new window on your behalf (passphrase is typed into THAT
    # window, never into the agent's own tool output)
    Start-Process pwsh -ArgumentList '-NoLogo','-NoProfile','-File','.\scripts\Set-D365ClientSecret.ps1' -WindowStyle Normal -PassThru
#>

[CmdletBinding()]
param (
    [string] $EncryptedSecretFile = "$env:USERPROFILE\.d365fo\D365_CLIENT_SECRET.gpg",
    [switch] $Rotate,
    [int] $TimeoutMinutes = 5,
    [int] $MinPassphraseLength = 12
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$EncryptedSecretFile = [Environment]::ExpandEnvironmentVariables($EncryptedSecretFile)

function Write-Step {
    param([string] $Message)
    Write-Host ''
    Write-Host "── $Message ──────────────────────────────────────────" -ForegroundColor Cyan
}

# ── Resolve the real GnuPG gpg.exe, installing it if necessary ───────────────────────────────
# Git for Windows ships its own MSYS gpg.exe that commonly shadows GnuPG's on PATH and behaves
# differently under --pinentry-mode loopback, so it is explicitly excluded here.
function Resolve-Gpg {
    $candidate = Get-Command gpg.exe -ErrorAction SilentlyContinue |
        Where-Object { $_.Source -notmatch '\\Git\\usr\\bin\\' } |
        Select-Object -First 1 -ExpandProperty Source
    if ($candidate) { return $candidate }

    $defaultPath = "$env:ProgramFiles\GnuPG\bin\gpg.exe"
    if (Test-Path $defaultPath) { return $defaultPath }

    return $null
}

# Runs gpg without ever writing the passphrase (or the plaintext secret) to disk. The passphrase is
# streamed over an in-memory, inheritable anonymous pipe referenced by --passphrase-fd; any stdin
# payload (the plaintext secret, when encrypting) is written to gpg's stdin. Returns the exit code,
# captured stdout bytes (the decrypted secret, when decrypting), and stderr text.
function Invoke-Gpg {
    param(
        [Parameter(Mandatory)] [string]   $GpgPath,
        [Parameter(Mandatory)] [string[]] $Arguments,
        [Parameter(Mandatory)] [string]   $Passphrase,
        [byte[]] $StdinBytes
    )

    $ppServer     = [System.IO.Pipes.AnonymousPipeServerStream]::new([System.IO.Pipes.PipeDirection]::Out, [System.IO.HandleInheritability]::Inheritable)
    $clientHandle = $ppServer.GetClientHandleAsString()

    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = $GpgPath
    foreach ($a in @('--batch', '--yes', '--pinentry-mode', 'loopback', '--passphrase-fd', $clientHandle) + $Arguments) {
        $psi.ArgumentList.Add($a)
    }
    $psi.RedirectStandardInput  = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.UseShellExecute        = $false

    $proc = [System.Diagnostics.Process]::new()
    $proc.StartInfo = $psi
    $stdoutMs = [System.IO.MemoryStream]::new()
    try {
        [void]$proc.Start()
        # Release our copy of the client handle so gpg holds the only reference to the pipe's read end.
        $ppServer.DisposeLocalCopyOfClientHandle()

        # Drain stdout on a background copy so a large payload can never deadlock against stdin/stderr.
        $stdoutCopy = $proc.StandardOutput.BaseStream.CopyToAsync($stdoutMs)

        # Hand gpg the passphrase (UTF-8 + newline terminator), then close the pipe so it sees EOF.
        $ppBytes = [System.Text.Encoding]::UTF8.GetBytes($Passphrase + "`n")
        try {
            $ppServer.Write($ppBytes, 0, $ppBytes.Length)
            $ppServer.Flush()
        } finally {
            [Array]::Clear($ppBytes, 0, $ppBytes.Length)
            $ppServer.Dispose()
        }

        if ($StdinBytes) { $proc.StandardInput.BaseStream.Write($StdinBytes, 0, $StdinBytes.Length) }
        $proc.StandardInput.Close()

        $stderrText = $proc.StandardError.ReadToEnd()
        [void]$stdoutCopy.GetAwaiter().GetResult()
        $proc.WaitForExit()

        return [PSCustomObject]@{ ExitCode = $proc.ExitCode; StdoutBytes = $stdoutMs.ToArray(); StdErr = $stderrText }
    } finally {
        $ppServer.Dispose()
        $stdoutMs.Dispose()
        $proc.Dispose()
    }
}

# Derives the named pipe this holder serves on from a hash of the encrypted file's FULL path (not
# just its leaf name), so two environments whose encrypted files share a filename — e.g. separate
# folders each holding D365_CLIENT_SECRET.gpg — never map to the same pipe and serve each other the
# wrong secret. MUST match Get-SecretPipeName in Invoke-D365RecurringIntegration.ps1 exactly, or the
# runner will never find this holder.
function Get-SecretPipeName {
    param([string] $EncryptedFilePath)

    $normalized = [Environment]::ExpandEnvironmentVariables($EncryptedFilePath)
    try { $normalized = [System.IO.Path]::GetFullPath($normalized) } catch { }
    $normalized = $normalized.TrimEnd('\', '/').ToLowerInvariant()

    $hashBytes = [System.Security.Cryptography.SHA256]::HashData([System.Text.Encoding]::UTF8.GetBytes($normalized))
    $hash = [System.BitConverter]::ToString($hashBytes, 0, 8).Replace('-', '')

    $leaf = [System.IO.Path]::GetFileNameWithoutExtension($EncryptedFilePath)
    if ([string]::IsNullOrWhiteSpace($leaf)) { $leaf = 'secret' }
    return "D365Secret_${leaf}_$hash"
}

# Returns $null if the passphrase meets the complexity bar, otherwise an error string describing
# what's missing. Never includes the passphrase itself in the returned message.
function Test-PassphraseComplexity {
    param([string] $Passphrase, [int] $MinLength)

    if ($Passphrase.Length -lt $MinLength) {
        return "Passphrase must be at least $MinLength characters long (got $($Passphrase.Length))."
    }

    $classes = 0
    if ($Passphrase -cmatch '[A-Z]') { $classes++ }
    if ($Passphrase -cmatch '[a-z]') { $classes++ }
    if ($Passphrase -match '[0-9]') { $classes++ }
    if ($Passphrase -match '[^A-Za-z0-9]') { $classes++ }

    if ($classes -lt 3) {
        return "Passphrase must contain at least 3 of: uppercase letters, lowercase letters, digits, symbols (currently has $classes)."
    }

    return $null
}

Write-Step 'Checking for GnuPG (gpg)'
$gpg = Resolve-Gpg
if (-not $gpg) {
    Write-Host 'GnuPG (gpg) was not found on this machine.' -ForegroundColor Yellow
    $install = Read-Host 'Install it now via winget? (y/n)'
    if ($install -eq 'y') {
        Write-Host 'Running: winget install --id GnuPG.GnuPG -e --accept-package-agreements --accept-source-agreements' -ForegroundColor Cyan
        winget install --id GnuPG.GnuPG -e --accept-package-agreements --accept-source-agreements
        $gpg = Resolve-Gpg
        if (-not $gpg) {
            throw 'GnuPG still cannot be found after installation. Open a new PowerShell window (so PATH refreshes) and re-run this script.'
        }
    } else {
        throw 'GnuPG (gpg) is required. Install it manually (winget install --id GnuPG.GnuPG -e) and re-run this script.'
    }
}
Write-Host "Using gpg at: $gpg" -ForegroundColor Green

$alreadyExists = Test-Path $EncryptedSecretFile
$doCreate = $Rotate -or -not $alreadyExists

# ── Step 1: create (or rotate) the encrypted file ──────────────────────────────────────────────
$passphraseForHold = $null
if ($doCreate) {
    if ($alreadyExists -and $Rotate) {
        Write-Step "Rotating encrypted secret at $EncryptedSecretFile"
        Write-Host 'This will overwrite the existing encrypted file with a new secret/passphrase.' -ForegroundColor Yellow
    } else {
        Write-Step "Creating encrypted secret at $EncryptedSecretFile"
    }

    Write-Host "Passphrase requirements: at least $MinPassphraseLength characters, with at least 3 of: uppercase, lowercase, digits, symbols." -ForegroundColor DarkGray
    $maxPassphraseAttempts = 5
    $passphraseAttempt = 0
    do {
        $passphraseAttempt++
        $securePass1 = Read-Host 'Choose a passphrase to protect this secret' -AsSecureString
        $securePass2 = Read-Host 'Re-enter the passphrase to confirm' -AsSecureString
        $bstr1 = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePass1)
        $bstr2 = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePass2)
        $passphraseError = $null
        try {
            $pass1 = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr1)
            $pass2 = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr2)
            if ([string]::IsNullOrWhiteSpace($pass1)) {
                $passphraseError = 'Passphrase cannot be empty.'
            } elseif ($pass1 -ne $pass2) {
                $passphraseError = 'Passphrases did not match.'
            } else {
                $passphraseError = Test-PassphraseComplexity -Passphrase $pass1 -MinLength $MinPassphraseLength
            }
            if (-not $passphraseError) { $passphraseForHold = $pass1 }
        } finally {
            if ($bstr1 -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr1) }
            if ($bstr2 -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr2) }
            Remove-Variable pass2 -ErrorAction SilentlyContinue
        }
        if ($passphraseError) {
            if ($passphraseAttempt -ge $maxPassphraseAttempts) {
                throw "Too many invalid passphrase attempts ($maxPassphraseAttempts). Re-run the script and try again. Last error: $passphraseError"
            }
            Write-Host "$passphraseError (attempt $passphraseAttempt of $maxPassphraseAttempts)" -ForegroundColor Red
        }
    } while (-not $passphraseForHold)

    $secureSecret = Read-Host 'Enter the D365 client secret value' -AsSecureString
    $secretBstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureSecret)
    $secretBytes = $null
    try {
        $secretPlain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($secretBstr)
        if ([string]::IsNullOrWhiteSpace($secretPlain)) { throw 'Secret cannot be empty.' }

        New-Item -ItemType Directory -Path (Split-Path $EncryptedSecretFile -Parent) -Force | Out-Null
        # Encrypt with the plaintext piped to gpg's stdin and the passphrase streamed over an
        # in-memory pipe — neither ever touches disk; only the ciphertext is written out.
        $secretBytes = [System.Text.Encoding]::UTF8.GetBytes($secretPlain)
        $gpgResult = Invoke-Gpg -GpgPath $gpg -Passphrase $passphraseForHold -StdinBytes $secretBytes `
            -Arguments @('--symmetric', '--cipher-algo', 'AES256', '--output', $EncryptedSecretFile)
        if ($gpgResult.ExitCode -ne 0) { throw "gpg encryption failed (exit code $($gpgResult.ExitCode)).$(if ($gpgResult.StdErr) { ' ' + $gpgResult.StdErr.Trim() })" }
    } finally {
        if ($secretBytes) { [Array]::Clear($secretBytes, 0, $secretBytes.Length) }
        if ($secretBstr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($secretBstr) }
        Remove-Variable secretPlain -ErrorAction SilentlyContinue
    }
    Write-Host "Encrypted secret saved to $EncryptedSecretFile" -ForegroundColor Green
} else {
    Write-Step "Encrypted secret already exists at $EncryptedSecretFile"
    Write-Host 'Skipping create. Pass -Rotate to change the secret value or passphrase instead.' -ForegroundColor DarkGray
}

# ── Step 2: decrypt into memory (never to disk) ────────────────────────────────────────────────
Write-Step 'Decrypting secret into memory'
$secretPlain = $null
$holdBstr = $null
try {
    if ($passphraseForHold) {
        # Just created/rotated above — reuse the passphrase already entered instead of asking again.
        $passphrase = $passphraseForHold
    } else {
        $securePassphrase = Read-Host 'Enter the passphrase for the D365 client secret' -AsSecureString
        $holdBstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassphrase)
        $passphrase = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($holdBstr)
    }

    # Decrypt with the passphrase streamed over an in-memory pipe (never written to disk); the
    # decrypted secret is captured from gpg's stdout and held only in this process's memory.
    $gpgResult = Invoke-Gpg -GpgPath $gpg -Passphrase $passphrase -Arguments @('--decrypt', $EncryptedSecretFile)
    if ($gpgResult.ExitCode -ne 0) {
        throw 'gpg decryption failed — the passphrase may be wrong, or the encrypted file is corrupt. Re-run this script; use -Rotate if you need to reset the secret entirely.'
    }
    $secretPlain = [System.Text.Encoding]::UTF8.GetString($gpgResult.StdoutBytes).Trim()
    [Array]::Clear($gpgResult.StdoutBytes, 0, $gpgResult.StdoutBytes.Length)
    if ([string]::IsNullOrWhiteSpace($secretPlain)) {
        throw 'Decrypted secret was empty. Re-run this script; use -Rotate if you need to reset the secret entirely.'
    }
} finally {
    if ($holdBstr -and $holdBstr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($holdBstr) }
    Remove-Variable passphrase, passphraseForHold -ErrorAction SilentlyContinue
}
Write-Host 'Secret decrypted into memory (value not displayed).' -ForegroundColor Green

# ── Step 3: hold in memory and serve over a local, user-restricted named pipe ──────────────────
Add-Type -AssemblyName System.IO.Pipes.AccessControl -ErrorAction SilentlyContinue
$pipeName = Get-SecretPipeName -EncryptedFilePath $EncryptedSecretFile
$currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
$pipeSecurity = [System.IO.Pipes.PipeSecurity]::new()
$pipeSecurity.AddAccessRule([System.IO.Pipes.PipeAccessRule]::new($currentUser, [System.IO.Pipes.PipeAccessRights]::ReadWrite, [System.Security.AccessControl.AccessControlType]::Allow))

Write-Step 'Holding secret in memory'
Write-Host "  PID          : $PID" -ForegroundColor Gray
Write-Host "  Pipe name    : $pipeName (restricted to $($currentUser.Translate([System.Security.Principal.NTAccount]).Value))" -ForegroundColor Gray
Write-Host "  Idle timeout : $TimeoutMinutes minute(s) — resets on every request" -ForegroundColor Gray
Write-Host ''
Write-Host 'KEEP THIS WINDOW OPEN. The skill runner reads the secret from this process — nothing is' -ForegroundColor Yellow
Write-Host 'ever written to disk. Close this window at any time to discard the secret immediately' -ForegroundColor Yellow
Write-Host '(Ctrl+C should also work), or just wait — it will time out and discard itself on its own.' -ForegroundColor Yellow

try {
    while ($true) {
        $cts = [System.Threading.CancellationTokenSource]::new([TimeSpan]::FromMinutes($TimeoutMinutes))
        $server = [System.IO.Pipes.NamedPipeServerStreamAcl]::Create(
            $pipeName, [System.IO.Pipes.PipeDirection]::InOut, 1,
            [System.IO.Pipes.PipeTransmissionMode]::Byte, [System.IO.Pipes.PipeOptions]::Asynchronous, 0, 0, $pipeSecurity)
        try {
            try {
                $server.WaitForConnectionAsync($cts.Token).GetAwaiter().GetResult()
            } catch [System.OperationCanceledException] {
                Write-Host ''
                Write-Host "No requests for $TimeoutMinutes minute(s) — exiting and discarding the secret." -ForegroundColor Yellow
                break
            }
            $writer = [System.IO.StreamWriter]::new($server)
            $writer.AutoFlush = $true
            $writer.Write($secretPlain)
            $writer.Flush()
            $server.WaitForPipeDrain()
            Write-Host "[$(Get-Date -Format 'HH:mm:ss')] Secret served to a request." -ForegroundColor DarkGray
        } finally {
            if ($server.IsConnected) { $server.Disconnect() }
            $server.Dispose()
            $cts.Dispose()
        }
    }
} finally {
    Remove-Variable secretPlain -ErrorAction SilentlyContinue
    [GC]::Collect()
    Write-Host ''
    Write-Host 'Secret discarded from memory. This window will now close.' -ForegroundColor Green
}
