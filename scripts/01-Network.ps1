#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Fase 1 - Configura nome do computador, IP estatico e DNS.
.DESCRIPTION
    Idempotente: pode correr duas vezes sem partir nada.
    Se o nome do computador mudar, e preciso reiniciar antes da Fase 2.
.NOTES
    Parte do projeto ad-lab-automation.
#>

[CmdletBinding()]
param(
    [string]$ConfigPath = "$PSScriptRoot\..\config.psd1"
)

$ErrorActionPreference = 'Stop'
$cfg = Import-PowerShellDataFile -Path $ConfigPath

Write-Host "=== Fase 1: Rede ===" -ForegroundColor Cyan

# --- Nome do computador ---
$current = $env:COMPUTERNAME
if ($current -ne $cfg.ComputerName) {
    Write-Host "A mudar o nome: $current -> $($cfg.ComputerName)" -ForegroundColor Yellow
    Rename-Computer -NewName $cfg.ComputerName -Force
    $renamed = $true
} else {
    Write-Host "Nome ja correto: $current" -ForegroundColor Green
    $renamed = $false
}

# --- IP estatico ---
$alias = $cfg.InterfaceAlias
$existing = Get-NetIPAddress -InterfaceAlias $alias -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -eq $cfg.IPAddress }

if (-not $existing) {
    Write-Host "A definir IP $($cfg.IPAddress)/$($cfg.PrefixLength)" -ForegroundColor Yellow

    # Limpa configuracao anterior (DHCP ou IP antigo) antes de aplicar o novo.
    Get-NetIPAddress -InterfaceAlias $alias -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
    Get-NetRoute -InterfaceAlias $alias -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
        Remove-NetRoute -Confirm:$false -ErrorAction SilentlyContinue

    New-NetIPAddress -InterfaceAlias $alias `
        -IPAddress $cfg.IPAddress `
        -PrefixLength $cfg.PrefixLength `
        -DefaultGateway $cfg.Gateway | Out-Null
} else {
    Write-Host "IP ja definido: $($cfg.IPAddress)" -ForegroundColor Green
}

# --- DNS ---
Set-DnsClientServerAddress -InterfaceAlias $alias -ServerAddresses $cfg.DnsServer
Write-Host "DNS definido para $($cfg.DnsServer)" -ForegroundColor Green

# --- Fuso horario e hora ---
# Hora certa e critica: o Kerberos falha com diferencas de mais de 5 minutos.
Set-TimeZone -Id $cfg.TimeZone
Start-Service w32time -ErrorAction SilentlyContinue
w32tm /resync /force 2>$null | Out-Null
Write-Host "Fuso horario: $($cfg.TimeZone)" -ForegroundColor Green

# --- Fim ---
if ($renamed) {
    Write-Host "`nNome alterado. REINICIA antes de correr a Fase 2." -ForegroundColor Red
    Write-Host "  Restart-Computer" -ForegroundColor Red
} else {
    Write-Host "`nFase 1 concluida. Podes seguir para a Fase 2." -ForegroundColor Cyan
}
