# Kin-Kon — Build, assinatura e instalação

Passo a passo respondendo aos seis itens da seção 24 da especificação.

> **Leia o [ANALISE.md](ANALISE.md) antes.** Resumo do que importa aqui: o
> MacBook M4 **não consegue** compilar nem instalar este projeto, porque o único
> SDK instalado é o do iOS 26.5 e ele exige *deployment target* mínimo de 12.0
> (✅ verificado nesta máquina). Todas as etapas abaixo, exceto a 0, acontecem
> num **Mac Intel com macOS 10.13.6 (High Sierra) e Xcode 9.4.1**.

---

## Onde cada etapa acontece

| Etapa | MacBook M4 | Mac Intel + Xcode 9.4.1 |
|---|:---:|:---:|
| 0. Editar o código | ✅ | ✅ |
| 1. Compilar (`.app`) | ❌ | ✅ |
| 2. Rodar os testes | ❌ | ✅ |
| 3. Assinar | ❌ | ✅ |
| 4. Gerar `.ipa` | ❌ | ✅ |
| 5. Instalar no iPhone 6 | ❌ | ✅ |

---

## Etapa 0 — Transferir o projeto (no M4)

Copie a pasta inteira. Não há dependências, submódulos, nem nada a baixar.

```bash
cd "/Users/albano/codes(dw)/trampo"
zip -r kikon.zip kikon -x '*.DS_Store'
```

Leve por pendrive, AirDrop ou rede. Do outro lado, descompacte e abra
`KinKon.xcodeproj` com um duplo clique.

**Arquivos necessários** (item 4 da seção 24) — é tudo o que está no repositório:

```
kikon/
├── KinKon.xcodeproj/
│   ├── project.pbxproj                 objectVersion 46 (Xcode 3.2 → atual)
│   └── xcshareddata/xcschemes/KinKon.xcscheme
├── KinKon/
│   ├── AppDelegate.swift
│   ├── Info.plist                      background modes + textos de permissão
│   ├── LaunchScreen.storyboard
│   ├── Models/KinKonSettings.swift
│   ├── Logic/KinKonController.swift
│   ├── Services/{LocationService,SpeedMonitor,AudioService}.swift
│   ├── Controllers/{Main,Settings,Simulation}ViewController.swift
│   └── Resources/kin-kon.wav
└── Tests/
    ├── KinKonTests.swift
    └── Info.plist
```

Nada de `Package.swift`, `Podfile`, `Cartfile` ou pasta de dependências.

---

## Etapa 1 — Configurar a assinatura (uma vez só)

No Xcode 9.4.1, com o projeto aberto:

1. Selecione o projeto **KinKon** no navegador → alvo **KinKon** → aba
   **General**.
2. Em **Signing**, marque **Automatically manage signing**.
3. Em **Team**, escolha a sua conta. Se ela ainda não estiver lá:
   **Xcode ▸ Preferences ▸ Accounts ▸ +** e entre com o seu Apple ID.
4. Se o Xcode reclamar que o *bundle identifier* já existe, troque
   `com.kinkon.KinKon` por algo único, por exemplo `com.seunome.KinKon`, em
   **General ▸ Bundle Identifier**.

### Qual assinatura serve no iOS 10.3.3 (item 6 da seção 24)

Ambas funcionam tecnicamente; a diferença é a validade:

| | Apple ID grátis | Apple Developer Program (US$ 99/ano) |
|---|---|---|
| Tipo de certificado | Personal Team (development) | iPhone Developer / Ad Hoc |
| Validade | **7 dias** | 1 ano |
| Consequência prática | reconectar o cabo toda semana | uma vez por ano |
| Gera `.ipa` distribuível | não | sim |

**Para um módulo que fica instalado no carro, use o programa pago.** Com o
certificado grátis, o app deixa de abrir depois de 7 dias.

> ⚠️ **Teste isto primeiro, antes de gastar os US$ 99.** Existe um risco em
> aberto: o certificado intermediário *Apple WWDR* usado até 2023 expirou e foi
> substituído, e **não foi possível confirmar se o iOS 10.3.3 confia na cadeia
> emitida hoje**. Se não confiar, a assinatura funciona no Mac mas o app falha
> ao instalar ou ao abrir no iPhone. Faça o teste da Etapa 5 com o Apple ID
> grátis — leva 10 minutos e responde a pergunta.

---

## Etapa 2 — Rodar os testes

**Faça isto antes de instalar no carro.** Os testes de `Tests/KinKonTests.swift`
cobrem os oito cenários da seção 16 da spec.

No Xcode: **⌘U** (Product ▸ Test), com um simulador de iPhone selecionado.

Ou pelo terminal:

```bash
xcodebuild test -project KinKon.xcodeproj -scheme KinKon -destination 'platform=iOS Simulator,name=iPhone 8'
```

O alvo de teste é um bundle de **lógica pura**, sem *app host*: ele compila
`KinKonController.swift`, `SpeedMonitor.swift` e `KinKonSettings.swift`
diretamente, sem `@testable import`. É o arranjo mais confiável no Xcode 9/10 e
roda em qualquer simulador disponível.

---

## Etapa 3 — Gerar o `.app` (itens 1 e 2 da seção 24)

### Pelo Xcode

1. No seletor de destino (ao lado do botão ▶), escolha **Generic iOS Device**
   — ou o iPhone 6, se já estiver conectado.
2. **Product ▸ Build** (**⌘B**).

O produto sai em:

```
~/Library/Developer/Xcode/DerivedData/KinKon-<hash>/Build/Products/Release-iphoneos/KinKon.app
```

Atalho para achar: **Product ▸ Show Build Folder in Finder**.

### Pelo terminal

```bash
xcodebuild -project KinKon.xcodeproj -scheme KinKon -configuration Release -sdk iphoneos -derivedDataPath ./build clean build
```

O `.app` fica em `./build/Build/Products/Release-iphoneos/KinKon.app`.

### Conferir que o binário serve para o iPhone 6

```bash
lipo -info build/Build/Products/Release-iphoneos/KinKon.app/KinKon
```

Tem de listar **arm64** (o A8 do iPhone 6); `armv7` junto é normal e inofensivo.

Confirme também que o runtime do Swift foi embutido — **sem isto o app não abre
no iOS 10.3.3**:

```bash
ls build/Build/Products/Release-iphoneos/KinKon.app/Frameworks/
```

Deve listar `libswiftCore.dylib` e companhia. O projeto já define
`ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES = YES` para garantir isso.

---

## Etapa 4 — Gerar o `.ipa` (item 3 da seção 24)

### Caminho recomendado: Archive + Export

1. Destino: **Generic iOS Device**.
2. **Product ▸ Archive**.
3. No Organizer que abrir: **Export ▸ Ad Hoc** (ou **Development**).
4. Escolha o time, deixe o Xcode reassinar, e salve.

Sai uma pasta com `KinKon.ipa` dentro. Este é o artefato final.

### Pelo terminal

```bash
xcodebuild -project KinKon.xcodeproj -scheme KinKon -configuration Release -sdk iphoneos -archivePath ./build/KinKon.xcarchive archive

xcodebuild -exportArchive -archivePath ./build/KinKon.xcarchive -exportPath ./build/ipa -exportOptionsPlist ExportOptions.plist
```

Com um `ExportOptions.plist` assim (troque `SEUTEAMID` pelo seu Team ID de 10
caracteres, visível em **Xcode ▸ Preferences ▸ Accounts**):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>ad-hoc</string>
    <key>teamID</key>
    <string>SEUTEAMID</string>
    <key>compileBitcode</key>
    <false/>
    <key>thinning</key>
    <string>&lt;none&gt;</string>
</dict>
</plist>
```

### Montagem manual (só se você já tem um `.app` assinado)

Um `.ipa` é um zip com o `.app` dentro de uma pasta `Payload`:

```bash
cd build/Build/Products/Release-iphoneos
mkdir -p Payload
cp -R KinKon.app Payload/
zip -qr ~/Desktop/KinKon.ipa Payload
rm -rf Payload
```

⚠️ Isto **não assina nada** — só empacota. Se o `.app` não estiver assinado com
um perfil válido que inclua o UDID do seu iPhone 6, o `.ipa` não instala.

---

## Etapa 5 — Instalar no iPhone 6 (item 5 da seção 24)

**Método confiável: cabo USB, direto do Xcode antigo.**

1. Conecte o iPhone 6 ao Mac Intel. Desbloqueie e toque em **Confiar**.
2. No Xcode, escolha o iPhone 6 no seletor de destino.
3. **⌘R** (Product ▸ Run).
4. Na primeira vez, o iPhone recusa o app com *"Desenvolvedor não confiável"*.
   No aparelho: **Ajustes ▸ Geral ▸ Gerenciamento de Dispositivo** (ou
   **Perfis**) ▸ toque no seu Apple ID ▸ **Confiar**.
5. Abra o app. Ele vai pedir permissão de localização — escolha **Sempre**.

> Se você escolher "Ao usar o app" em vez de "Sempre", o Kin-Kon **para de
> funcionar com a tela apagada**. Dá para corrigir depois em
> **Ajustes ▸ Privacidade ▸ Serviços de Localização ▸ Kin-Kon ▸ Sempre**.

**Alternativas sem cabo** — nenhuma verificada, veja o ANALISE.md seção 7:
AltStore **não serve** (exige iOS 12.2+), Cydia Impactor está quebrado desde
2019, Sideloadly ⚠️ talvez sirva mas ainda precisa do `.ipa` compilado no Mac
antigo.

---

## Trocar o `kin-kon.wav` pelo áudio real

O `Resources/kin-kon.wav` atual é um **placeholder** que eu sintetizei: dois
toques de sino descendentes (G5 → C5), 1,85 s. Serve para testar todo o fluxo,
mas você vai querer o som de verdade.

Para trocar:

1. Converta o seu áudio para **PCM 16 bits, mono, 44100 Hz**, e chame-o de
   `kin-kon.wav`. Num Mac com Xcode instalado:
   ```bash
   afconvert -f WAVE -d LEI16@44100 -c 1 seu-som.aiff kin-kon.wav
   ```
2. Substitua `KinKon/Resources/kin-kon.wav`.
3. Recompile e reinstale.

Mantenha o nome e o formato. Se mudar o nome, ajuste `AudioService.soundFileName`.
Um som curto (1 a 3 s) funciona melhor: o alerta tem de terminar antes de a
situação mudar.

Para conferir depois de trocar:
```bash
afinfo kin-kon.wav
```

---

## Verificar antes de instalar no carro

Use o **MODO DE TESTE** dentro do app — ele existe exatamente para isso e não
precisa de carro nem de GPS.

1. Abra o app → **MODO DE TESTE**.
2. Toque em **RODAR SEQUÊNCIA 99·100·110·120·94·100**.
3. O esperado, e o log na tela mostra passo a passo:

```
    99 km/h   ARMADO
   100 km/h   DISPARADO   ->  KIN-KON     ← 1º disparo
   110 km/h   DISPARADO
   120 km/h   DISPARADO
    94 km/h   ARMADO                      ← rearmou (abaixo de 95)
   100 km/h   DISPARADO   ->  KIN-KON     ← 2º disparo
   --- fim: 2 disparo(s) ---
```

**Dois disparos, não seis.** Se der outro número, algo está errado — não instale
no carro.

Os botões avulsos (0, 50, 94, 95, 99, 100, 101, 110, 120) permitem testar
qualquer transição manualmente.

---

## Problemas comuns

| Sintoma | Causa provável |
|---|---|
| `dyld: Library not loaded: @rpath/libswiftCore.dylib` | `ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES` acabou em `NO`. O iOS 10.3.3 não tem runtime de Swift |
| App abre e a velocidade fica em `--` | Permissão não é "Sempre", ou o GPS ainda não pegou sinal. Confira o rótulo de status na tela |
| Nunca pede permissão de localização | Faltam `NSLocationAlwaysUsageDescription` / `NSLocationWhenInUseUsageDescription` no `Info.plist`. O iOS ignora o pedido **em silêncio** |
| Funciona com a tela ligada, para com a tela apagada | Falta `location` em `UIBackgroundModes`, ou a permissão não é "Sempre" |
| Para de atualizar depois de alguns minutos parado | `pausesLocationUpdatesAutomatically` ficou `true` |
| Botão TESTAR não toca nada | `kin-kon.wav` não entrou no *bundle*. Confira **Build Phases ▸ Copy Bundle Resources** |
| Não toca com o interruptor no silencioso | Categoria de áudio saiu de `.playback`. Só ela ignora o silencioso |
| Xcode: *"The run destination is not valid"* | Xcode velho demais (8.x) ou novo demais para o aparelho. Use 9.4.1 ou 10.1 |
| App instala mas não abre | Assinatura. Veja o aviso da Etapa 1 sobre a cadeia de certificados |
