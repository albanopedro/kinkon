# Kin-Kon sem Mac Intel e sem pagar nada

Resposta à pergunta: *"não tenho Mac Intel e não quero nada pago, consegue
resolver?"*

**Sim — com uma condição: o iPhone 6 precisa ser atualizado para o iOS 12.5.8.**

Custo total: **R$ 0,00**. Nenhum hardware novo, nenhuma assinatura, nenhum
jailbreak.

---

## Por que manter o iOS 10.3.3 não dá, mesmo de graça

O problema **não é instalar** — isso tem solução gratuita, e eu confirmei.
O problema é **compilar**.

```
   COMPILAR                                    INSTALAR
   ────────                                    ────────
   Xcode 26.6 (o único que roda no M4)         Sideloadly, grátis,
   SDK mínimo = iOS 12.0                       suporta iOS 7 até iOS 26
                                               ✅ inclui o iOS 10.3.3
   ❌ não produz binário para iOS 10.3
```

Para gerar um binário que rode no iOS 10.3.3 seria preciso um **Xcode 13 ou
anterior** (o SDK do Xcode 13 aceita iOS 9.0+). E:

- Xcode 9 a 13 são **somente x86_64** e exigem macOS 10.13–12. Não sobem no
  macOS 26 nem sob Rosetta.
- Virtualizar macOS antigo no M4 é impossível: a `Virtualization.framework` da
  Apple só roda hóspedes macOS 12+ **arm64**, e o High Sierra/Mojave/Big Sur
  nunca existiram em ARM.
- CI gratuito (GitHub Actions) também não resolve: as máquinas macOS
  disponíveis hoje trazem Xcode 14 ou mais novo, cujo SDK tem piso de iOS 11.0.

Não há caminho gratuito — nem pago sem hardware — que produza um binário
iOS 10.3 a partir deste MacBook. **Esse é o limite real.**

---

## O caminho que funciona

```
  MacBook Air M4 / Xcode 26.6                       iPhone 6
  ───────────────────────────                       ────────
   python3 Tools/alvo_ios.py 12.0                    iOS 10.3.3
   Product ▸ Build          ─────► KinKon.ipa            │ atualizar
   Sideloadly + Apple ID grátis ───────────────────►  iOS 12.5.8
                                                      Kin-Kon rodando
```

### Um bônus que não é detalhe

Na análise original eu deixei um risco em aberto: **o iOS 10.3.3 talvez não
confie mais na cadeia de certificados que a Apple emite hoje** (a intermediária
antiga expirou em 2023). Se não confiar, o app é assinado sem erro no Mac e
**falha ao abrir no iPhone** — e isso valeria tanto para o caminho grátis quanto
para o pago.

Pois bem: em **26 de janeiro de 2026 a Apple lançou o iOS 12.5.8 exatamente para
renovar um certificado que estava expirando** em aparelhos antigos, mantendo
ativação, iMessage e FaceTime funcionando depois de 2027. Um aparelho parado no
iOS 10.3.3 **não recebe essa correção**.

Ou seja: atualizar não só destrava a compilação — **também elimina o maior risco
em aberto do projeto**.

---

## Passo a passo

### 1. Atualizar o iPhone 6 → iOS 12.5.8

No aparelho: **Ajustes ▸ Geral ▸ Atualização de Software**. Se o OTA não
aparecer (é um salto grande), conecte no Mac e atualize pelo Finder.

> ⚠️ **Isto não tem volta.** A Apple não assina mais o iOS 10.3.3; depois de
> atualizar, não existe downgrade. Se o iOS 10.3.3 for um requisito em si —
> e não apenas "o que estava no aparelho" — pare aqui e volte ao
> [ANALISE.md](ANALISE.md), porque aí o Mac Intel é inevitável.
>
> O iPhone 6 vai ficar um pouco mais lento no iOS 12 do que no 10. Para este
> app não faz diferença: ele é minúsculo, sem animações e sem rede.

### 2. Aceitar a licença do Xcode (uma vez)

Nada compila neste Mac enquanto isso não for feito. Exige a sua senha:

```bash
sudo xcodebuild -license
```

### 3. Trocar o alvo do projeto

```bash
python3 Tools/alvo_ios.py 12.0
```

Isso muda `IPHONEOS_DEPLOYMENT_TARGET` de 10.3 para 12.0 e `SWIFT_VERSION` de
4.0 para 5.0 — o Xcode 15+ não aceita mais os modos Swift 4.x. **O código-fonte
não muda**: os blocos `#if swift(>=4.2)` já cuidam das APIs que a Apple
renomeou. Para voltar atrás: `python3 Tools/alvo_ios.py 10.3`.

### 4. Rodar os testes

```bash
xcodebuild test -project KinKon.xcodeproj -scheme KinKon -destination 'platform=iOS Simulator,name=iPhone SE (3rd generation)'
```

Ou **⌘U** no Xcode. São os oito cenários da seção 16 da spec.

### 5. Compilar

```bash
xcodebuild -project KinKon.xcodeproj -scheme KinKon -configuration Release -sdk iphoneos -derivedDataPath ./build CODE_SIGNING_ALLOWED=NO clean build
```

`CODE_SIGNING_ALLOWED=NO` é de propósito: quem assina é o Sideloadly, com o seu
Apple ID. O produto sai em
`build/Build/Products/Release-iphoneos/KinKon.app`.

### 6. Empacotar o `.ipa`

```bash
cd build/Build/Products/Release-iphoneos
mkdir -p Payload && cp -R KinKon.app Payload/
zip -qr ~/Desktop/KinKon.ipa Payload && rm -rf Payload
```

### 7. Instalar com o Sideloadly

Baixe em **sideloadly.io** (grátis, roda nativo em Apple Silicon, macOS 10.12+).

1. Conecte o iPhone 6 por cabo.
2. Arraste `KinKon.ipa` para a janela do Sideloadly.
3. Digite o seu **Apple ID** (o normal, sem pagar nada).
4. Marque a opção de **auto-refresh** — é ela que resolve o problema dos 7 dias.
5. **Start**.
6. No iPhone: **Ajustes ▸ Geral ▸ Gerenciamento de Dispositivo** ▸ seu Apple ID
   ▸ **Confiar**.
7. Abra o app e conceda a localização como **Sempre**.

> Recomendo criar um Apple ID separado só para isso. O Sideloadly precisa de uma
> senha específica do app, e é mais limpo não misturar com a sua conta principal.

---

## O que a conta gratuita custa em conforto

| | Apple ID grátis | Developer pago (US$ 99/ano) |
|---|---|---|
| Validade da assinatura | **7 dias** | 1 ano |
| Apps simultâneos | 3 | ilimitado |
| App IDs por semana | 10 | ilimitado |
| Renovação | automática pelo daemon do Sideloadly | uma vez por ano |

**Os 7 dias são o único incômodo real.** O daemon do Sideloadly reassina
sozinho, mas para isso o iPhone precisa alcançar o Mac — por cabo ou pela mesma
rede Wi-Fi. Na prática: o carro fica em casa alguma vez por semana, o iPhone
pega o Wi-Fi e renova sozinho.

Se um dia a renovação falhar, o app simplesmente não abre até você reconectar.
**Ele não trava e não atrapalha o carro** — só para de avisar.

---

## O que continua valendo do projeto original

Nada do código muda. A regra de disparo, a histerese, o filtro de GPS, o modo de
teste, os testes unitários, o áudio, o funcionamento em segundo plano — tudo
como especificado. As 43 verificações de `Tools/verificar_logica.py` continuam
passando, porque a lógica não foi tocada.

O que muda é só o piso de compatibilidade: em vez de iOS 10.3.3, o app passa a
exigir iOS 12.0. Todas as APIs que escolhi continuam válidas — elas foram
escolhidas por serem antigas, e uma API do iOS 10 funciona no iOS 12 sem
qualquer alteração.

---

## Fontes

- [Sideloadly — FAQ](https://sideloadly.io/faq.html) (requisitos de macOS, Apple
  Silicon, iOS 7–26, limites da conta gratuita)
- [Sideloadly](https://sideloadly.io/index.html)
- [AltStore Classic — requisitos](https://faq.altstore.io/release-notes/altstore)
  (exige iOS 12.2+; serve como alternativa depois da atualização)
- [Apple releases surprise updates for old iPhones — Notebookcheck](https://www.notebookcheck.net/Apple-releases-surprise-updates-for-old-iPhones-and-iPads.1214426.0.html)
  (iOS 12.5.8, 26/01/2026, renovação de certificado)
- [iPhone 5s e iPhone 6 recebem nova atualização — GSMArena](https://m.gsmarena.com/newscomm-71263p4.php)
