#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Fase 4 - Cria e liga GPOs base de seguranca.
.DESCRIPTION
    Exemplo pratico: bloquear dispositivos USB de armazenamento na OU dos
    Utilizadores. Idempotente: nao recria uma GPO que ja exista.
    Demonstra o conceito da Atividade 5 do Modulo 4.
.NOTES
    Parte do projeto ad-lab-automation.
#>

[CmdletBinding()]
param(
    [string]$ConfigPath = "$PSScriptRoot\..\config.psd1"
)

$ErrorActionPreference = 'Stop'
$cfg = Import-PowerShellDataFile -Path $ConfigPath
Import-Module GroupPolicy

Write-Host "=== Fase 4: GPOs ===" -ForegroundColor Cyan

$domainDN = ($cfg.DomainName.Split('.') | ForEach-Object { "DC=$_" }) -join ','
$targetOU = "OU=Utilizadores,OU=$($cfg.RootOU),$domainDN"

# --- GPO: bloquear USB de armazenamento ---
$gpoName = 'LAB - Bloquear USB Storage'
$gpo = Get-GPO -Name $gpoName -ErrorAction SilentlyContinue
if (-not $gpo) {
    $gpo = New-GPO -Name $gpoName -Comment 'Bloqueia pens USB de armazenamento (demo Modulo 4).'
    Write-Host "  GPO criada: $gpoName" -ForegroundColor Yellow

    # Chave que o Windows usa para negar o driver USBSTOR (3 = desativado).
    Set-GPRegistryValue -Name $gpoName `
        -Key 'HKLM\SYSTEM\CurrentControlSet\Services\USBSTOR' `
        -ValueName 'Start' -Type DWord -Value 3 | Out-Null
    Write-Host "  Regra de registo aplicada." -ForegroundColor Yellow
} else {
    Write-Host "  GPO existe: $gpoName" -ForegroundColor Green
}

# --- Ligar a GPO a OU (idempotente) ---
try {
    Get-GPInheritance -Target $targetOU | Out-Null
    $linked = (Get-GPO -Name $gpoName | Get-GPOReport -ReportType Xml) -match [regex]::Escape($targetOU)
    if (-not (Get-GPInheritance -Target $targetOU).GpoLinks.DisplayName -contains $gpoName) {
        New-GPLink -Name $gpoName -Target $targetOU -LinkEnabled Yes | Out-Null
        Write-Host "  GPO ligada a $targetOU" -ForegroundColor Yellow
    } else {
        Write-Host "  GPO ja ligada a OU." -ForegroundColor Green
    }
} catch {
    Write-Warning "Nao foi possivel ligar a GPO: $_"
}

Write-Host "`nFase 4 concluida. Corre 'gpupdate /force' num cliente para aplicar." -ForegroundColor Cyan
