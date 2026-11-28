#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Fase 2 - Instala o AD DS e promove o servidor a controlador de dominio.
.DESCRIPTION
    Cria um novo bosque. O servidor REINICIA sozinho no fim da promocao.
    Pede a palavra-passe DSRM de forma segura (nao fica escrita em lado nenhum).
.NOTES
    Parte do projeto ad-lab-automation.
#>

[CmdletBinding()]
param(
    [string]$ConfigPath = "$PSScriptRoot\..\config.psd1"
)

$ErrorActionPreference = 'Stop'
$cfg = Import-PowerShellDataFile -Path $ConfigPath

Write-Host "=== Fase 2: Promocao a Controlador de Dominio ===" -ForegroundColor Cyan

# --- Instalar a funcao AD DS (idempotente) ---
$feature = Get-WindowsFeature -Name AD-Domain-Services
if (-not $feature.Installed) {
    Write-Host "A instalar AD DS..." -ForegroundColor Yellow
    Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools | Out-Null
} else {
    Write-Host "AD DS ja instalado." -ForegroundColor Green
}

# --- Ja e controlador de dominio? ---
try {
    $domain = Get-ADDomain -ErrorAction Stop
    Write-Host "Este servidor ja e DC do dominio: $($domain.DNSRoot)" -ForegroundColor Green
    Write-Host "Nada a fazer na Fase 2." -ForegroundColor Cyan
    return
} catch {
    Write-Host "Ainda nao e DC. A promover..." -ForegroundColor Yellow
}

# --- Palavra-passe DSRM (pedida em runtime, nunca gravada) ---
$dsrm = Read-Host -AsSecureString "Define a palavra-passe DSRM (recuperacao) - APONTA-A"

Import-Module ADDSDeployment

Install-ADDSForest `
    -DomainName $cfg.DomainName `
    -DomainNetbiosName $cfg.NetbiosName `
    -SafeModeAdministratorPassword $dsrm `
    -InstallDns `
    -NoRebootOnCompletion:$false `
    -Force

# O servidor reinicia automaticamente. Depois do arranque, segue para a Fase 3.
