#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Fase 3 - Cria OUs, grupos e utilizadores a partir do CSV.
.DESCRIPTION
    Idempotente: verifica se cada objeto ja existe antes de criar.
    Os utilizadores vem de data\users.csv (dados separados do codigo).
    Regra aplicada: permissoes vao para grupos, nunca para utilizadores.
.NOTES
    Parte do projeto ad-lab-automation.
#>

[CmdletBinding()]
param(
    [string]$ConfigPath = "$PSScriptRoot\..\config.psd1",
    [string]$UsersCsv   = "$PSScriptRoot\..\data\users.csv"
)

$ErrorActionPreference = 'Stop'
$cfg = Import-PowerShellDataFile -Path $ConfigPath
Import-Module ActiveDirectory

Write-Host "=== Fase 3: Estrutura (OUs, grupos, utilizadores) ===" -ForegroundColor Cyan

# DN base do dominio: lab.qubholding.com -> DC=lab,DC=qubholding,DC=com
$domainDN = ($cfg.DomainName.Split('.') | ForEach-Object { "DC=$_" }) -join ','

function New-OUIfMissing {
    param([string]$Name, [string]$Path)
    $dn = "OU=$Name,$Path"
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$Name'" -SearchBase $Path -SearchScope OneLevel -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $Name -Path $Path -ProtectedFromAccidentalDeletion $true
        Write-Host "  OU criada: $dn" -ForegroundColor Yellow
    } else {
        Write-Host "  OU existe:  $dn" -ForegroundColor Green
    }
    return $dn
}

# --- OU raiz + sub-OUs ---
$rootDN = New-OUIfMissing -Name $cfg.RootOU -Path $domainDN
$ouDN = @{}
foreach ($sub in $cfg.SubOUs) {
    $ouDN[$sub] = New-OUIfMissing -Name $sub -Path $rootDN
}

# --- Grupos de seguranca (na OU Grupos) ---
foreach ($g in $cfg.Groups) {
    if (-not (Get-ADGroup -Filter "Name -eq '$g'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $g -GroupScope Global -GroupCategory Security -Path $ouDN['Grupos']
        Write-Host "  Grupo criado: $g" -ForegroundColor Yellow
    } else {
        Write-Host "  Grupo existe: $g" -ForegroundColor Green
    }
}

# --- Utilizadores a partir do CSV ---
if (-not (Test-Path $UsersCsv)) {
    throw "Ficheiro de utilizadores nao encontrado: $UsersCsv (copia users.example.csv para users.csv)"
}

$users = Import-Csv -Path $UsersCsv
foreach ($u in $users) {
    $targetOU = $ouDN[$u.OU]
    if (-not $targetOU) { Write-Warning "OU '$($u.OU)' desconhecida para $($u.SamAccountName); ignorado."; continue }

    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($u.SamAccountName)'" -ErrorAction SilentlyContinue)) {
        $pw = ConvertTo-SecureString $u.Password -AsPlainText -Force
        New-ADUser `
            -Name $u.Name `
            -SamAccountName $u.SamAccountName `
            -UserPrincipalName "$($u.SamAccountName)@$($cfg.DomainName)" `
            -Path $targetOU `
            -AccountPassword $pw `
            -Enabled $true `
            -PasswordNeverExpires $true `
            -ChangePasswordAtLogon $false
        Write-Host "  Utilizador criado: $($u.SamAccountName)" -ForegroundColor Yellow
    } else {
        Write-Host "  Utilizador existe: $($u.SamAccountName)" -ForegroundColor Green
    }

    # --- Pertenca a grupo (se o CSV indicar um) ---
    if ($u.Group) {
        $members = Get-ADGroupMember -Identity $u.Group -ErrorAction SilentlyContinue |
            Select-Object -ExpandProperty SamAccountName
        if ($u.SamAccountName -notin $members) {
            Add-ADGroupMember -Identity $u.Group -Members $u.SamAccountName
            Write-Host "    -> adicionado a $($u.Group)" -ForegroundColor Yellow
        }
    }
}

Write-Host "`nFase 3 concluida." -ForegroundColor Cyan
