# ADR-0028 · Abrir ao iniciar sessão no Mac

- **Status** Aceito em 28 de dezembro de 2026.
- **Relacionados** [Superfícies](ADR-0013-superficies.md) e [Atualizações](ADR-0026-atualizacoes-github-releases.md).

## Contexto

O notch, os atalhos e o mixer dependem do processo principal. Quem reinicia o Mac precisa deles depois de entrar na própria conta. Quem sai do timbr deve poder mantê-lo fechado pelo resto da sessão.

## Decisão

Usar [SMAppService.mainApp](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp) para a conta atual. A Apple documenta a [abertura nos logins seguintes](https://developer.apple.com/documentation/servicemanagement/smappservice/register()). O app continua como acessório. Um evento de abertura como item de início suprime a introdução mesmo se o banco estiver indisponível.

A cópia instalada em `/Applications` ou `~/Applications` oferece a opção ligada no fim da introdução. Só registra ao concluir. Quem já concluiu a introdução recebe o padrão na primeira abertura normal da versão com o recurso. A execução pelo DMG, uma compilação em `dist` e as instâncias de revisão e teste ficam de fora.

O macOS mantém o estado efetivo. `timbr.loginItemConfigured` em `UserDefaults` registra apenas que a decisão inicial já ocorreu, inclusive quando a pessoa recusou ou já havia um registro no sistema. Limpar o histórico do Observatório, repetir a introdução e atualizar o app preservam essa decisão. Se alguém remover o item depois, o timbr só volta a registrá-lo por ação explícita.

O Estúdio consulta o estado ao exibir o controle, ao voltar ao app e depois de cada alteração. Em caso de aprovação pendente, oferece o [atalho nativo para Itens de Início](https://developer.apple.com/documentation/servicemanagement/smappservice/opensystemsettingsloginitems()). Em caso de erro, mostra o estado informado pelo sistema e permite tentar de novo.

## Alternativas e limites

Um agente separado com reinício automático poderia reabrir o timbr depois de **Sair**. Um arquivo de inicialização manual precisaria de manutenção própria. O registro do próprio app dispensa os dois. O macOS pode exibir uma notificação ou exigir aprovação. A assinatura das betas pode mudar entre versões. O controle mostra o que o sistema reconhece em cada cópia.

## Verificação

Os testes do motor simulam o serviço do sistema com preferências isoladas. Para o teste em um Mac, confira a cópia instalada em Itens de Início, desative pelo Estúdio, reabra e verifique que continua desligado. Ative novamente e verifique a remoção pelo macOS. Com o item ativo, saia da conta e entre outra vez. Verifique se o notch responde e se o Estúdio ficou fechado. Repita com o item desligado e sem restaurar janelas da sessão anterior.
