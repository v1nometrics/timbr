# Decisões de Arquitetura (ADRs)

Uma decisão **Proposta** só passa a **Aceita** quando (a) aprovada na revisão de produto/arquitetura, ou (b) o experimento bloqueador indicado produz o resultado exigido.

| ADR | Decisão | Status | Depende de |
|---|---|---|---|
| [ADR-0001](ADR-0001-licenca.md) | Licença MPL-2.0 + DCO; GPL apenas como referência de estudo | **Aceito** | — |
| [ADR-0002](ADR-0002-plataforma-nativa.md) | App nativo Swift 6 + SwiftUI/AppKit; stack web só para docs, site e playground do design system | **Aceito** | — |
| [ADR-0003](ADR-0003-nucleo-dsp.md) | Núcleo DSP em `Float64` (`C++20 + Accelerate/vDSP`) com fronteira C ABI | **Aceito** (`E-06`) | E-06 |
| [ADR-0004](ADR-0004-captura-por-process-taps.md) | Captura por process taps; sem plug-in HAL no MVP | Aceito na direção (topologia fina por E-02/E-04) | E-02, E-04 |
| [ADR-0005](ADR-0005-piso-macos.md) | Piso de sistema: macOS 15; recursos de taps do macOS 26 usados quando disponíveis | Proposto (binários fixados em `macosx15.0`) | E-02 |
| [ADR-0006](ADR-0006-processo-do-motor.md) | Motor de áudio em processo auxiliar XPC separado da UI | Proposto | E-16 |
| [ADR-0007](ADR-0007-distribuicao.md) | Developer ID + notarização + Sparkle 2 + Homebrew cask | **Aceito** | — |
| [ADR-0008](ADR-0008-ia-propoe-dsp-decide.md) | IA só emite deltas tipados e validados; execução local primeiro | **Aceito** | — |
| [ADR-0009](ADR-0009-formato-de-presets.md) | Formato nativo JSON de intenção; EqualizerAPO ParametricEQ como intercâmbio | **Aceito** | — |
| [ADR-0010](ADR-0010-correcao-e-gosto.md) | Correção objetiva e Gosto subjetivo em camadas separadas | **Aceito** | — |
| [ADR-0011](ADR-0011-drivers-de-dispositivo.md) | Drivers de dispositivo plugáveis por capacidade, read-first | Aceito na direção | E-09 |
| [ADR-0012](ADR-0012-tokens-fonte-unica.md) | Tokens de design em fonte única (JSON) gerando Swift e CSS | **Aceito** | — |
| [ADR-0013](ADR-0013-superficies.md) | Notch como superfície primária + barra de menus condicional + janela Estúdio + Live Activity quando disponível | **Aceito** | E-12 |
| [ADR-0014](ADR-0014-nome-identidade-e-i18n.md) | Nome oficial `timbr`, alinhamento `v1torres.dev` e i18n PT/ES/EN na v1 (cor/símbolo atualizados por ADR-0016 e ADR-0025) | **Aceito** | — |
| [ADR-0015](ADR-0015-tipografia-de-sistema.md) | Tipografia de sistema SF Pro / SF Mono / New York no app; Geist só na web | **Aceito** | — |
| [ADR-0016](ADR-0016-identidade-acromatica.md) | Identidade acromática: sem cor de marca; ênfase por tinta; cor só semântica | **Aceito** | — |
| [ADR-0017](ADR-0017-mudo-a-prova-de-falha.md) | Mudo à prova de falha: `timbr-mute-keeper` segura apps mudos (e em 0 %) mesmo se o `timbr` morrer; emenda P2 só para o mudo | **Aceito** | — |
| [ADR-0018](ADR-0018-linha-do-tempo-busca-e-exportacao.md) | Linha do tempo do Observatório: paginação por cursor, busca FTS5 trigram, filtro e exportação CSV/JSON em fluxo | **Aceito** | — |
| [ADR-0019](ADR-0019-equalizador-de-4-5-10-bandas-e-peq-livre.md) | Equalizador de 4, 5 ou 10 bandas + PEQ livre sincronizado com a curva + "Resetar filtros" com desfazer | **Aceito** | — |
| [ADR-0020](ADR-0020-sons-do-sistema-nao-acordam-o-notch.md) | Sons curtos do sistema (alertas, cliques) não acordam o notch; continuam acessíveis no Mixer | **Aceito** | — |
| [ADR-0021](ADR-0021-notch-percebe-a-pausa-sem-esperar-o-macos.md) | O notch percebe a pausa sem esperar o macOS: debounce único, vigia de 250 ms e silêncio medido quando há tap | **Aceito** | — |
| [ADR-0022](ADR-0022-icone-do-app-notch-e-som.md) | Ícone intermediário: notch + som | **Substituído por [ADR-0025](ADR-0025-ilha-refinada-e-marca-sem-ponto.md)** | — |
| [ADR-0023](ADR-0023-tempo-de-escuta-e-volume-alto.md) | Tempo de escuta com fone e volume alto (regra 60/60), sem fingir decibéis; aviso no Observatório e no notch | **Aceito** | — |
| [ADR-0024](ADR-0024-feedback-por-email-local.md) | Feedback por e-mail, local e visível: o app só abre o cliente de e-mail com a mensagem pronta e contexto mínimo opcional | **Aceito** | — |
| [ADR-0025](ADR-0025-ilha-refinada-e-marca-sem-ponto.md) | Ícone definitivo *Ilha refinada* e marca `timbr` sem ponto | **Aceito** | — |
| [ADR-0026](ADR-0026-atualizacoes-github-releases.md) | Atualizações oficiais automáticas via GitHub Releases (`update-manifest.json` + SHA-256 + troca atômica), sem telemetria | **Aceito** | — |
| [ADR-0027](ADR-0027-luz-de-borda-e-concentricidade.md) | Notch continua preto absoluto, com luz de borda inferior enquanto aberto; lente nos controles e raios concêntricos (vidro sem translucidez) | **Aceito** | — |
| [ADR-0028](ADR-0028-abrir-ao-iniciar-sessao.md) | Abrir ao iniciar sessão pelo serviço nativo do macOS, com preferência reversível | **Aceito** | — |
