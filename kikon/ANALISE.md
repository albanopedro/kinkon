# Kin-Kon — Análise técnica de compatibilidade

Respostas às perguntas das seções 1 e 31 da especificação, feitas **antes** da
implementação.

Cada afirmação abaixo está marcada com o seu grau de certeza:

| Marca | Significado |
|---|---|
| ✅ **VERIFICADO** | Comprovado por comando executado nesta máquina, com a saída registrada |
| 📖 **DOCUMENTADO** | Fato histórico e estável sobre as ferramentas da Apple; alta confiança, não verificável aqui |
| ⚠️ **A VERIFICAR** | Não pude confirmar; precisa ser testado antes de você contar com isso |

---

## 0. O que foi medido nesta máquina

```
macOS            26.6.1 (build 25G76)
Arquitetura      arm64 (Apple Silicon, MacBook Air M4)
Xcode            26.6 (build 17F113)
SDKs iOS         iPhoneOS.sdk, iPhoneOS26.5.sdk  — e mais nenhum
Toolchains       apenas XcodeDefault (nenhuma toolchain legada instalada)
```

Dois números decidem o projeto inteiro:

```
iPhoneOS26.5.sdk → SDKSettings.plist → MinimumDeploymentTarget = 12.0
Xcode 26.6       → iPhoneOS.platform/DeviceSupport/ = 15.0, 15.2, 15.4, 15.5,
                                                     16.0, 16.1, 16.4, ...
```

✅ **VERIFICADO.** Deles decorre tudo o que vem a seguir.

> **Bloqueio adicional encontrado:** a licença do Xcode ainda não foi aceita
> nesta máquina. Qualquer `xcodebuild`, `xcrun`, `swift` ou `clang` falha com
> *"You have not agreed to the Xcode license agreements"*. Isso exige a sua
> senha; eu não posso executar. Veja a seção 7.

---

## 1. Qual versão de Swift usar?

**Resposta: Swift 4.0**, e o projeto está configurado com `SWIFT_VERSION = 4.0`.

O raciocínio importa mais do que o número:

**A versão do Swift não é, por si só, o fator limitante.** Até o Swift 4.x não
havia estabilidade de ABI: o compilador **embute as bibliotecas de runtime do
Swift dentro do próprio bundle do app** (`Payload/KinKon.app/Frameworks/
libswiftCore.dylib` e companhia). Por isso um app Swift 3 ou Swift 4 roda em
qualquer iOS que o *deployment target* permita, inclusive o 10.3.3, mesmo que
o sistema não tenha runtime de Swift nenhum. 📖 **DOCUMENTADO**

Por isso o projeto define `ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES = YES` no alvo
do app — sem isso, no iOS 10.3.3, o app abre e morre na hora com erro de
`dyld: Library not loaded: @rpath/libswiftCore.dylib`.

Swift 4.0 foi escolhido por ser o **maior denominador comum** entre os Xcode que
conseguem instalar em iOS 10:

| Xcode | Versões de Swift aceitas | Swift 4.0 serve? |
|---|---|---|
| 8.3.3 | 3.1 | ❌ (só Swift 3) |
| 9.0 – 9.4.1 | 3.2, 4.0, 4.1 | ✅ |
| 10.0 – 10.1 | 4.0, 4.2 | ✅ |
| 11.x | 4.0, 4.2, 5.x | ✅ |

📖 **DOCUMENTADO.** Ou seja: um único valor de `SWIFT_VERSION` cobre do Xcode 9.0
ao 11.x. Se você acabar com um Xcode 8.3.3, basta trocar para `3.2`… exceto que
o Xcode 8 não aceita `3.2` (só `3.1`). Por isso **o alvo prático é Xcode 9.4.1
ou 10.1**, não o Xcode 8.

### Recursos de linguagem deliberadamente evitados

O código não usa nada introduzido depois do Swift 4.0, para que o mesmo arquivo
compile num toolchain antigo:

- `compactMap` (4.1), `firstIndex(of:)`, `allSatisfy`, `CaseIterable`,
  `Bool.toggle()`, a API de números aleatórios (todos 4.2);
- `async` / `await` / `actor` / `Task` / `@MainActor` (5.5);
- `some`/`any` (5.1 / 5.6), *result builders*, *property wrappers* (5.1).

Onde a **API da Apple** mudou de nome entre toolchains (não a linguagem), usei
`#if swift(>=4.2)` — diretiva que existe desde o Swift 2.2 e portanto não quebra
o compilador antigo. São só três pontos:

| Arquivo | O que muda |
|---|---|
| `AudioService.swift` | `AVAudioSessionCategoryPlayback` (String) → `AVAudioSession.Category.playback` |
| `AudioService.swift` | `setActive(_:with:)` → `setActive(_:options:)` |
| `AppDelegate.swift` | `UIApplicationLaunchOptionsKey` → `UIApplication.LaunchOptionsKey` |

Nos três casos **a API subjacente é a mesma e existe desde o iOS 10.0** — muda
apenas como o Swift a importa.

---

## 2. Quais APIs do Core Location são compatíveis?

Tudo o que o `LocationService.swift` usa, com a versão de introdução:

| API | Desde | Uso no projeto |
|---|---|---|
| `CLLocationManager()` | iOS 2.0 | ✅ |
| `CLLocationManager.locationServicesEnabled()` | iOS 4.0 | ✅ |
| `CLLocationManager.authorizationStatus()` | iOS 4.2 | ✅ |
| `requestAlwaysAuthorization()` | iOS 8.0 | ✅ |
| `desiredAccuracy` / `kCLLocationAccuracyBestForNavigation` | iOS 4.0 | ✅ |
| `distanceFilter` / `kCLDistanceFilterNone` | iOS 2.0 | ✅ |
| `activityType = .automotiveNavigation` | iOS 6.0 | ✅ |
| `pausesLocationUpdatesAutomatically` | iOS 6.0 | ✅ **crítico** |
| `allowsBackgroundLocationUpdates` | **iOS 9.0** | ✅ |
| `startUpdatingLocation()` / `stopUpdatingLocation()` | iOS 2.0 | ✅ |
| `locationManager(_:didUpdateLocations:)` | iOS 6.0 | ✅ |
| `locationManager(_:didChangeAuthorization:)` | iOS 4.2 | ✅ |
| `locationManager(_:didFailWithError:)` | iOS 2.0 | ✅ |
| `CLLocation.speed` | iOS 2.0 | ✅ |
| `CLLocation.horizontalAccuracy` | iOS 2.0 | ✅ |
| `CLLocation.speedAccuracy` | **iOS 10.0** | ✅ (é a API mais nova do projeto) |

📖 **DOCUMENTADO.**

A spec (seção 10) pergunta explicitamente se `allowsBackgroundLocationUpdates`
serve: **serve**, ela é do iOS 9.0, bem abaixo do nosso alvo de 10.3.

### Deliberadamente NÃO usadas (posteriores ao iOS 10.3.3)

- `showsBackgroundLocationIndicator` — iOS 11.0
- `locationManagerDidChangeAuthorization(_:)` (sem parâmetro) — iOS 14.0
- `CLAccuracyAuthorization` / `requestTemporaryFullAccuracyAuthorization` — iOS 14.0
- `CLLocationUpdate` / `liveUpdates()` (async) — iOS 17.0
- `CLLocation.courseAccuracy` — iOS 13.4
- `CLMonitor` — iOS 17.0

### Duas armadilhas que o código já trata

1. **`pausesLocationUpdatesAutomatically` precisa ser `false`.** O padrão é
   `true`: o iOS decide sozinho que "o usuário parou" e **suspende as
   atualizações silenciosamente**. Num módulo de carro isso significa o Kin-Kon
   simplesmente parar de funcionar sem nenhum aviso.
2. **`allowsBackgroundLocationUpdates = true` lança exceção** se
   `UIBackgroundModes` não contiver `location`. O `LocationService` lê o
   `Info.plist` antes de atribuir, então o app nunca quebra por isso.

---

## 3. Quais APIs do AVFoundation são compatíveis?

| API | Desde | Uso |
|---|---|---|
| `AVAudioPlayer(contentsOf:)` | iOS 2.2 | ✅ |
| `prepareToPlay()` / `play()` / `stop()` | iOS 2.2 | ✅ |
| `currentTime` / `volume` / `isPlaying` / `numberOfLoops` | iOS 2.2 | ✅ |
| `AVAudioPlayerDelegate` | iOS 2.2 | ✅ |
| `AVAudioSession.sharedInstance()` | iOS 3.0 | ✅ |
| `setCategory(_:with:)` (categoria + opções) | **iOS 10.0** | ✅ |
| `AVAudioSessionCategoryPlayback` | iOS 3.0 | ✅ |
| `.duckOthers` | iOS 6.0 | ✅ |
| `setActive(_:with:)` / `.notifyOthersOnDeactivation` | iOS 6.0 | ✅ |

📖 **DOCUMENTADO.**

**Não usadas:** `AVAudioEngine` (iOS 8, mas pesado demais para um iPhone 6),
`RouteSharingPolicy` (iOS 11), `setCategory(_:mode:policy:options:)` (iOS 11),
`AVAudioApplication` (iOS 17), `AVPlayer` (excesso para tocar um .wav local).

### Por que a categoria `.playback`

Três razões concretas para um módulo instalado num carro:

1. Toca pelo **alto-falante** (a `.playAndRecord`, por exemplo, jogaria o som no
   *receiver*, o fone de ouvido do topo — quase inaudível dentro de um carro).
2. **Ignora a chave de silencioso.** Com `.ambient` ou `.soloAmbient`, se alguém
   deixar o interruptor lateral no silencioso, o Kin-Kon nunca toca.
3. Permite áudio com o app em segundo plano.

`.duckOthers` abaixa o rádio/música durante o alerta em vez de cortá-lo.

A sessão **não fica ativa o tempo todo**: é ativada antes de tocar e desativada
no delegate `audioPlayerDidFinishPlaying`. Isso evita abafar o rádio à toa e
economiza bateria.

### O formato do áudio

`Resources/kin-kon.wav` — **PCM 16 bits, mono, 44100 Hz, 1,85 s**. É o formato
mais conservador possível: não depende de nenhum codec, e o `AVAudioPlayer`
do iOS 10.3.3 abre direto.

✅ **VERIFICADO** com o `afinfo` do próprio macOS:
```
Data format: 1 ch, 44100 Hz, Int16 · estimated duration: 1.850000 sec
```

Ao trocar pelo áudio real, **mantenha o mesmo nome e o mesmo formato**.

---

## 4. Configurações de Background Location no iOS 10.3.3

Quatro peças, todas já no projeto:

**1. `Info.plist` → `UIBackgroundModes`**
```xml
<array>
    <string>location</string>
    <string>audio</string>
</array>
```
`location` mantém o app vivo com a tela apagada. `audio` está lá porque o alerta
precisa **tocar** estando em segundo plano — sem ele o `AVAudioPlayer` pode ser
silenciado quando o app não está em primeiro plano.

**2. Textos de permissão.** No iOS 8–10 as chaves que valem são
`NSLocationAlwaysUsageDescription` e `NSLocationWhenInUseUsageDescription`.
**Se faltarem, `requestAlwaysAuthorization()` é ignorado em silêncio** — sem
alerta, sem erro, sem posição. `NSLocationAlwaysAndWhenInUseUsageDescription`
(iOS 11+) também está no arquivo: é inofensiva no iOS 10 e deixa o app pronto
caso o aparelho seja atualizado.

**3. Configuração do manager** — `allowsBackgroundLocationUpdates = true` e
`pausesLocationUpdatesAutomatically = false`, como explicado na seção 2.

**4. Relançamento pelo sistema.** Se o iOS encerrar o app e depois o relançar
por causa de um evento de localização, `launchOptions` traz a chave `.location`
e o `AppDelegate` religa as atualizações.

> ⚠️ **A VERIFICAR no carro:** com `kCLLocationAccuracyBestForNavigation` e
> `distanceFilter = kCLDistanceFilterNone`, o GPS fica ligado continuamente. É
> o modo mais preciso e o que mais consome bateria — correto para um aparelho
> permanentemente ligado ao USB, mas **não teste isso com o iPhone na bateria**.

---

## 5. Qual Xcode instala em iOS 10.3.3?

O iOS 10.3.3 é de **julho de 2017**. Os candidatos:

| Xcode | SDK iOS | Swift | macOS exigido | Instala em iOS 10.3.3? |
|---|---|---|---|---|
| 8.3.3 | 10.3 | 3.1 | 10.12+ | ✅ (contemporâneo) |
| **9.4.1** | 11.4 | 3.2/4.0/4.1 | **10.13.2+** | ✅ **recomendado** |
| **10.1** | 12.1 | 4.0/4.2 | **10.13.6+** | ✅ boa alternativa |
| 11.7 | 13.7 | 5.2 | 10.15.2+ | provável, ⚠️ a verificar |
| 26.6 (esta máquina) | 26.5 | 6.x | 26.x | ❌ **impossível** |

📖 **DOCUMENTADO** para as linhas 8.3.3–10.1.
✅ **VERIFICADO** para a última linha.

**Recomendação: Xcode 9.4.1 sobre macOS 10.13.6 (High Sierra).**
É o ponto de equilíbrio: aceita `SWIFT_VERSION = 4.0`, tem os arquivos de
*DeviceSupport* do iOS 10.3 e roda no macOS mais leve que ainda serve. O Xcode
10.1 também funciona e é um pouco mais estável.

### Por que o Xcode 26.6 desta máquina não serve — dois bloqueios independentes

**Bloqueio 1 — não compila.** O único SDK instalado é o do iOS 26.5, e ele
declara `MinimumDeploymentTarget = 12.0`. Pôr `IPHONEOS_DEPLOYMENT_TARGET = 10.3`
não engana ninguém: o Xcode recusa ou eleva o valor para 12.0 sozinho. Não
existe um "modo de compatibilidade" — **o SDK do iOS 10.3 simplesmente não está
nesta máquina, e a Apple não distribui SDKs antigos separadamente.**

**Bloqueio 2 — não instala.** Mesmo com um binário pronto, a pasta
`DeviceSupport` do Xcode 26.6 começa no **iOS 15.0**. Ele não sabe conversar com
um aparelho no iOS 10.3.3.

Os dois bloqueios são reais e independentes: resolver um não ajuda no outro.

---

## 6. Limitações do MacBook Air M4 / macOS 26.6.1

**Você pode, nesta máquina:** escrever e editar todo o código, revisar,
versionar, gerar e validar o `.xcodeproj`, e rodar a verificação de lógica.

**Você não pode, nesta máquina:** compilar para iOS 10.3, assinar, instalar,
ou depurar no iPhone 6.

### Por que não dá para instalar um Xcode antigo aqui

- Xcode 9.4.1 e 10.1 são binários **somente x86_64** e exigem macOS 10.13/10.14.
  Não são apenas "velhos": eles dependem de frameworks e de mecanismos de
  assinatura que **não existem mais no macOS 26**. Não sobem sob Rosetta 2.
  📖 **DOCUMENTADO**
- **Máquina virtual não resolve.** A `Virtualization.framework` da Apple, em
  Apple Silicon, só roda hóspedes **macOS 12 ou superior, e apenas arm64**. O
  High Sierra e o Mojave são exclusivamente Intel — **não existe versão ARM
  deles**, então não há o que virtualizar. 📖 **DOCUMENTADO**
- Emulação completa de x86 (QEMU) rodando macOS antigo sobre ARM é
  teoricamente concebível e praticamente inviável: lentíssima e instável.
  Não recomendo.

**Conclusão honesta: é necessário um Mac Intel físico** capaz de rodar macOS
10.13.6 ou 10.14.6. Não há atalho a partir do M4.

### Sobre a arquitetura do binário (seções 22 e 23 da spec)

O iPhone 6 tem um **Apple A8 — arm64 (ARMv8-A)**. 📖 **DOCUMENTADO**

Ele **não** é um aparelho de 32 bits (isso seria o iPhone 5 e anteriores, que são
armv7/armv7s). Com `IPHONEOS_DEPLOYMENT_TARGET = 10.3`, o `$(ARCHS_STANDARD)` do
Xcode 9/10 resolve para `armv7 arm64` — cobre o iPhone 6 com folga.

Vale deixar explícito, porque a spec levanta a dúvida: **o "arm64" do Apple
Silicon e o "arm64" do iPhone não se confundem em momento algum.** O compilador
faz *cross-compilation* — o SDK alvo é `iphoneos`, e o binário produzido nunca é
para o Mac. O risco que a seção 23 teme não existe; o risco real é outro e é o
da seção 5: o SDK certo não está instalado.

---

## 7. Estratégia para gerar o aplicativo instalável

```
  MacBook Air M4 / macOS 26.6.1          Mac Intel / macOS 10.13.6
  ─────────────────────────────          ─────────────────────────
   editar o código Swift
   validar a lógica            ──USB/──►  abrir KinKon.xcodeproj
   manter o .xcodeproj          pendrive  (Xcode 9.4.1)
                                             │
                                             ├─ Product ▸ Build      → KinKon.app
                                             ├─ Product ▸ Archive    → .xcarchive
                                             ├─ Export ad-hoc        → KinKon.ipa
                                             └─ Run (⌘R) por cabo ──► iPhone 6
                                                                       iOS 10.3.3
```

**A fronteira não é onde eu gostaria.** A spec (seção 2) previa desenvolver aqui
e levar só a *instalação* para o ambiente legado. Como o SDK do iOS 10.3 não
existe nesta máquina, **a compilação também tem de acontecer lá**. O que fica
aqui é a edição do código — e o projeto foi feito exatamente para isso: sem
dependências, sem SPM, sem CocoaPods, `.xcodeproj` no formato `objectVersion 46`
(compatível de Xcode 3.2 até o atual), UI toda em código para não depender de
formato de storyboard. Você copia a pasta e abre do outro lado.

O passo a passo completo — build, `.app`, `.ipa`, arquivos necessários,
assinatura — está em **[BUILD.md](BUILD.md)**.

### Assinatura: as duas opções

| | Apple ID grátis (Personal Team) | Apple Developer Program (US$ 99/ano) |
|---|---|---|
| Validade | **7 dias** | 1 ano |
| Reinstalar | toda semana, por cabo | uma vez por ano |
| Limite | 3 apps por aparelho | 100 aparelhos |
| Gera `.ipa` distribuível | não | sim (Ad Hoc) |
| Serve para um módulo de carro? | ruim | **sim** |

📖 **DOCUMENTADO.** Para um aparelho que vai morar no painel do Chevette, o
certificado de 7 dias é um estorvo sério — ele expira e o app para de abrir.
**Recomendo o programa pago**, ou aceitar reconectar o cabo toda semana.

> ⚠️ **A VERIFICAR — risco real de assinatura.** O certificado intermediário
> *Apple Worldwide Developer Relations* usado até 2023 expirou e foi substituído
> por uma geração mais nova. **Não consegui confirmar se o iOS 10.3.3 confia na
> cadeia emitida hoje.** Se não confiar, o app é assinado sem erro no Mac e
> **falha na instalação ou ao abrir no iPhone**. Este é o maior risco em aberto
> do projeto e só se resolve testando. Faça esse teste **antes** de comprar o
> programa de US$ 99.

### Sobre as ferramentas de sideload (seção 3 da spec)

Você pediu para eu não presumir. Não presumi:

- **AltStore / AltServer** — o AltStore Classic exige **iOS 12.2 ou superior**.
  📖 **DOCUMENTADO.** Não serve para o iOS 10.3.3.
- **Cydia Impactor** — funcionava com iOS antigo, mas está **quebrado desde
  ~2019**, quando a Apple mudou as APIs de autenticação. 📖 **DOCUMENTADO.**
- **Sideloadly** — anuncia suporte a iOS antigo (6+) e roda em Apple Silicon.
  ⚠️ **A VERIFICAR.** Não pude testar, e mesmo que instale, **ele não compila
  nada**: você precisaria de um `.ipa` já construído no toolchain legado. Isso
  poderia dispensar o cabo, mas não dispensa o Mac Intel.
- **Apple Configurator 2** — a versão atual, no macOS 26, ⚠️ **a verificar** para
  um aparelho no iOS 10.3.3.
- **Xcode antigo, por cabo USB** — ✅ o caminho confiável. É o recomendado.

**Nada de jailbreak.** O projeto não tem nem depende de nada disso, como a spec
exige nas seções 3 e 26.

---

## 8. Resumo executivo

| Pergunta (seção 31) | Resposta |
|---|---|
| 1. Versão de Swift | **4.0** (`SWIFT_VERSION = 4.0`), com runtime embutido |
| 2. Xcode que compila e instala | **9.4.1** sobre macOS 10.13.6 (ou 10.1) |
| 3. Dá para desenvolver no M4? | **Sim, editar.** Compilar e instalar, **não** |
| 4. O que exige ambiente antigo | **Compilar, assinar e instalar** — tudo isso |
| 5. Formato final | `KinKon.app` → `KinKon.ipa` (Payload/), ou instalação direta por cabo |
| 6. Estratégia de assinatura | Apple Developer pago (1 ano). O grátis expira em 7 dias |
| 7. Limitações para instalar | Precisa de um **Mac Intel**; risco em aberto na cadeia de certificados |
| 8. APIs compatíveis | UIKit, Foundation, CoreLocation, AVFoundation — detalhadas nas seções 2 e 3 |

### O único item que exige uma decisão sua

Tudo o que dependia de mim está pronto. O que falta é externo:

**Você tem acesso a um Mac Intel que rode macOS 10.13.6 ou 10.14.6?**

- **Sim** → siga o [BUILD.md](BUILD.md); o projeto abre lá sem alteração nenhuma.
- **Não** → as alternativas legítimas são: pedir emprestado/alugar um Mac Intel
  por algumas horas (basta uma sessão para gerar um `.ipa` assinado por 1 ano),
  ou comprar um Mac Mini 2014/2018 usado, que é barato e resolve de vez.

Uma observação que talvez mude o seu plano: o **iPhone 6 suporta até o
iOS 12.5.7**. Atualizar o aparelho **não** resolve sozinho — o Xcode 26.6 desta
máquina só fala com iOS 15+ (✅ verificado) — mas amplia bastante a faixa de
Macs e Xcodes que serviriam, porque o iOS 12 ainda está dentro do
`MinimumDeploymentTarget = 12.0` do SDK atual. Se manter o 10.3.3 não for um
requisito em si, vale reconsiderar.
