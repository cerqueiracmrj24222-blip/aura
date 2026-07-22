# Van blox 🎨

**Van blox** é um jogo de Roblox ambientado em uma área minimalista toda
branca. No menu, você clica em um botão e uma transição suave revela a
**Tela dos Pioneiros**: um quadro gigante com **1.000.000 de pixels**
(1000 × 1000). Cada pixel pode ser comprado por **1 Robux** e pintado com
qualquer cor da paleta. Quem comprou um pixel pode repintá-lo de graça
quando quiser.

O nome do jogo aparece no título do menu e é configurado em
`Config.GAME_NAME` (`src/shared/Config.luau`). Ao publicar, use **Van blox**
também como nome da experiência no Roblox.

O jogo já nasce preparado para **várias telas**: a Tela dos Pioneiros é a
primeira, e as próximas aparecem no menu como "Em breve" até você habilitá-las.

## Como funciona por dentro

| Parte | Técnica |
| --- | --- |
| 1 milhão de pixels | Uma única `EditableImage` de 1000×1000 exibida em `SurfaceGui` (usar 1 milhão de Parts seria impossível) |
| Compra por 1 Robux | Developer Product + `ProcessReceipt` com sistema de créditos — o jogador **nunca perde Robux**, mesmo se o pixel escolhido for tomado por outra pessoa durante a compra |
| Persistência | DataStore em chunks de 100×100 pixels (100 chunks por tela) |
| Vários servidores | `MessagingService` sincroniza pixels pintados entre servidores em tempo real |
| Interação | Scroll = zoom até o pixel, arrastar com botão direito = mover a vista, clique = selecionar pixel |

## Estrutura

```
tela-dos-pioneiros/
├── default.project.json      # projeto Rojo
└── src/
    ├── shared/
    │   ├── Config.luau       # telas, paleta, ID do produto ← EDITE AQUI
    │   ├── Locale.luau       # traduções (português / inglês)
    │   └── Remotes.luau      # RemoteEvents
    ├── server/
    │   ├── Main.server.luau  # mundo, validação, snapshot, broadcast
    │   ├── PixelStore.luau   # DataStore em chunks
    │   └── PurchaseHandler.luau  # Robux, créditos, ProcessReceipt
    └── client/
        ├── Main.client.luau  # menu branco, transição, câmera, HUD
        └── CanvasRenderer.luau   # EditableImage + cursor de seleção
```

## Passo a passo para publicar

### 1. Montar o place

**Opção A — arquivo pronto (mais fácil):** o repositório já inclui
`VanBlox.rbxlx` com tudo montado. Baixe o arquivo e abra no Roblox
Studio (File → Open from File). Se editar os scripts em `src/`, regenere com:

```bash
python3 build_rbxlx.py
```

**Opção B — Rojo:**

```bash
# instale o Rojo (https://rojo.space) e rode na pasta tela-dos-pioneiros/
rojo build -o VanBlox.rbxlx
```

Abra o `.rbxlx` gerado no Roblox Studio.

**Opção C — manual no Studio:** crie as pastas/scripts espelhando a estrutura
acima e cole o conteúdo dos arquivos:

- `ReplicatedStorage/Shared` (Folder) → `Config` e `Remotes` como **ModuleScript**
- `ServerScriptService/TelaDosPioneiros` (Folder) → `Main` como **Script**, `PixelStore` e `PurchaseHandler` como **ModuleScript**
- `StarterPlayer/StarterPlayerScripts/TelaDosPioneirosClient` (Folder) → `Main` como **LocalScript**, `CanvasRenderer` como **ModuleScript**

### 2. Publicar e criar o produto de 1 Robux

1. Publique a experiência (File → Publish to Roblox).
2. No [Creator Hub](https://create.roblox.com), abra a experiência →
   **Monetização → Produtos do desenvolvedor** → crie um produto chamado
   `Pixel` custando **1 Robux**.
3. Copie o **ID do produto** e cole em `src/shared/Config.luau`:

   ```lua
   Config.PIXEL_PRODUCT_ID = 000000000 -- seu ID aqui
   ```

4. Publique de novo.

### 3. Ligar os serviços

No Studio, em **Game Settings → Security**, ative
**Enable Studio Access to API Services** (necessário para testar DataStore e
MessagingService no Studio).

### 4. Testar

- Dê Play no Studio: o menu branco aparece com o cartão da Tela dos Pioneiros.
- Clique em **Entrar** → transição de fade revela a tela.
- Use o scroll para dar zoom, clique em um pixel, escolha uma cor e compre.
- Compras de Robux no Studio usam o sandbox (não cobram de verdade).

## Idiomas (português e inglês)

O jogo detecta o idioma do jogador pelo `LocaleId` do Roblox: quem joga em
português (`pt-*`) vê tudo em português; todos os outros veem em inglês.
Isso vale para o menu, o HUD, as mensagens de compra e os **nomes e
descrições das telas** — a Tela dos Pioneiros aparece como *Pioneers'
Canvas* em inglês.

- Os textos da interface ficam em `src/shared/Locale.luau` (tabela `STRINGS`,
  com uma versão `pt` e uma `en` para cada texto).
- Os nomes das telas ficam em `Config.CANVASES`, no formato
  `name = { pt = "...", en = "..." }`.
- Para adicionar outro idioma (ex.: espanhol), acrescente o código dele nas
  entradas (`es = "..."`) e trate-o em `Locale.languageFor`.
- O nome do jogo (**Van blox**) é o mesmo em todos os idiomas.

## Como lançar novas telas no futuro

Em `src/shared/Config.luau`, mude `enabled = false` para `true` na tela
desejada (ou adicione uma nova entrada em `Config.CANVASES` com `id` único e
uma `position` afastada das outras) e publique a atualização. O cartão no menu
deixa de mostrar "Em breve" e vira um botão **Entrar** automaticamente — cada
tela tem seus próprios dados no DataStore.

> ⚠️ Nunca reordene ou remova cores de `Config.PALETTE` depois do lançamento
> (os pixels salvos guardam o índice da cor). Só adicione cores no final.

## Observações

- A contagem "X de 1.000.000 pixels vendidos" aparece no topo ao entrar na tela.
- Créditos: se uma compra é confirmada mas o pixel escolhido acabou de ser
  comprado por outra pessoa, o jogador recebe um **crédito** guardado no
  DataStore e usa em qualquer outro pixel (o botão vira "Usar crédito").
- O carregamento inicial da tela lê 100 chunks do DataStore e leva alguns
  segundos após o servidor iniciar; os jogadores veem "carregando pixels..."
  nesse meio tempo.
- Suporte a celular é básico (toque seleciona pixel); zoom por pinça pode ser
  adicionado depois.
