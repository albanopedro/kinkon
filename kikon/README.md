# Kin-Kon

Alerta sonoro de velocidade para um **iPhone 6 com iOS 10.3.3** instalado num
**Chevrolet Chevette**.

O aparelho lê a velocidade pelo GPS. Ao atingir 100 km/h, toca o **Kin-Kon** —
**uma vez por ciclo de excesso**. Não toca de novo a 110, 120 ou 130. Só volta a
tocar depois de a velocidade cair abaixo de 95 km/h e subir de novo.

Sem internet, sem mapas, sem contas, sem dependências externas, sem jailbreak.

```
        KIN-KON

          99
         km/h

      ●  ARMADO

  Limite: 100 km/h · Rearme: 95 km/h
             GPS OK
```

---

## Comece por aqui

| Documento | Para quê |
|---|---|
| **[SOLUCAO-GRATUITA.md](SOLUCAO-GRATUITA.md)** | **Leia primeiro.** Como pôr o app no iPhone 6 sem Mac Intel e sem pagar nada |
| [ANALISE.md](ANALISE.md) | A análise de compatibilidade completa: Swift, Xcode, APIs, toolchain |
| [BUILD.md](BUILD.md) | Compilar, assinar, gerar o `.ipa` e instalar — caminho do iOS 10.3.3 |

**Resumo em uma frase:** o código está pronto e o `.xcodeproj` é válido, mas há
duas maneiras de chegar ao aparelho, e a escolha é sobre o **iPhone**, não sobre
o código:

| | Mantém o iOS 10.3.3 | Atualiza para o iOS 12.5.8 |
|---|---|---|
| Compila em | Xcode 9.4.1 num **Mac Intel** | **este MacBook M4**, Xcode 26 |
| Instala com | cabo USB pelo Xcode antigo | **Sideloadly**, Apple ID grátis |
| Custo | um Mac Intel + US$ 99/ano para não reassinar toda semana | **R$ 0,00** |
| Risco de certificado | ⚠️ em aberto | ✅ resolvido pelo iOS 12.5.8 |
| Alternar o projeto | `python3 Tools/alvo_ios.py 10.3` | `python3 Tools/alvo_ios.py 12.0` |

O projeto vem configurado para **iOS 10.3.3**, como especificado. Um comando
troca para o outro alvo, e o código-fonte não muda nos dois casos.

---

## A regra do disparo

O coração do projeto é uma máquina de estados de dois estados com histerese,
em [`KinKonController.swift`](KinKon/Logic/KinKonController.swift):

```
                    speed >= 100          ┌──────────────┐
   ┌───────────┐  ──────────────────────► │              │
   │  ARMADO   │      toca KIN-KON        │  DISPARADO   │
   │           │ ◄──────────────────────  │              │
   └───────────┘       speed < 95         └──────────────┘
                                            101, 110, 120, 130…
                                            → silêncio
```

**100 km/h não é velocidade máxima. É o ponto de disparo.** O monitoramento
continua normalmente acima disso; o que não se repete é o som.

| Sequência | Disparos | Por quê |
|---|:---:|---|
| 99 → 100 | 1 | cruzou o gatilho |
| 100 → 110 → 120 → 130 | 1 | continua em excesso, mesmo ciclo |
| 100 → 95 | 1 | 95 **não** rearma (a regra é `speed < 95`) |
| 100 → 94 → 100 | 2 | caiu abaixo de 95, rearmou, cruzou de novo |
| 100 → 120 → 99 → 100 | 1 | 99 está acima de 95, não rearmou |
| 99 → 100 → 99 → 100 → 99 → 100 | 1 | oscilar no gatilho não repete o som |

Ajustável em **Configurações**: velocidade de disparo, histerese, volume e
liga/desliga — tudo persistido em `NSUserDefaults`.

---

## Como o GPS vira velocidade confiável

`CLLocation.speed` vem em m/s e é multiplicado por 3,6. Entre o GPS e a máquina
de estados existe o filtro de [`SpeedMonitor.swift`](KinKon/Services/SpeedMonitor.swift),
em três camadas baratas (custo O(1), sem buffers — o iPhone 6 é um aparelho de 2014):

1. **Validade** — descarta *fix* inválido (`speed < 0`), precisão horizontal
   ruim (> 50 m), precisão de velocidade ruim, e leituras vindas do cache.
2. **Plausibilidade** — descarta salto que exigiria aceleração impossível para
   um carro (> 12 m/s²). Um pico isolado de GPS **não toca o Kin-Kon**. Se dois
   saltos seguidos concordarem, o GPS realmente mudou (saída de túnel) e o
   filtro se re-sincroniza em vez de travar no valor antigo.
3. **Suavização** — média exponencial com α = 0,6. Absorve ruído de ±1 km/h e
   ainda entrega ~86% da resposta em 2 amostras, para não perder o gatilho.

O filtro **não** é o que impede disparos repetidos na oscilação 99/100/99/100 —
isso é responsabilidade da máquina de estados.

---

## Estrutura

```
kikon/
├── ANALISE.md                      análise de compatibilidade e toolchain
├── BUILD.md                        build, assinatura e instalação
├── KinKon.xcodeproj/               objectVersion 46 · sem SPM/Pods/Carthage
├── KinKon/
│   ├── AppDelegate.swift           janela, tema e serviços compartilhados
│   ├── Info.plist                  background modes + textos de permissão
│   ├── LaunchScreen.storyboard
│   ├── Models/KinKonSettings.swift     NSUserDefaults
│   ├── Logic/KinKonController.swift    máquina de estados  ← o coração
│   ├── Services/
│   │   ├── LocationService.swift       CLLocationManager
│   │   ├── SpeedMonitor.swift          conversão + filtro
│   │   └── AudioService.swift          AVAudioSession + AVAudioPlayer
│   ├── Controllers/
│   │   ├── MainViewController.swift
│   │   ├── SettingsViewController.swift
│   │   └── SimulationViewController.swift   modo de teste
│   └── Resources/kin-kon.wav       placeholder — troque pelo som real
├── Tests/KinKonTests.swift         XCTest, cenários da seção 16
└── Tools/                          scripts auxiliares, fora do app
    ├── verificar_logica.py         valida o algoritmo sem Xcode
    ├── alvo_ios.py                 alterna entre iOS 10.3 e iOS 12.0
    └── gerar_wav.py                regenera o placeholder de áudio
```

`Logic/`, `Models/` e `SpeedMonitor` importam **apenas Foundation** — sem UIKit,
sem CoreLocation. É por isso que dá para testá-los isoladamente.

---

## Modo de teste

Não precisa de carro nem de GPS. No app: **MODO DE TESTE**.

Botões para 0, 50, 94, 95, 99, 100, 101, 110 e 120 km/h, mais a sequência da
spec (99 · 100 · 110 · 120 · 94 · 100), que deve produzir **exatamente dois
disparos**. O log na tela mostra o estado a cada passo.

---

## Auditoria final (seção 27 da spec)

| Item | Situação |
|---|---|
| iOS 10.3.3 | ✅ `IPHONEOS_DEPLOYMENT_TARGET = 10.3` (verificado no pbxproj) |
| UIKit | ✅ toda a interface, em código |
| CoreLocation | ✅ `LocationService.swift` |
| AVFoundation | ✅ `AudioService.swift` |
| AppDelegate | ✅ sem SceneDelegate |
| CLLocationManager | ✅ |
| AVAudioPlayer | ✅ |
| NSUserDefaults | ✅ `KinKonSettings.swift` |
| Background Location | ✅ `UIBackgroundModes` + `allowsBackgroundLocationUpdates` + `pausesLocationUpdatesAutomatically = false` |
| GPS | ✅ `CLLocation.speed` |
| velocidade em km/h | ✅ m/s × 3,6 |
| filtro | ✅ 3 camadas, `SpeedMonitor.swift` |
| máquina de estados | ✅ ARMED / TRIGGERED |
| histerese | ✅ 5 km/h, mínimo garantido de 1 |
| áudio | ✅ `.playback` + `.duckOthers`, WAV PCM validado com `afinfo` |
| modo de teste | ✅ `SimulationViewController.swift` |
| testes unitários | ✅ `Tests/KinKonTests.swift` — ⚠️ escritos, **não executados** (ver abaixo) |
| sem internet | ✅ nenhum `URLSession`/`URLRequest`/`NSURLConnection` |
| sem dependências externas | ✅ nenhum SPM, CocoaPods ou Carthage |
| sem SwiftUI | ✅ verificado por varredura |
| sem Combine | ✅ verificado por varredura |
| sem async/await | ✅ verificado por varredura |
| sem APIs posteriores ao iOS 10.3.3 | ✅ a mais nova é `speedAccuracy` (iOS 10.0) |
| arquitetura compatível com iPhone 6 | ✅ `$(ARCHS_STANDARD)` → armv7 + arm64 (A8) |

---

## O que foi feito, testado e não testado (seção 28)

### Feito

O projeto completo: 9 arquivos Swift do app, 1 de testes, `Info.plist`,
`LaunchScreen.storyboard`, `.xcodeproj` com dois alvos e *scheme* compartilhado,
placeholder de áudio e documentação.

### Testado de verdade, nesta máquina

- **A lógica de disparo — 43 verificações, todas passando.**
  `Tools/verificar_logica.py` é um porte linha a linha de `KinKonController` e
  `SpeedMonitor` para Python, rodado contra os 8 cenários da seção 16, os
  exemplos das seções 5, 6, 15, 29 e 30, o comportamento do filtro, e uma
  viagem simulada com ruído de GPS de ±1,5 km/h.
  ```bash
  python3 Tools/verificar_logica.py
  ```
  Isso **encontrou um defeito real**: na primeira versão, o filtro não avançava
  o relógio ao rejeitar uma leitura, o que alargava a janela de plausibilidade e
  fazia o caminho de re-sincronização nunca ser alcançado. Corrigido em
  `SpeedMonitor.process(_:)`.
- **O `.xcodeproj`** — parseado com o `plutil` do macOS: 58 objetos, **0
  referências penduradas**, e as 14 referências de arquivo existem no disco.
  Ambos os alvos com as fases e configurações corretas.
- **Os `Info.plist` e o `LaunchScreen.storyboard`** — `plutil -lint` e
  `xmllint`, todos válidos.
- **O `kin-kon.wav`** — lido pelo `afinfo` do macOS: PCM 16 bits, mono,
  44100 Hz, 1,85 s.
- **A varredura de compatibilidade** — nenhuma ocorrência de SwiftUI, Combine,
  async/await, `Task`, `@MainActor`, SceneDelegate, WidgetKit, Firebase,
  `URLSession`, MapKit, nem de API de localização/áudio posterior ao iOS 10.3.3.
  Os únicos frameworks importados são Foundation, UIKit, CoreLocation,
  AVFoundation e XCTest.

### NÃO testado, e por quê

| O que | Por quê |
|---|---|
| **Compilação Swift** | Dois bloqueios: a licença do Xcode não foi aceita nesta máquina (exige `sudo`, que é seu), e o único SDK instalado é o do iOS 26.5, cujo *deployment target* mínimo é 12.0 |
| **`Tests/KinKonTests.swift` (XCTest)** | Mesmo motivo. A **lógica** que eles cobrem foi validada pelo porte em Python, mas o arquivo Swift em si nunca foi compilado |
| **Interface na tela** | Depende de compilar |
| **GPS real, áudio real, segundo plano** | Precisa do iPhone 6 e de um carro |
| **Assinatura e instalação** | Precisa do Mac Intel com Xcode 9.4.1 |

**Nada disso foi contornado ou fingido.** Onde não pude executar, está dito.

### Como testar depois

1. **Agora, aqui:** `python3 Tools/verificar_logica.py` — valida o algoritmo.
2. **Ao abrir no Xcode 9.4.1:** **⌘U** roda os testes XCTest de verdade.
3. **No aparelho, sem carro:** **MODO DE TESTE** → sequência → conferir
   **2 disparos**.
4. **No carro:** [BUILD.md](BUILD.md), seção "Verificar antes de instalar".

---

## Privacidade

A localização é usada **exclusivamente** para calcular a velocidade atual.
Nenhuma coordenada é gravada em disco, nenhum trajeto é armazenado, nada é
enviado para lugar nenhum. O app não tem código de rede. O único dado
persistido é o conteúdo da tela de Configurações.
