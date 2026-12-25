#Requires -RunAsAdministrator
<#
    Fase 6 - Perfis moveis (roaming profiles).

    O que faz:
      1. Cria a pasta dos perfis no disco de dados.
      2. Cria a partilha OCULTA (Perfis$).
      3. Aplica NTFS de ISOLAMENTO: cada utilizador cria a sua pasta mas nao
         entra na dos colegas.
      4. Atribui o caminho de perfil movel aos membros de um grupo.

    Idempotente. Configuracao em config.psd1.

    O NTFS aqui e diferente de uma partilha normal:
      - Grupo em "This folder only"  -> cria a sua pasta na raiz, mas nao desce.
      - CREATOR OWNER em subpastas    -> cada um fica dono do seu perfil.
    E isto que isola os perfis uns dos outros.
#>

Import-Module ActiveDirectory

# --- Configuracao --------------------------------------------------------------
$cfg       = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot '..\config.psd1')
$profPath  = $cfg.ProfilesPath
$profShare = $cfg.ProfilesShare
$group     = $cfg.ProfilesGroup
$netbios   = $cfg.NetbiosName
$server    = $cfg.ComputerName

# --- 1) Pasta dos perfis -------------------------------------------------------
if (-not (Test-Path $profPath)) {
    New-Item -Path $profPath -ItemType Directory | Out-Null
    Write-Host "Criada pasta: $profPath" -ForegroundColor Green
}

# --- 2) Partilha oculta --------------------------------------------------------
# Domain Admins = Full; o grupo = Change (precisa de escrever o perfil).
if (-not (Get-SmbShare -Name $profShare -ErrorAction SilentlyContinue)) {
    New-SmbShare -Name $profShare -Path $profPath `
        -FullAccess   "$netbios\Domain Admins" `
        -ChangeAccess "$netbios\$group" | Out-Null
    Write-Host "Criada partilha oculta: \\$server\$profShare" -ForegroundColor Green
}

# --- 3) NTFS de isolamento -----------------------------------------------------
$acl = Get-Acl -Path $profPath
$acl.SetAccessRuleProtection($true, $false)              # desliga heranca, limpa herdadas
foreach ($r in @($acl.Access)) { [void]$acl.RemoveAccessRule($r) }

$full      = [System.Security.AccessControl.FileSystemRights]::FullControl
# "This folder only" para o grupo: so o minimo para criar a sua pasta na raiz.
$grpRights = [System.Security.AccessControl.FileSystemRights]'ListDirectory, ReadAttributes, Traverse, CreateDirectories'

$deep        = [System.Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
$here        = [System.Security.AccessControl.InheritanceFlags]::None
$noProp      = [System.Security.AccessControl.PropagationFlags]::None
$inheritOnly = [System.Security.AccessControl.PropagationFlags]::InheritOnly   # so subpastas/ficheiros
$allow       = [System.Security.AccessControl.AccessControlType]::Allow

function Add-Rule($id, $rights, $inherit, $prop) {
    $acl.AddAccessRule( (New-Object System.Security.AccessControl.FileSystemAccessRule(
        $id, $rights, $inherit, $prop, $allow)) )
}

Add-Rule "$netbios\$group"        $grpRights $here $noProp       # grupo: so esta pasta
Add-Rule 'CREATOR OWNER'          $full      $deep $inheritOnly  # dono: so subpastas/ficheiros
Add-Rule 'BUILTIN\Administrators' $full      $deep $noProp       # admins: tudo
Add-Rule 'NT AUTHORITY\SYSTEM'    $full      $deep $noProp       # sistema: tudo

Set-Acl -Path $profPath -AclObject $acl
Write-Host "NTFS de isolamento aplicado em $profPath" -ForegroundColor Green

# --- 4) Caminho de perfil movel por utilizador ---------------------------------
# Para cada membro do grupo: ProfilePath = \\servidor\Perfis$\<utilizador>
$members = Get-ADGroupMember -Identity $group | Where-Object { $_.objectClass -eq 'user' }
foreach ($m in $members) {
    $sam  = $m.SamAccountName
    $path = "\\$server\$profShare\$sam"
    Set-ADUser -Identity $sam -ProfilePath $path
    Write-Host "Perfil movel: $sam  ->  $path" -ForegroundColor Green
}

Write-Host "`nFase 6 concluida." -ForegroundColor Cyan
Write-Host "A pasta <user>.V6 nasce no PRIMEIRO sign-out limpo de cada utilizador." -ForegroundColor DarkCyan
Write-Host "Confirmar: Get-ADUser <user> -Properties ProfilePath | Select Name, ProfilePath" -ForegroundColor DarkCyan
