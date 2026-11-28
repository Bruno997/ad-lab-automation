# ad-lab-automation

Automatização, em PowerShell, de um laboratório de **Active Directory** em Windows Server 2025. O que normalmente se faz à mão, clicando durante horas no Server Manager, aqui reduz-se a correr quatro scripts por fases.

Montei este laboratório primeiro **manualmente**, para perceber cada passo (e cada erro). Depois automatizei-o — que é o que um administrador de sistemas faz no mundo real: não repete trabalho manual, escreve código que o repete por ele.

---

## O que faz

| Fase | Script | Ação |
| --- | --- | --- |
| 1 | `scripts/01-Network.ps1` | Nome do servidor, IP estático, DNS e fuso horário |
| 2 | `scripts/02-Promote-DC.ps1` | Instala AD DS e promove a controlador de domínio (novo bosque) |
| 3 | `scripts/03-Structure.ps1` | Cria OUs, grupos, a conta de administrador (`bruno.admin` em Domain Admins) e os utilizadores, a partir de um CSV |
| 4 | `scripts/04-GPOs.ps1` | Cria e liga uma GPO de segurança (bloquear USB numa OU) |

Toda a configuração (nomes, IPs, domínio, OUs) vive em [`config.psd1`](config.psd1), **separada do código**. Os utilizadores vêm de um **CSV**, separado dos scripts. Mudas os dados, não tocas na lógica.

---

## Arquitetura

Diagramas da rede e da estrutura do AD em [`docs/network-diagram.md`](docs/network-diagram.md).

- **Servidor:** `SRV-DC01` — `192.168.100.10` — `lab.qubholding.com`
- **Rede:** VirtualBox Rede NAT `LabNet` (`192.168.100.0/24`)
- **Funções:** AD DS + DNS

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

---

## Troubleshooting

Problemas reais que encontrei ao montar o laboratório à mão — e que vale a pena conhecer:

| Sintoma | Causa | Solução |
| --- | --- | --- |
| `No bootable medium found` | ISO errada (pacote de idiomas em vez da de instalação) | Usar a ISO `SERVER_EVAL` do Microsoft Evaluation Center |
| Login falha com "sign-in method isn't allowed" | **Caps Lock** ligado no ecrã de login | Desligar Caps Lock; usar `LAB\utilizador` |
| `Disable-ADAccount: Insufficient access rights` na conta Administrator | Proteção do Windows contra desativar a conta incorporada | Desativar pela interface gráfica (AD Users and Computers) |
| Avisos no `dcdiag` logo após a promoção | Serviços ainda a inicializar no primeiro arranque | Esperar e correr `dcdiag /q` de novo passado algum tempo |

---

## Roadmap

- [ ] Fase 5 — pastas partilhadas com permissões NTFS por grupo
- [ ] Fase 6 — quotas com FSRM
- [ ] Validação pós-execução (`dcdiag`, `net share`) automatizada
- [ ] Versão em DSC / configuração declarativa

---

## Contexto

Projeto desenvolvido no âmbito do estudo de administração de sistemas Windows Server (UC00633). O percurso de aprendizagem completo, módulo a módulo, está no repositório `sysadmin-journey`.
