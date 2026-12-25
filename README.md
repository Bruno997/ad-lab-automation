# ad-lab-automation

> Testado de ponta a ponta em **Windows Server 2025** (VirtualBox).

Automatização, em PowerShell, de um laboratório de **Active Directory** em Windows Server 2025. O que normalmente se faz à mão, clicando durante horas no Server Manager, aqui reduz-se a correr alguns scripts por fases.

Montei este laboratório primeiro **manualmente**, para perceber cada passo (e cada erro). Depois automatizei-o — que é o que um administrador de sistemas faz no mundo real: não repete trabalho manual, escreve código que o repete por ele.

---

## O que faz

| Fase | Script | Ação |
| --- | --- | --- |
| 1 | `scripts/01-Network.ps1` | Nome do servidor, IP estático, DNS e fuso horário |
| 2 | `scripts/02-Promote-DC.ps1` | Instala AD DS e promove a controlador de domínio (novo bosque) |
| 3 | `scripts/03-Structure.ps1` | Cria OUs, grupos, a conta de administrador (`bruno.admin` em Domain Admins) e os utilizadores, a partir de um CSV |
| 4 | `scripts/04-GPOs.ps1` | Cria e liga uma GPO de segurança (bloquear USB numa OU) |
| 5 | `scripts/05-Shares.ps1` | Cria as pastas de departamento, as partilhas SMB e as permissões NTFS por grupo (Modify), com herança desativada |
| 6 | `scripts/06-Profiles.ps1` | Perfis móveis: partilha oculta `Perfis$`, NTFS de isolamento (cada um só vê o seu) e atribuição do caminho de perfil aos membros de um grupo |
| 7 | `scripts/07-Delegation.ps1` | Delegação: cria o grupo de helpdesk e dá-lhe o direito de repor palavras-passe numa OU, sem o tornar admin |

Toda a configuração (nomes, IPs, domínio, OUs, partilhas, perfis, delegação) vive em [`config.psd1`](config.psd1), **separada do código**. Os utilizadores vêm de um **CSV**, separado dos scripts. Mudas os dados, não tocas na lógica.

A Fase 3 a criar toda a estrutura do domínio num só comando:

![Resultado da Fase 3](docs/fase3-resultado.png)

---

## Arquitetura

Diagramas da rede e da estrutura do AD em [`docs/network-diagram.md`](docs/network-diagram.md).

- **Servidor:** `SRV-DC01` — `192.168.100.10` — `lab.qubholding.com`
- **Rede:** VirtualBox Rede Interna `labnet` (`192.168.100.0/24`)
- **Funções:** AD DS + DNS

> Nota de laboratório: a **Rede NAT** do VirtualBox não deixou as VMs comunicarem entre si. A solução que funcionou foi **Rede Interna** com o mesmo nome (`labnet`) nas duas VMs.

---

## Pré-requisitos

- Windows Server 2025 (Desktop Experience ou Core) numa VM
- Executar PowerShell **como Administrador**
- Política de execução que permita correr os scripts:
  ```powershell
  Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
  ```

---

## Como usar

```powershell
# 1. Rede (reinicia se mudar o nome do computador)
.\scripts\01-Network.ps1

# 2. Promover a DC (pede a palavra-passe DSRM; o servidor reinicia no fim)
.\scripts\02-Promote-DC.ps1

# 3. Estrutura — copia primeiro o modelo do CSV
Copy-Item .\data\users.example.csv .\data\users.csv
#    (edita data\users.csv com os teus utilizadores)
.\scripts\03-Structure.ps1

# 4. GPOs
.\scripts\04-GPOs.ps1

# 5. Partilhas e permissões NTFS por grupo
#    (precisa de um disco de dados; ajusta SharesRoot em config.psd1)
.\scripts\05-Shares.ps1

# 6. Perfis móveis (partilha oculta + isolamento + caminho de perfil)
.\scripts\06-Profiles.ps1

# 7. Delegação de controlo ao helpdesk
.\scripts\07-Delegation.ps1
#    depois: Add-ADGroupMember GRP-Helpdesk -Members <utilizador>
```

### Passo manual final (por segurança)

Depois de confirmares que entras com `LAB\bruno.admin`, desativa a conta
incorporada `Administrator`. Fica de fora do script de propósito: se a Fase 3
falhasse a meio, um script que já tivesse desativado a `Administrator` deixava-te
trancado fora do domínio.

```powershell
# Pela interface: AD Users and Computers > Users > Administrator > Disable Account
```

As fases 1 e 2 implicam reinícios — por isso são scripts separados, não um só. Cada script é **idempotente**: verifica se o objeto já existe antes de o criar, por isso podes correr duas vezes sem partir nada.

---

## Segurança

- O CSV real (`data/users.csv`) está no `.gitignore` e **nunca é versionado**, porque contém palavras-passe. O repositório só traz `users.example.csv`, com valores de exemplo.
- A palavra-passe DSRM é pedida em tempo de execução (`Read-Host -AsSecureString`) e nunca fica escrita em ficheiro.
- Permissões sempre a **grupos**, nunca a utilizadores individuais. Na Fase 5, a herança é desativada e os `Users` genéricos são removidos, para que só o grupo do departamento (com `Modify`) tenha acesso. `CREATOR OWNER` garante que cada pessoa fica dona do que cria.
- Na Fase 6, o NTFS dos perfis dá ao grupo apenas **"This folder only"** (cria a sua pasta, não entra nas dos outros); o isolamento real vem do `CREATOR OWNER`.
- Na Fase 7, o helpdesk recebe **só** o direito de repor passwords numa OU — princípio do menor privilégio. Não cria nem apaga contas, não é Domain Admin.

---

## Troubleshooting

Problemas reais que encontrei ao montar o laboratório à mão — e que vale a pena conhecer:

| Sintoma | Causa | Solução |
| --- | --- | --- |
| `No bootable medium found` | ISO errada (pacote de idiomas em vez da de instalação) | Usar a ISO `SERVER_EVAL` do Microsoft Evaluation Center |
| VMs não comunicam (ping falha, ARP vazio) | Rede NAT não liga VM a VM | Pôr as duas VMs em **Rede Interna** com o mesmo nome (`labnet`) |
| Login falha com "sign-in method isn't allowed" | **Caps Lock** ligado no ecrã de login | Desligar Caps Lock; usar `LAB\utilizador` |
| `Disable-ADAccount: Insufficient access rights` na conta Administrator | Proteção do Windows contra desativar a conta incorporada | Desativar pela interface gráfica (AD Users and Computers) |
| `New-SmbShare: Access is denied` (erro 5) | PowerShell sem elevação | Correr PowerShell **como Administrador** |
| Perfil móvel não aparece no servidor | Caminho não gravou, nome do share errado (`Perfis` vs `Perfis$`), ou sem sign-out limpo | Confirmar com `Get-ADUser -Properties ProfilePath`; o perfil só sobe no sign-out |
| Delegação não testa no servidor | Um utilizador normal não inicia sessão num DC | Testar a partir do cliente com `runas /user:lab\<helpdesk>` |
| Avisos no `dcdiag` logo após a promoção | Serviços ainda a inicializar no primeiro arranque | Esperar e correr `dcdiag /q` de novo passado algum tempo |

---

## Roadmap

- [x] Fase 5 — pastas partilhadas com permissões NTFS por grupo
- [x] Fase 6 — perfis móveis (roaming profiles) numa partilha oculta
- [x] Fase 7 — delegação de controlo (helpdesk que repõe passwords, sem ser admin)
- [ ] Fase 8 — quotas com FSRM
- [ ] Validação pós-execução (`dcdiag`, `net share`) automatizada
- [ ] Versão em DSC / configuração declarativa

---

## Contexto

Projeto desenvolvido no âmbito do estudo de administração de sistemas Windows Server (UC00633). O percurso de aprendizagem completo, módulo a módulo, está no repositório `sysadmin-journey`.
