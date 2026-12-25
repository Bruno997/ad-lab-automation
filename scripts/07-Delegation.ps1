#Requires -RunAsAdministrator
<#
    Fase 7 - Delegacao de controlo.

    O que faz:
      1. Cria o grupo de helpdesk (se faltar).
      2. Delega-lhe o direito de REPOR palavras-passe numa OU, sem o tornar
         Domain Admin.

    Idempotente: so delega se ainda nao estiver delegado.
    Configuracao em config.psd1.

    Delegacao = uma ACE escrita na ACL da OU, herdada pelos utilizadores la
    dentro. E o mesmo modelo do NTFS, mas aplicado ao diretorio (AD).
#>

Import-Module ActiveDirectory

# --- Configuracao --------------------------------------------------------------
$cfg      = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot '..\config.psd1')
$helpdesk = $cfg.HelpdeskGroup
$ouName   = $cfg.DelegationOU
$rootOU   = $cfg.RootOU
$netbios  = $cfg.NetbiosName

# DN do dominio a partir do FQDN: lab.qubholding.com -> DC=lab,DC=qubholding,DC=com
$domainDN = ($cfg.DomainName -split '\.' | ForEach-Object { "DC=$_" }) -join ','
$ouDN     = "OU=$ouName,OU=$rootOU,$domainDN"
$groupsDN = "OU=Grupos,OU=$rootOU,$domainDN"

# --- 1) Grupo de helpdesk ------------------------------------------------------
if (-not (Get-ADGroup -Filter "Name -eq '$helpdesk'" -ErrorAction SilentlyContinue)) {
    New-ADGroup -Name $helpdesk -GroupScope Global -GroupCategory Security -Path $groupsDN
    Write-Host "Criado grupo: $helpdesk" -ForegroundColor Green
} else {
    Write-Host "Grupo $helpdesk ja existe." -ForegroundColor DarkYellow
}

# --- 2) Delegar Reset Password na OU -------------------------------------------
# Verificar primeiro para nao duplicar a ACE (dsacls /G e aditivo).
$already = dsacls $ouDN |
    Select-String -SimpleMatch "$netbios\$helpdesk" |
    Select-String -SimpleMatch 'Reset Password'

if (-not $already) {
    # /I:S = aplica aos objetos-filho (os utilizadores da OU).
    # CA = Control Access (direito estendido); Reset Password; classe user.
    dsacls $ouDN /I:S /G "$netbios\${helpdesk}:CA;Reset Password;user" | Out-Null
    # Permitir tambem forcar a mudanca no proximo login (escrever pwdLastSet).
    dsacls $ouDN /I:S /G "$netbios\${helpdesk}:WP;pwdLastSet;user" | Out-Null
    Write-Host "Delegado 'Reset Password' a $helpdesk na OU $ouName" -ForegroundColor Green
} else {
    Write-Host "Delegacao ja existe na OU $ouName (nada a fazer)." -ForegroundColor DarkYellow
}

Write-Host "`nFase 7 concluida." -ForegroundColor Cyan
Write-Host "Confirmar: dsacls `"$ouDN`" | Select-String '$helpdesk'" -ForegroundColor DarkCyan
Write-Host "Falta so meter utilizadores no grupo $helpdesk (Add-ADGroupMember)." -ForegroundColor DarkCyan
