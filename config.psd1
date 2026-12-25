@{
    # ==========================================================================
    # Configuracao central do laboratorio.
    # Os dados vivem aqui, separados da logica dos scripts.
    # Muda estes valores e todo o laboratorio se adapta, sem tocar no codigo.
    # ==========================================================================

    # --- Identidade do servidor ---
    ComputerName = 'SRV-DC01'

    # --- Fuso horario (nome interno do Windows; "GMT Standard Time" = Lisboa) ---
    TimeZone = 'GMT Standard Time'

    # --- Rede ---
    InterfaceAlias = 'Ethernet'
    IPAddress      = '192.168.100.10'
    PrefixLength   = 24
    Gateway        = '192.168.100.1'
    # DNS aponta para o proprio servidor depois da promocao a DC.
    DnsServer      = '127.0.0.1'
    # Reencaminhador: para onde o DC envia pedidos de DNS externos.
    Forwarder      = '192.168.100.1'

    # --- Dominio Active Directory ---
    DomainName   = 'lab.qubholding.com'
    NetbiosName  = 'LAB'

    # --- Estrutura de OUs (criadas dentro da OU raiz) ---
    RootOU = 'QUB'
    SubOUs = @('Admins', 'Utilizadores', 'Grupos', 'Computadores')

    # --- Grupos de seguranca (criados na OU Grupos) ---
    Groups = @('GRP-RH', 'GRP-Financas')

    # --- Partilhas e permissoes (Fase 5) ---
    # Pasta raiz onde vivem as pastas de departamento, no disco de dados.
    # No lab ficou em F: (a letra D estava ocupada pelo CD das Guest Additions).
    SharesRoot = 'F:\Partilhas'
    # Cada partilha: nome (= nome do share SMB) e o grupo que recebe Modify no NTFS.
    Shares = @(
        @{ Name = 'RH';       Group = 'GRP-RH' }
        @{ Name = 'Financas'; Group = 'GRP-Financas' }
    )

    # --- Perfis moveis (Fase 6) ---
    ProfilesPath  = 'F:\Perfis'   # pasta dos perfis no disco de dados
    ProfilesShare = 'Perfis$'     # partilha OCULTA (o $ final esconde-a na rede)
    ProfilesGroup = 'GRP-RH'      # grupo cujos membros usam perfil movel

    # --- Delegacao (Fase 7) ---
    HelpdeskGroup = 'GRP-Helpdesk' # grupo que recebe o poder de repor passwords
    DelegationOU  = 'Utilizadores' # OU (dentro da raiz) onde o helpdesk atua
}
