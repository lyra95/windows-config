function Invoke-PowerCfg {
    param([string[]]$Arguments)

    $output = powercfg.exe @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "powercfg $Arguments failed (exit $LASTEXITCODE): $output"
    }
    return $output
}

[DscResource()]
class PowerTimeout {
    [DscProperty(Key)]
    [ValidateSet('Monitor', 'Standby', 'Hibernate')]
    [string]$Setting

    [DscProperty(Mandatory)]
    [uint32]$SecondsAC

    hidden [string[]] GetAliases() {
        switch ($this.Setting) {
            'Monitor' {
                return 'SUB_VIDEO', 'VIDEOIDLE'
            }
            'Standby' {
                return 'SUB_SLEEP', 'STANDBYIDLE'
            }
            'Hibernate' {
                return 'SUB_SLEEP', 'HIBERNATEIDLE'
            }
        }
        throw "Unknown power setting: $($this.Setting)"
    }

    [PowerTimeout] Get() {
        $group, $settingAlias = $this.GetAliases()
        $output = Invoke-PowerCfg -Arguments @('/query', 'SCHEME_CURRENT', $group, $settingAlias)
        # 지역화된 설명 대신 AC 표시와 16진수 값만 읽는다.
        $lines = @($output -match '\bAC\b.*0x[0-9a-f]+\s*$')
        if ($lines.Count -ne 1 -or $lines[0] -notmatch '0x([0-9a-f]+)\s*$') {
            throw "Cannot determine the AC timeout for $($this.Setting)."
        }

        $state = [PowerTimeout]::new()
        $state.Setting = $this.Setting
        $state.SecondsAC = [Convert]::ToUInt32($Matches[1], 16)
        return $state
    }

    [bool] Test() {
        return $this.Get().SecondsAC -eq $this.SecondsAC
    }

    [void] Set() {
        if ($this.Test()) {
            return
        }

        $group, $settingAlias = $this.GetAliases()
        Invoke-PowerCfg -Arguments @('/setacvalueindex', 'SCHEME_CURRENT', $group, $settingAlias, $this.SecondsAC)
        Invoke-PowerCfg -Arguments @('/setactive', 'SCHEME_CURRENT')
    }
}
