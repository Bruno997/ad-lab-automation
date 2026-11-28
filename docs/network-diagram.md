# Arquitetura do laboratório

```mermaid
flowchart TB
    Host["macOS (VirtualBox)"]
    subgraph LabNet["Rede NAT - LabNet 192.168.100.0/24"]
        DC["SRV-DC01<br/>192.168.100.10<br/>AD DS + DNS<br/>lab.qubholding.com"]
        Client["Cliente Windows 11<br/>DHCP / membro do domínio"]
    end
    Host --> LabNet
    Client -->|autenticação / DNS| DC
    DC -->|forwarder 192.168.100.1| Internet(("Internet"))
```

## Estrutura do Active Directory

```mermaid
flowchart TB
    Domain["lab.qubholding.com"]
    Domain --> QUB["OU: QUB"]
    QUB --> Admins["OU: Admins<br/>(bruno.admin)"]
    QUB --> Users["OU: Utilizadores<br/>(ana.rh, joao.fin, rita.fin)"]
    QUB --> Groups["OU: Grupos<br/>(GRP-RH, GRP-Financas)"]
    QUB --> Computers["OU: Computadores"]
```
