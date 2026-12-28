# Imagens ilustradas: o que pedir ao Gemini

Este guia diz que imagens a app espera, com que nomes, e como devem vir para a mudança de cor (ADR-062) e as plantas (ADR-063) funcionarem.

As imagens vão para `app/assets/decor/`. A app encontra-as pelo nome, sem mexer no código. Enquanto uma faltar, vê-se o objeto desenhado em código, que também muda de cor. Podem por isso entrar uma a uma.

## Regras para todas as imagens

- PNG com fundo transparente. Se o Gemini só der fundo liso, pede magenta `#FF00FF`, que não existe em nenhum objeto, para ser recortado depois.
- Vista de cima, a direito, com o objeto inteiro e centrado. É a vista das 8 imagens que já existem.
- A forma do objeto segue o tamanho em células da tabela: um sofá de 3 por 1 é três vezes mais largo do que alto.
- Lado maior com 1024 pontos ou mais. A app reduz sozinha.
- Luz de cima e da esquerda, igual em todas. Sem sombra no chão, porque o objeto roda.
- Cada parte que muda de cor deve ter **uma só cor lisa de origem**, com as sombras e os brilhos por cima. Sem padrões, a não ser que o padrão seja outra parte.
- Cores bem diferentes entre partes vizinhas (tecido verde e almofada âmbar, por exemplo). Torna as máscaras certas.
- Nada copiado de The Sims nem de outras marcas.

## Máscaras

Uma máscara diz que pontos pertencem a uma parte: branco é a parte, preto é o resto. Tem o mesmo enquadramento da imagem e o nome dela, com a parte no fim: `sofa_2.png` tem `sofa_2.mask.fabric.png` e `sofa_2.mask.cushions.png`.

Há duas maneiras de as ter:

1. **Fazê-las a partir da imagem final (recomendada).** Pede-se ao Gemini só a imagem, com as partes em cores lisas e diferentes, e recorta-se cada parte pela cor. Ficam alinhadas ao ponto.
2. **Pedi-las ao Gemini.** «Mantém exatamente o mesmo enquadramento e pinta de branco só o tecido do sofá e de preto tudo o resto, sem sombras nem cinzentos.» O risco é a máscara sair um pouco ao lado da imagem e deixar uma orla da cor antiga.

Uma parte escolhida sem máscara não estraga nada: a app volta ao desenho em código desse objeto.

## Móveis e outros objetos

São 36 e já estão todos no repositório, com as máscaras.

| Objeto | Células (largura por altura) | Ficheiro | Imagem | Partes que precisam de máscara |
|---|---|---|---|---|
| Sofá | 3 por 1 | `sofa_2.png` | no repositório | tecido (`fabric`), almofadas (`cushions`) |
| Poltrona | 1 por 1 | `armchair.png` | no repositório | tecido (`fabric`), almofadas (`cushions`) |
| Mesa de centro | 2 por 1 | `coffee_table.png` | no repositório | madeira (`wood`) |
| Móvel de televisão | 2 por 1 | `tv_stand.png` | no repositório | madeira (`wood`) |
| Estante | 2 por 1 | `bookshelf.png` | no repositório | madeira (`wood`) |
| Tapete redondo | 2 por 2 | `rug_round.png` | no repositório | tecido (`fabric`), pormenor (`accent`) |
| Mesa de jantar | 2 por 2 | `dining_table.png` | no repositório | madeira (`wood`), assento (`seat`) |
| Cadeira | 1 por 1 | `chair.png` | no repositório | madeira (`wood`), assento (`seat`) |
| Fogão | 1 por 1 | `stove.png` | no repositório | corpo (`body`) |
| Bancada | 2 por 1 | `counter.png` | no repositório | corpo (`body`) |
| Lava-louça | 1 por 1 | `sink_kitchen.png` | no repositório | corpo (`body`) |
| Frigorífico | 1 por 1 | `fridge.png` | no repositório | corpo (`body`) |
| Máquina de lavar loiça | 1 por 1 | `dishwasher.png` | no repositório | corpo (`body`) |
| Cama de casal | 2 por 3 | `bed_double.png` | no repositório | tecido (`fabric`), almofadas (`cushions`), cabeceira (`headboard`), madeira (`wood`) |
| Cama de solteiro | 1 por 2 | `bed_single.png` | no repositório | tecido (`fabric`), almofadas (`cushions`), cabeceira (`headboard`), madeira (`wood`) |
| Mesa de cabeceira | 1 por 1 | `nightstand.png` | no repositório | madeira (`wood`) |
| Roupeiro | 2 por 1 | `wardrobe.png` | no repositório | corpo (`body`) |
| Banheira | 2 por 1 | `bathtub.png` | no repositório | corpo (`body`) |
| Chuveiro | 1 por 1 | `shower.png` | no repositório | corpo (`body`) |
| Sanita | 1 por 1 | `toilet.png` | no repositório | corpo (`body`) |
| Lavatório | 1 por 1 | `basin.png` | no repositório | corpo (`body`) |
| Máquina de lavar roupa | 1 por 1 | `washer.png` | no repositório | corpo (`body`) |
| Cesto da roupa | 1 por 1 | `laundry_basket.png` | no repositório | madeira (`wood`) |
| Secretária | 2 por 1 | `desk.png` | no repositório | madeira (`wood`) |
| Cadeira de escritório | 1 por 1 | `office_chair.png` | no repositório | assento (`seat`) |
| Arquivo | 1 por 1 | `filing_cabinet.png` | no repositório | corpo (`body`) |
| Candeeiro de pé | 1 por 1 | `floor_lamp.png` | no repositório | tecido (`fabric`) |
| Cabide de pé | 1 por 1 | `coat_rack.png` | no repositório | madeira (`wood`), tecido (`fabric`) |
| Carro | 2 por 3 | `car.png` | no repositório | corpo (`body`) |
| Bancada de oficina | 2 por 1 | `workbench.png` | no repositório | madeira (`wood`) |
| Caixa de ferramentas | 1 por 1 | `toolbox.png` | no repositório | corpo (`body`) |
| Bicicleta | 1 por 2 | `bicycle.png` | no repositório | corpo (`body`) |
| Estante metálica | 2 por 1 | `metal_shelf.png` | no repositório | corpo (`body`) |
| Armário metálico | 2 por 1 | `metal_cabinet.png` | no repositório | corpo (`body`) |
| Palete | 2 por 2 | `pallet.png` | no repositório | madeira (`wood`) |
| Carro de carga | 1 por 2 | `hand_truck.png` | no repositório | corpo (`body`) |

O que não é uma parte fica sempre como está: vidros, metais, livros, pratos, rodas.

## Plantas

São 16 espécies, cada uma com duas imagens: verde e esplendorosa, e murcha. As 32 já estão no repositório. O tamanho (jovem, médio ou grande) faz-se por escala, sem mais imagens.

- As duas imagens de uma espécie têm **o mesmo vaso, no mesmo sítio e do mesmo tamanho**. Só a folhagem muda.
- A murcha tem folhas caídas e menos folhas, em verde seco e palha. A forma tem de se distinguir da verde sem depender da cor.
- **O vaso tem de se ver bem.** Na planta que já existe as folhas tapam quase todo o vaso e a cor nova mal se nota. Pede um vaso redondo com a borda à vista.
- O vaso vem em âmbar liso, sem desenhos, e a planta não toca nas margens.
- Têm duas máscaras: a do vaso, `<nome>.green.mask.pot.png`, e a da terra que se vê, `<nome>.green.mask.soil.png`. O mesmo para `wilted`.
- As pedras brancas (ADR-065) desenham-se em código, só onde a máscara da terra é branca.
- Por melhorar: em `plant_pot.green.png` as folhas tapam quase todo o vaso e a cor nova mal se nota.

| Planta | Células | Verde | Imagem | Murcha | Imagem |
|---|---|---|---|---|---|
| Planta | 1 por 1 | `plant_pot.green.png` | no repositório | `plant_pot.wilted.png` | no repositório |
| Floreira | 2 por 1 | `planter.green.png` | no repositório | `planter.wilted.png` | no repositório |
| Monstera | 1 por 1 | `plant_monstera.green.png` | no repositório | `plant_monstera.wilted.png` | no repositório |
| Ficus | 1 por 1 | `plant_ficus.green.png` | no repositório | `plant_ficus.wilted.png` | no repositório |
| Sansevéria | 1 por 1 | `plant_snake.green.png` | no repositório | `plant_snake.wilted.png` | no repositório |
| Feto | 1 por 1 | `plant_fern.green.png` | no repositório | `plant_fern.wilted.png` | no repositório |
| Palmeira | 1 por 1 | `plant_palm.green.png` | no repositório | `plant_palm.wilted.png` | no repositório |
| Cato | 1 por 1 | `plant_cactus.green.png` | no repositório | `plant_cactus.wilted.png` | no repositório |
| Suculenta | 1 por 1 | `plant_succulent.green.png` | no repositório | `plant_succulent.wilted.png` | no repositório |
| Aloé vera | 1 por 1 | `plant_aloe.green.png` | no repositório | `plant_aloe.wilted.png` | no repositório |
| Lírio da paz | 1 por 1 | `plant_peace_lily.green.png` | no repositório | `plant_peace_lily.wilted.png` | no repositório |
| Orquídea | 1 por 1 | `plant_orchid.green.png` | no repositório | `plant_orchid.wilted.png` | no repositório |
| Lavanda | 1 por 1 | `plant_lavender.green.png` | no repositório | `plant_lavender.wilted.png` | no repositório |
| Manjerico | 1 por 1 | `plant_basil.green.png` | no repositório | `plant_basil.wilted.png` | no repositório |
| Oliveira | 1 por 1 | `plant_olive.green.png` | no repositório | `plant_olive.wilted.png` | no repositório |
| Limoeiro | 1 por 1 | `plant_lemon.green.png` | no repositório | `plant_lemon.wilted.png` | no repositório |

## Como preparar as imagens

Os ficheiros do Gemini vêm em fundo magenta. `app/tool/decor/` tem o script do Codex, que recorta o fundo, faz as máscaras pela cor e reduz o peso.

## Avatares

As peças estão em `app/assets/avatars/`. `pecas.json` diz onde cada uma assenta, numa tela de 832 por 1248, e que partes mudam de cor. São geradas por `app/tool/avatars/preparar_pecas_avatar.py`.

- Uma peça de uma só cor não precisa de máscara. As outras têm `<peça>.mask.<parte>.png`.
- As peças têm de vir sem corpo por trás e todas com o mesmo enquadramento.
- Pele, fivelas, solas e lentes ficam fora das máscaras.

### Peças que ainda pedem ilustração

Hoje são provisórias, derivadas de outras ou modeladas em código. Uma ilustração com o mesmo nome toma o lugar delas.

| Grupo | Peças |
|---|---|
| Cabelo e barba | rastas (`cabelo-6`), franja (`cabelo-7`), careca lateral (`cabelo-8`), bigode (`barba-2`), barba cheia (`barba-3`) |
| Roupa | casaco (`casaco-1`), colete (`casaco-2`), peitilho das jardineiras (`peitilho`), vestido (usa `saia` e `tshirt`), sandálias (`calcado-3`) |
| Cabeça | hijab (`cabeca-1`), turbante (`cabeca-2`), chapéu (`cabeca-3`) |
| Acessórios e apoios | brincos, mochila (`mochila-saco` e `mochila-alcas`), bengala, aparelhos auditivos (`aparelho-1` e `aparelho-2`) |

Sem peça nenhuma, só com o desenho em código: cães, gatos, pose sentada e cadeira de rodas.
