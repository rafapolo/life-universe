# Life Universe

O Jogo da Vida de Conway com zoom infinito: cada célula é um [OTCA metapixel](https://conwaylife.com/wiki/OTCA_metapixel) de 2048×2048 células que, por sua vez, roda o próprio Jogo da Vida. O zoom continua para dentro e para fora sem fim.

**Demo:** https://rafapolo.github.io/life-universe/

Baseado em **[Life Universe](https://oimo.io/works/life/)**, de [saharan](https://github.com/saharan) ([código original](https://github.com/saharan/works/tree/main/life), licença MIT). Este fork deixa o projeto compilável de forma independente e traz algumas correções e otimizações.

## Controles

- **Roda do mouse / pinça:** zoom
- **Arrastar:** mover a câmera
- **Barra inferior:** velocidade da simulação (de ×0.0001 a ×65536)

## O que mudou em relação ao original

**Build**
- O original depende de `../Pot`, `../Muun` e `../Std`, que não estão no repositório (ficam no `.gitignore`). Aqui elas entram como submódulo ([saharan/haxelibs](https://github.com/saharan/haxelibs)), então o projeto compila sozinho.
- O `main.js` compilado fica em `docs/` e é servido direto pelo GitHub Pages.

**Correções**
- Se um PNG de dados falhasse ao carregar, a página ficava presa em "Loading..." para sempre, porque o erro era engolido. Agora a mensagem aparece na tela, e também quando o WebGL 2 não está disponível.
- Falhas HTTP (404 etc.) ao buscar os PNGs agora são detectadas.
- Remoção da referência a um elemento `#text` inexistente; `<!doctype html>` adicionado.

**Otimizações** (medido em Chromium/Apple M4, 1280×800 @2x)
- **Prerender dos tiles de topo em cache.** Antes, a textura de até `16·512 × 16·512` px era re-renderizada na GPU a cada frame. Agora só re-renderiza quando os índices dos tiles visíveis ou o tamanho da grade mudam. Durante o zoom, o cache acerta em ~95% dos frames.
- **Dados de animação sem alocação.** Antes eram 4 chamadas a `restoreFrame` por frame (65 mil itens em arrays novos) e upload de 256 KB. Agora escreve direto no `Uint32Array`, envia só o quarto da textura que o shader lê e pula tudo quando o frame da animação não mudou.
- **Texto da velocidade** só é rasterizado e enviado à GPU quando o valor muda.
- **`trace` removido do build** (`-D no-traces`): vários chamavam `Level.toString()`, que percorre a cadeia inteira de níveis, e essa cadeia cresce a cada zoom.
- **Textura do grafo** montada direto em `Uint32Array`, em vez de ~8 milhões de `push` em um array JS.

| por frame | original | este fork |
|---|---|---|
| `update` (CPU) | ~0,32 ms | ~0,02 ms |
| `draw` (CPU+GPU), durante zoom | ~6,6 ms | ~4,1 ms |
| `draw` (CPU+GPU), parado | ~6,3 ms | ~4,9 ms |

O que sobra do `draw` é essencialmente o fragment shader principal em tela cheia.

## Compilar

Requer [Haxe](https://haxe.org) 4.3+.

```sh
git clone --recurse-submodules https://github.com/rafapolo/life-universe.git
cd life-universe
haxelib install format
haxelib git hgsl https://github.com/saharan/HGSL.git
haxe build.hxml            # gera docs/main.js
cd docs && python3 -m http.server 8765
```

Abra http://localhost:8765. A página precisa ser servida por HTTP: abrir `index.html` como arquivo não funciona, porque os dados são carregados com `fetch`.

`build generator.hxml` e `build compress.hxml` são as ferramentas originais que geram os PNGs de dados (`graph.png`, `anim.png`, `loc.png`); não é preciso rodá-las.

## Licença

MIT. Copyright (c) 2023 saharan, veja [LICENSE](LICENSE).
