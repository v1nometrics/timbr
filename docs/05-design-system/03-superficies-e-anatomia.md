# 03 · Superfícies e anatomia

> Implementação: `NotchOverlay.swift` (notch e pílula), `MenuBarPanel.swift` (barra de menus), `StudioWindow.swift` (Estúdio), `OnboardingWindow.swift` (Introdução). Regras de comportamento em `02-produto/especificacao-funcional.md §3`.

## 1. O notch

### 1.1 O preto (e o limite físico dele)

O preenchimento é `Color(.sRGB, 0, 0, 0, 1)`: zero absoluto, sem contorno, sem blur, sem transparência (lei L1). Só enquanto aberto: sombra preta em duas camadas e a luz de borda inferior (§1.2, ADR-0027).

**Limite do hardware, dito com honestidade.** O notch físico é um vazio sem pixels. A área que o timbr desenha ao redor dele são pixels de tela exibindo preto:

| Tela | O preto desenhado parece… | Por quê |
|---|---|---|
| **Liquid Retina (LCD IPS, MacBook Air)** | Levemente acinzentado ao lado do notch físico, em sala escura | O LCD não apaga a luz de fundo; o pixel preto deixa vazar luz (contraste ~1000:1). Nenhum software corrige isso. |
| **Liquid Retina XDR (mini-LED, MacBook Pro)** | Quase indistinguível | Zonas de escurecimento local apagam a luz de fundo, com halo leve perto de áreas claras |
| **OLED (MacBook Pro 2026)** | Idêntico | Pixel preto = pixel apagado |

O que está sob nosso controle, e foi corrigido na v2.0: (1) não existe mais contorno de 11% de branco, que era o que tornava a borda visível em qualquer tela; (2) o topo é reto e encosta na moldura, sem frestas da barra de menus entre a moldura e a forma; (3) os ombros côncavos continuam a curva do hardware; (4) em repouso não desenhamos nada, só o notch físico aparece.

### 1.2 Forma única que abre para os lados e para baixo

Estudamos o código dos apps de notch abertos mais usados: DynamicNotchKit (base de vários apps), boring.notch e NotchDrop. Todos usam o mesmo modelo, e é o que faz a forma ler como o notch crescendo:

```
 ╮ombro                                              ombro╭     ← borda da tela (y = 0)
 │  [ícone] Nome do app   ▓▓▓ câmera ▓▓▓   100 %  [mudo]  │     ← asas, na altura da barra de menus (H)
 │  ─────────────────────●──────────────                  │     ← corpo
 ╰────────────────────────────────────────────────────────╯     ← cantos contínuos
```

- **Uma forma só**, colada na borda da tela. Ela cresce para os lados e para baixo a partir do notch físico, nos dois eixos ao mesmo tempo.
- **Asas:** na altura da barra de menus, à esquerda e à direita da câmera, fica o conteúdo mais importante: quem toca (ícone e nome) e quanto (volume) ou para onde (saída). Abaixo fica o controle. É o mesmo arranjo do boring.notch aberto e das atividades compactas do DynamicNotchKit.
- **Ombros** côncavos no topo continuam a curva do hardware: 7 pt fechado, 14 pt aberto (os apps de referência usam 6 → 15/19 pt).
- **Sombra preta só enquanto aberto, em duas camadas:** contato (30%, raio 2, y 1), que desenha a borda sobre conteúdo claro, e ambiente (42%, raio 22, y 12), que levanta a ilha. Sobre conteúdo escuro a sombra some.
- **Luz de borda só enquanto aberto** (`glass.edgeLight`, ADR-0027): borda interna de 0,75 pt com intensidade zero na altura da barra de menus e máxima na base. Sobre um app totalmente preto é o que mostra onde a ilha termina; o topo e os ombros continuam fundidos ao hardware.
- **Concentricidade:** o rodapé do expandido usa chips de 28 pt (raio 14) a 14 pt da lateral e da base, dentro do canto de 28 pt. Asas, faders, linhas e hairlines compartilham a margem de 18 pt (o HUD, de asa estreita, usa 14 pt).

**Por que abandonamos o "pescoço" da v2.1.** Na v2.1 os estados abertos desciam apenas para baixo, sem tocar a barra, o que parecia um cartão pendurado em vez de o notch expandir naturalmente. O que resolve a disputa com os menus é separar os estados persistentes dos transitórios (§1.3 e §1.5), não deformar a geometria de abertura.

**Master (Geral):** o volume por app só faz sentido com o volume geral à mão. O expandido tem a faixa "Geral", depois das fontes e separada por uma linha, como o master de uma mesa: volume do hardware da saída e mudo.

- Se o master está mudo ou em 0%, a espiada mostra "Saída sem som" ou "Saída em 0%" com o botão "Ativar som".
- Aumentar o volume de um app, tirar um app do mudo ou subir o fader geral reativa o som da saída, como no macOS. Sem isso, os controles por app mexeriam sem produzir som.

**Regra das asas:** na altura da câmera só cabem itens curtos (ícone, uma palavra, um número). Nome de dispositivo, frase ou botão com texto nunca vão para a asa: o texto é cortado ou invade a área da câmera. Esses itens vão para a linha abaixo, onde há largura.

### 1.3 Orelhas medidas (divisão de espaço com a barra de menus)

`MenuBarSpace.freeEars` (`MenuBarSpaceEvaluator`) mede o espaço livre de cada lado do notch:
- **Barra de menus oculta (`!NSMenu.menuBarVisible()`):** se a barra não está visível num Mac com notch físico, os 44 pt de cada lado do entalhe ficam livres para as orelhas sem queixo.
- **Direita:** janelas de ícones de status (`CGWindowList`, camada 25) **e** menus do app em primeiro plano que ultrapassem a direita do notch (ex.: `Janela` / `Ajuda` no Chrome).
- **Esquerda:** menus do app em primeiro plano à esquerda do notch, via Acessibilidade (`AXMenuBar`). Sem Acessibilidade concedida (com barra visível), ambos os lados retornam `0`: nunca adivinhamos por cima dos menus de alguém.
- Orelha = espaço livre − 8 pt de respiro, limitada a 44 pt; abaixo de 26 pt, não há orelha.
- Remede ao trocar de app em primeiro plano, ao trocar de Space / sair de tela cheia (imediato + 0,15 / 0,45 / 0,85 s), ao entrar no compacto (síncrono) e a cada 0,5 s enquanto compacto.

**Regra bilateral invariante:** os ícones de app ficam **sempre à esquerda** e a marca harmônica 5-bar fica **sempre à direita** (em orelhas, espiada e expandido). Num Mac com **notch físico**, o estado **Compacto** persistente **nunca desce para abaixo de `H`** (sem queixo sobre abas do Chrome ou barras de janela): quando um dos lados não tem folga suficiente, o compacto se recolhe silenciosamente dentro do próprio hardware (`hiddenInNotch`), mantendo hover/clique no notch físico intactos. O **queixo** (+20 pt em pílula flutuante) fica restrito a telas sem notch físico (ou `--review-chin`):

| Espaço livre (Mac com notch) | 1 app tocando | 2+ apps tocando |
|---|---|---|
| Dois lados (esq ≥ 36 pt, dir ≥ 26 pt) | **Orelhas:** ícone à esquerda, marca 5-bar à direita | **Orelhas:** 2 logos lado a lado à esquerda, marca 5-bar à direita |
| Dois lados (esq 26–35 pt, dir ≥ 26 pt) | **Orelhas:** ícone à esquerda, marca 5-bar à direita | **Recolhido no notch (`H`):** sem invasão de `visibleFrame` |
| Só um lado livre ou nenhum livre (ex.: Chrome) | **Recolhido no notch (`H`):** sem queixo sobre abas/menus | **Recolhido no notch (`H`):** sem queixo sobre abas/menus |

### 1.4 Estados e medidas

`W` e `H` são a largura e a altura do notch físico.

| Estado | Largura | Altura total | Raio de baixo / ombro | Conteúdo |
|---|---|---|---|---|
| Repouso | W | H | 10 / 7 | nada desenhado (só o hardware); no hover aparece +5 pt de cada lado e +3 pt para baixo |
| Compacto | W + orelhas medidas (teto W + 2×44) | H (com notch físico) ou H + 20 (pílula sem notch) | 10 / 7 | Com ambas as orelhas livres: 1 app (ícone + marca 5-bar) ou 2+ apps (**2 logos** lado a lado + marca 5-bar). Se algum lado estiver ocupado (ex.: Chrome), **recolhe dentro do hardware (`H`)** sem descer queixo sobre as abas |
| HUD | W + 2 × 58 | H + 18 | 16 / 11 | asas: ícone e valor; queixo: barra de nível |
| Espiada | W + 2 × 128 | H + 44 (+ 34 por app listado abaixo) | 24 / 14 | **0 tocando:** controla a saída (ícone do dispositivo e "Saída" na asa esquerda; volume/mudo na direita; nome completo + fader de hardware abaixo). **1 tocando:** controla esse app nas asas (ícone, nome, volume, mudo) e fader abaixo (se VoIP protegido, mostra o controle da saída). **2+ tocando:** **Geral** (master) lidera nas asas e na faixa de hardware, seguido de hairline e de cada app tocando (até 4) em igualdade abaixo |
| Expandido | máx(W + 2 × 140, 464) | H + 8 + bloco principal (46 vazio / 102 com 1 app / 70 com Geral) + 34 por fonte + alerta 44 + rodapé 50 | 28 / 14 | **Regra unificada com a Espiada:** **0 tocando (sem recentes):** "Nada tocando · <dispositivo>" + fader de saída. **1 tocando:** esse app nas asas e foco (66 pt), outras recentes abaixo (até 3) e faixa **Geral** (36 pt). **2+ tocando (ou só pausados):** **Geral** lidera nas asas e no foco (volume/mudo de hardware), seguido por todas as fontes (até 4) em igualdade abaixo, sem duplicar a faixa Geral |

A janela tem **tamanho fixo** (cabe o maior estado) e nunca é redimensionada. Só a forma se move. Os cliques atravessam a janela fora da forma (`ignoresMouseEvents` atualizado a cada movimento do ponteiro enquanto aberta).

### 1.5 Interação

- **Abrir:** o hover sobre o notch (ou sobre as orelhas) faz o pop na hora. Se o ponteiro fica 150 ms, abre a espiada, com um toque háptico leve. Passar rápido pela barra não abre nada. Clique abre o expandido. Detecção por `NSTrackingArea`, sem polling.
- **Clicar:** como tocar na Dynamic Island.
  - Na espiada, clicar em qualquer lugar fora de um controle a transforma no expandido, com a mesma mola e o ícone viajando.
  - No expandido, clicar no nome de um app (na asa ou numa linha de fonte) traz esse app para a frente, ou o abre se ele foi fechado, e o notch se recolhe. Um realce suave no hover indica que o nome é clicável.
  - Clicar no notch fechado abre direto o expandido.
  - O painel aceita o primeiro clique: não é preciso "focar" antes.
- **Fechar acompanhando o ponteiro:** enquanto aberto, a distância do ponteiro até a forma dirige um progresso contínuo de 0 a 1 (espiada: 64 pt; expandido: 104 pt; **30 pt quando o ponteiro está na faixa da barra de menus**, para que ir até um menu coberto o libere quase na hora), com curva elástica. A forma encolhe em direção ao estado fechado, o conteúdo desfoca (até 6 pt) e some, e o ícone viaja de volta para a orelha, tudo em tempo real. Se o ponteiro volta, tudo volta. Passando o limite, fecha com a mola `notchClose`, partindo exatamente de onde estava (sem salto).
- **Expandido por clique ou atalho:** só passa a seguir o ponteiro depois que ele entra na forma uma vez; abrir pelo teclado não fecha sozinho.
- **Um único ícone principal viaja** entre orelha, espiada e expandido sempre que há exatamente **1 app tocando**; os blocos de conteúdo reservam o espaço dele. Com **2+ apps tocando** ou sem áudio ativo, tanto a espiada quanto o expandido são liderados pelo **Geral** neutro e o ícone do app recolhe suavemente de volta ao compacto para nunca colidir com o ícone do dispositivo; nunca há duas cópias se cruzando.
- Clique fora ou `Esc` fecham. O monitoramento de movimento só existe enquanto aberto (custo zero em repouso).

### 1.6 Personalização permitida

O notch é **sempre preto absoluto**: não há tema de notch claro nem degradê. Personalizações seguras: mostrar ou não a atividade nas orelhas; ocultar em tela cheia (ligado por padrão); usar só a barra de menus. Desde a ADR-0016 o conteúdo do notch é só branco e cinzas sobre preto; matiz só em avisos semânticos (âmbar, verde).

## 2. Barra de menus

**Visibilidade:** o ícone só aparece quando o notch não é a entrada do app: sem tela com notch, com o notch desligado, no modo só barra de menus, ou quando a pessoa liga a opção em Ajustes. Com o notch ativo, o próprio notch tem menu de contexto (clique direito: Abrir Estúdio, Ajustes…, ícone na barra de menus, Sair).

Painel de 348 pt num `NSPopover` ancorado ao `NSStatusItem` (`MenuBarIconController`; o `MenuBarExtra` do SwiftUI entrava em laço ao ser escondido), nas cores do Estúdio (claro ou escuro, conforme o sistema): marca, estado do caminho e saída, switch de processamento; até 5 fontes com fader; lista de saídas com taxa e ✓; botões Abrir Estúdio, A/B neutro e Sair. É o fallback universal (Mac sem notch, outro app de notch ativo, usuário de teclado).

## 3. Estúdio

```
┌────────────┬──────────────────────────────────────────────────────┐
│ ● ● ●      │ 01 — MIXER                                           │
│ timbr     │ Cada fonte no seu volume                [Ação]       │
│            │ Frase-resumo do caminho do sinal                     │
│ ▤ Mixer    │ ┌KPI┐ ┌KPI┐ ┌KPI┐ ┌KPI┐                              │
│ ∿ EQ       │ 01 Fontes de áudio ───────────────────────────────── │
│ ⌁ Observ.  │ ┌ lista em cartão com hairlines ──────────────────┐ │
│ APP        │ └──────────────────────────────────────────────────┘ │
│ ⚙ Ajustes  │ 02 Saídas …                                         │
│ ⓘ Sobre    │ 03 Entrada …                                        │
│ ─────────  │                                                      │
│ ● Caminho  │                                                      │
│ [Desligar] │                                                      │
└────────────┴──────────────────────────────────────────────────────┘
```

- Janela com conteúdo em tamanho total (`fullSizeContentView`), barra de título transparente; a barra lateral passa sob os semáforos. 1180×780 inicial, mínimo 980×640, posição lembrada.
- Barra lateral: marca, navegação (⌘1–5), bloco de estado no rodapé com o botão de desligar o processamento (⌥⌘B).
- Tema: Sistema, Claro ou Escuro (Ajustes). O notch não segue o tema.

| Página | Tarefa principal (acima da dobra) | Secundário (abaixo) |
|---|---|---|
| Mixer | KPIs + volumes por fonte | Saídas (padrão, espelho, atraso, impedância do M4), Entrada (microfone, mudo global, ducking) |
| Equalizador | Curva + métricas + Gosto (4 controles) ou Filtros (tabela Pro-Q) | Correção do fone · Comparar às cegas + treinador · Descreva o som (IA) |
| Observatório | Caminho do sinal com marcas de origem + KPIs medidos | Espectro real · driver do fone · Guardião · linha do tempo |
| Ajustes | Geral (início de sessão, idioma e tema) · Notch | Permissões · Navegadores · Atualizações · Dados |
| Sobre | Marca, propósito, código-fonte, apoiar | Versão, licença, motor, privacidade |

## 4. Introdução

Janela escura de 720×640 com barra de título transparente, quatro passos com indicador de progresso em cápsulas, sem decoração (os círculos "atmosféricos" da v1 foram removidos por parecerem template). O idioma usa `TSegmented` e os botões usam `TButtonStyle`. No último passo, o controle `TSwitch` de **Abrir ao iniciar sessão** aparece antes dos atalhos. O rodapé permanece visível durante a rolagem.

### Refinamentos de Console e Metrologia (`audiocn`)

- **Mixer (`01`) e `MenuBarPanel`:** cada faixa de fonte/aba/saída combina `TFader` com preenchimento de nível ao vivo translúcido (`liveMeterNorm`), marcas de escala (`scaleMarks`), leitura tabular em `%` e `dB` (`TdBReadout`) e botão de console `M` (`TChannelButton`). O cabeçalho do `MenuBarPanel` exibe o `MiniMeter` de 5 barras ao vivo ao lado da marca.
- **Equalizador (`02`):** a barra de metrologia abaixo da curva integra `TLevelMeter` (True Peak + LUFS Momentary + Peak Hold) e `TClipIndicator` clicável com latch; os 4 cartões de `Seu gosto` combinam dials rotativos bipolares `TKnob` (arco de 270° a partir de 12h) com `TFader` bipolar (`scaleMarks: [-6, -3, 0, 3, 6]`).
- **Observatório (`03`):** incorpora o monitor `TLCDDisplay` (`TRUE PEAK & LUFS RECORDER MONITOR`) com par estéreo `L`/`R` de `TLCDMeterRow` (32 blocos com quantização inteira), `TdBScale` logarítmica e `TClipIndicator`, seguido pelo `SpectrumView` com grade em dB/Hz e envelope tracejado de Peak Hold.
