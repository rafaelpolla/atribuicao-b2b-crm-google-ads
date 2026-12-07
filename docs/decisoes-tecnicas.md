**Português** · **[English](en/technical-decisions.md)**

# Decisões técnicas

Cada regra abaixo resolve um problema concreto de um ponto do ciclo.

## Site → CRM: preservar o primeiro contato

| Decisão | Motivo |
|---|---|
| Cookies first-party de domínio amplo, 30 dias | A v1 lia `sessionStorage`/`localStorage` página a página e perdia a origem ao trocar de página, sessão ou subdomínio. |
| Gravação só após consentimento | LGPD. Sem aceite, os valores ficam em memória e servem apenas à página da conversão. |
| GCLID define a origem como Google Ads | O GCLID é a prova de clique em anúncio; prevalece sobre UTMs incompletas. |
| Sem UTM + referrer do Google = orgânico | Corrige o erro antigo que contava todo tráfego do Google como mídia paga. |
| Decorar links e a URL copiada | O prospect B2B navega entre domínios e compartilha links internamente. |
| Origens protegidas no HTML | Formulários com origem fixa (ex.: indicação de parceiro) não podem ser sobrescritos pelo script. |
| Fallback por Beacon API | O envio ao CRM é um POST cross-origin sem resposta legível; a cópia garante que nenhum lead se perca. |

## Ciclo B2B × janela do Google

| Decisão | Motivo |
|---|---|
| Janela de 85 dias, até D-1 | O Google aceita conversões até 90 dias após o clique; 5 dias de folga absorvem atrasos de sincronização. |
| Conversão até 89 dias após o lead | Se o GCLID já expirou, a linha não seria aceita. |
| Horário fixo 23:59:59 -03:00 | O CRM só tem a data. Fixar o fim do dia garante que a conversão fique depois de qualquer clique do mesmo dia. |
| Valor anual (recorrente × 12) só na venda | Lances por valor precisam de valor comparável entre contratos; o lead qualificado vai sem valor. |
| Lead qualificado conta uma vez; venda conta todas | Um lead vira no máximo uma oportunidade; uma conta pode fechar mais de um contrato. |

## Qualidade e correspondência

| Decisão | Motivo |
|---|---|
| Sem filtro de origem nas conversões | O filtro "origem = Google Ads" era um filtro de GCLID disfarçado: quem clicou mas perdeu o parâmetro ficava de fora. O Google só atribui quando encontra um clique, então leads orgânicos não geram falso positivo. |
| Limpeza do GCLID | Descarta vazios, `null`, `undefined`, valores de teste e textos curtos que quebram a importação. |
| E-mail validado por regex, telefone em E.164 | Padrão exigido para a correspondência com contas Google. |
| Gmail sem pontos antes do @ (listas) | O Google ignora esses pontos; normalizar aumenta a correspondência. |
| Uma linha por oportunidade | Oportunidades com vários leads: prioriza o lead com GCLID e, entre eles, o mais antigo (primeiro contato). |
| Linha só com ao menos um identificador | Evita linhas que o Google rejeitaria. |

## Vendas → mídia: públicos a partir dos motivos

| Decisão | Motivo |
|---|---|
| Tabela de classificação de motivos (exclusão / reativação / neutro) | Traduz a linguagem do comercial em uso de mídia, editável sem mexer nas views. |
| Prioridade por pessoa: cliente > ativo > motivo mais recente | Nunca excluir quem ainda está em negociação; a classe final reflete o último desfecho. |
| Motivo não mapeado = neutro | Falha segura: um motivo novo não exclui ninguém por engano. |
| Motivo vazio = exclusão | Decisão de negócio; reforça o preenchimento do campo pelo comercial. |
| Exclusão com duração de 90 dias | O Data Manager só adiciona pessoas; a expiração faz a lista se renovar sozinha. |
| Duas cadeias de views independentes | As listas antigas (clientes, qualificados) continuam estáveis enquanto a classificação por motivo evolui. |
