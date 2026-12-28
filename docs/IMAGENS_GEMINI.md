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

São 36. Já há imagem de 7 (por pôr no repositório) e faltam 29.

| Objeto | Células (largura por altura) | Ficheiro | Imagem | Partes que precisam de máscara |
|---|---|---|---|---|
| Sofá | 3 por 1 | `sofa_2.png` | já desenhada | tecido (`fabric`), almofadas (`cushions`) |
| Poltrona | 1 por 1 | `armchair.png` | já desenhada | tecido (`fabric`), almofadas (`cushions`) |
| Mesa de centro | 2 por 1 | `coffee_table.png` | já desenhada | madeira (`wood`) |
| Móvel de televisão | 2 por 1 | `tv_stand.png` | falta | madeira (`wood`) |
| Estante | 2 por 1 | `bookshelf.png` | falta | madeira (`wood`) |
| Tapete redondo | 2 por 2 | `rug_round.png` | já desenhada | tecido (`fabric`), pormenor (`accent`) |
| Mesa de jantar | 2 por 2 | `dining_table.png` | já desenhada | madeira (`wood`), assento (`seat`) |
| Cadeira | 1 por 1 | `chair.png` | falta | madeira (`wood`), assento (`seat`) |
| Fogão | 1 por 1 | `stove.png` | falta | corpo (`body`) |
| Bancada | 2 por 1 | `counter.png` | falta | corpo (`body`) |
| Lava-louça | 1 por 1 | `sink_kitchen.png` | falta | corpo (`body`) |
| Frigorífico | 1 por 1 | `fridge.png` | falta | corpo (`body`) |
| Máquina de lavar loiça | 1 por 1 | `dishwasher.png` | falta | corpo (`body`) |
| Cama de casal | 2 por 3 | `bed_double.png` | já desenhada | tecido (`fabric`), almofadas (`cushions`), cabeceira (`headboard`), madeira (`wood`) |
| Cama de solteiro | 1 por 2 | `bed_single.png` | falta | tecido (`fabric`), almofadas (`cushions`), cabeceira (`headboard`), madeira (`wood`) |
| Mesa de cabeceira | 1 por 1 | `nightstand.png` | falta | madeira (`wood`) |
| Roupeiro | 2 por 1 | `wardrobe.png` | falta | corpo (`body`) |
| Banheira | 2 por 1 | `bathtub.png` | falta | corpo (`body`) |
| Chuveiro | 1 por 1 | `shower.png` | falta | corpo (`body`) |
| Sanita | 1 por 1 | `toilet.png` | falta | corpo (`body`) |
| Lavatório | 1 por 1 | `basin.png` | falta | corpo (`body`) |
| Máquina de lavar roupa | 1 por 1 | `washer.png` | falta | corpo (`body`) |
| Cesto da roupa | 1 por 1 | `laundry_basket.png` | falta | madeira (`wood`) |
| Secretária | 2 por 1 | `desk.png` | falta | madeira (`wood`) |
| Cadeira de escritório | 1 por 1 | `office_chair.png` | falta | assento (`seat`) |
| Arquivo | 1 por 1 | `filing_cabinet.png` | falta | corpo (`body`) |
| Candeeiro de pé | 1 por 1 | `floor_lamp.png` | falta | tecido (`fabric`) |
| Cabide de pé | 1 por 1 | `coat_rack.png` | falta | madeira (`wood`), tecido (`fabric`) |
| Carro | 2 por 3 | `car.png` | já desenhada | corpo (`body`) |
| Bancada de oficina | 2 por 1 | `workbench.png` | falta | madeira (`wood`) |
| Caixa de ferramentas | 1 por 1 | `toolbox.png` | falta | corpo (`body`) |
| Bicicleta | 1 por 2 | `bicycle.png` | falta | corpo (`body`) |
| Estante metálica | 2 por 1 | `metal_shelf.png` | falta | corpo (`body`) |
| Armário metálico | 2 por 1 | `metal_cabinet.png` | falta | corpo (`body`) |
| Palete | 2 por 2 | `pallet.png` | falta | madeira (`wood`) |
| Carro de carga | 1 por 2 | `hand_truck.png` | falta | corpo (`body`) |

O que não é uma parte fica sempre como está: vidros, metais, livros, pratos, rodas.

## Plantas

São 16 espécies, cada uma com duas imagens: verde e esplendorosa, e murcha. Já há 1 das 32 e faltam 31. O tamanho (jovem, médio ou grande) faz-se por escala, sem mais imagens.

- As duas imagens de uma espécie têm **o mesmo vaso, no mesmo sítio e do mesmo tamanho**. Só a folhagem muda.
- A murcha tem folhas caídas e menos folhas, em verde seco e palha. A forma tem de se distinguir da verde sem depender da cor.
- **O vaso tem de se ver bem.** Na planta que já existe as folhas tapam quase todo o vaso e a cor nova mal se nota. Pede um vaso redondo com a borda à vista.
- O vaso vem em âmbar liso, sem desenhos, e a planta não toca nas margens.
- A única máscara é a do vaso: `<nome>.green.mask.pot.png` e `<nome>.wilted.mask.pot.png`.

| Planta | Células | Verde | Imagem | Murcha | Imagem |
|---|---|---|---|---|---|
| Planta | 1 por 1 | `plant_pot.green.png` | já desenhada | `plant_pot.wilted.png` | falta |
| Floreira | 2 por 1 | `planter.green.png` | falta | `planter.wilted.png` | falta |
| Monstera | 1 por 1 | `plant_monstera.green.png` | falta | `plant_monstera.wilted.png` | falta |
| Ficus | 1 por 1 | `plant_ficus.green.png` | falta | `plant_ficus.wilted.png` | falta |
| Sansevéria | 1 por 1 | `plant_snake.green.png` | falta | `plant_snake.wilted.png` | falta |
| Feto | 1 por 1 | `plant_fern.green.png` | falta | `plant_fern.wilted.png` | falta |
| Palmeira | 1 por 1 | `plant_palm.green.png` | falta | `plant_palm.wilted.png` | falta |
| Cato | 1 por 1 | `plant_cactus.green.png` | falta | `plant_cactus.wilted.png` | falta |
| Suculenta | 1 por 1 | `plant_succulent.green.png` | falta | `plant_succulent.wilted.png` | falta |
| Aloé vera | 1 por 1 | `plant_aloe.green.png` | falta | `plant_aloe.wilted.png` | falta |
| Lírio da paz | 1 por 1 | `plant_peace_lily.green.png` | falta | `plant_peace_lily.wilted.png` | falta |
| Orquídea | 1 por 1 | `plant_orchid.green.png` | falta | `plant_orchid.wilted.png` | falta |
| Lavanda | 1 por 1 | `plant_lavender.green.png` | falta | `plant_lavender.wilted.png` | falta |
| Manjerico | 1 por 1 | `plant_basil.green.png` | falta | `plant_basil.wilted.png` | falta |
| Oliveira | 1 por 1 | `plant_olive.green.png` | falta | `plant_olive.wilted.png` | falta |
| Limoeiro | 1 por 1 | `plant_lemon.green.png` | falta | `plant_lemon.wilted.png` | falta |

## Avatares

O editor está no [PR de avatares](https://github.com/fgbernardes/lumina/pull/60) e não foi alterado. As peças podem usar a mesma lógica: `loadRecolored`, em `app/lib/shared/recolor/recolor_image.dart`, recebe a imagem e, para cada máscara, a cor nova. Experimentada com a camisola azul, resulta bem.

- Cada peça (cabelo, barba, camisa, saia, calções, botas, cachecol, óculos) precisa de uma imagem e de uma máscara por parte. Numa peça de uma só parte, a máscara é a silhueta.
- Pele, fivelas, solas e lentes ficam fora das máscaras.
- As peças têm de vir sem corpo por trás. Na camisola atual ainda se veem restos do pescoço e das mãos.
