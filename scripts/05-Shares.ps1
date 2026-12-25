#Requires -RunAsAdministrator
<#
    Fase 5 - Pastas partilhadas com permissoes NTFS por grupo.

    O que faz:
      1. Cria a pasta de cada departamento no disco de dados.
      2. Cria a partilha SMB (se ainda nao existir).
      3. Aplica as permissoes NTFS por GRUPO (nunca por utilizador).

    Idempotente: pode correr duas vezes sem partir nada. As permissoes NTFS sao
    sempre repostas a partir de uma lista fixa, por isso o resultado e o mesmo
    quer seja a primeira corrida ou a decima.

    Toda a configuracao (pasta raiz, nomes, grupos) vem de config.psd1.
#>

# --- Carregar a configuracao central -------------------------------------------
# Import-PowerShellDataFile le um .psd1 como uma hashtable, de forma segura
# (nao executa codigo, so le dados). $PSScriptRoot = a pasta deste script.
$cfg        = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot '..\config.psd1')
$sharesRoot = $cfg.SharesRoot
$netbios    = $cfg.NetbiosName

# --- Garantir a pasta raiz das partilhas ---------------------------------------
if (-not (Test-Path $sharesRoot)) {
    New-Item -Path $sharesRoot -ItemType Directory | Out-Null
    Write-Host "Criada pasta raiz: $sharesRoot" -ForegroundColor Green
}

# --- Helper: criar uma regra NTFS ----------------------------------------------
# FileSystemAccessRule(identidade, direitos, heranca, propagacao, Allow/Deny).
# ContainerInherit + ObjectInherit = a permissao desce para subpastas e ficheiros.
function New-NtfsRule {
    param($Identity, $Rights)
    New-Object System.Security.AccessControl.FileSystemAccessRule(
        $Identity,
        $Rights,
        'ContainerInherit, ObjectInherit',
        'None',
        'Allow'
    )
}

$FULL   = [System.Security.AccessControl.FileSystemRights]::FullControl
$MODIFY = [System.Security.AccessControl.FileSystemRights]::Modify

# --- Processar cada partilha ---------------------------------------------------
foreach ($share in $cfg.Shares) {
    $name  = $share.Name
    $group = $share.Group
    $path  = Join-Path $sharesRoot $name

    # 1) Pasta fisica
    if (-not (Test-Path $path)) {
        New-Item -Path $path -ItemType Directory | Out-Null
        Write-Host "Criada pasta: $path" -ForegroundColor Green
    }

    # 2) Partilha SMB
    #    -FullAccess 'Authenticated Users' deixa a camada de partilha aberta;
    #    e o NTFS (abaixo) que manda de verdade. Regra: partilha permissiva,
    #    NTFS restritivo. A mais restritiva das duas camadas ganha sempre.
    if (-not (Get-SmbShare -Name $name -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $name -Path $path -FullAccess 'Authenticated Users' | Out-Null
        Write-Host "Criada partilha SMB: \\$($cfg.ComputerName)\$name" -ForegroundColor Green
    }

    # 3) Permissoes NTFS
    $acl = Get-Acl -Path $path

    # Desativar a heranca e NAO copiar as permissoes herdadas.
    # SetAccessRuleProtection($true, $false): $true = protegido (deixa de herdar);
    # $false = nao preserva as herdadas (e assim que os "Users" genericos saem).
    $acl.SetAccessRuleProtection($true, $false)

    # Limpar as regras explicitas que sobrarem, para recomecar do zero.
    foreach ($rule in @($acl.Access)) {
        [void]$acl.RemoveAccessRule($rule)
    }

    # Lista fixa de quem pode o que:
    [void]$acl.AddAccessRule( (New-NtfsRule "$netbios\$group"        $MODIFY) ) # grupo = Modify
    [void]$acl.AddAccessRule( (New-NtfsRule 'BUILTIN\Administrators' $FULL)   ) # admins
    [void]$acl.AddAccessRule( (New-NtfsRule 'NT AUTHORITY\SYSTEM'    $FULL)   ) # sistema
    [void]$acl.AddAccessRule( (New-NtfsRule 'CREATOR OWNER'          $FULL)   ) # dono do que cria

    Set-Acl -Path $path -AclObject $acl
    Write-Host "NTFS aplicado em $path  ->  $group = Modify" -ForegroundColor Green
}

# --- Resumo --------------------------------------------------------------------
Write-Host "`nFase 5 concluida." -ForegroundColor Cyan
Write-Host "Confirmar partilhas : Get-SmbShare" -ForegroundColor DarkCyan
Write-Host "Confirmar NTFS      : (Get-Acl '$sharesRoot\RH').Access | Format-Table IdentityReference, FileSystemRights" -ForegroundColor DarkCyan
