#!/usr/bin/env python3
"""
Alterna o projeto entre os dois alvos possiveis.

    python3 Tools/alvo_ios.py 10.3    # iPhone 6 com iOS 10.3.3 -> exige Xcode 9.4.1 num Mac Intel
    python3 Tools/alvo_ios.py 12.0    # iPhone 6 atualizado     -> compila no MacBook M4 com Xcode 26
    python3 Tools/alvo_ios.py         # so mostra a configuracao atual

Por que o SWIFT_VERSION muda junto: o Xcode 15 e posteriores nao aceitam mais
os modos de linguagem Swift 4.0 / 4.2. Para compilar no Xcode 26 o projeto
precisa estar em Swift 5.0. O codigo-fonte foi escrito para compilar nos dois
modos -- os blocos `#if swift(>=4.2)` cuidam das APIs que a Apple renomeou.
"""
import os
import re
import sys

ALVOS = {
    "10.3": {
        "deployment": "10.3",
        "swift": "4.0",
        "resumo": "iOS 10.3.3  ·  Swift 4.0  ·  exige Xcode 9.4.1 num Mac Intel",
    },
    "12.0": {
        "deployment": "12.0",
        "swift": "5.0",
        "resumo": "iOS 12.0+   ·  Swift 5.0  ·  compila no MacBook M4 com Xcode 26",
    },
}

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PBXPROJ = os.path.join(RAIZ, "KinKon.xcodeproj", "project.pbxproj")


def ler():
    with open(PBXPROJ, "r") as f:
        return f.read()


def atual(texto):
    dep = re.search(r"IPHONEOS_DEPLOYMENT_TARGET = ([\d.]+);", texto)
    swi = re.search(r"SWIFT_VERSION = ([\d.]+);", texto)
    return (dep.group(1) if dep else "?"), (swi.group(1) if swi else "?")


def main():
    if not os.path.exists(PBXPROJ):
        sys.exit("nao encontrei %s" % PBXPROJ)

    texto = ler()
    dep_atual, swift_atual = atual(texto)

    if len(sys.argv) < 2:
        print("configuracao atual:")
        print("  IPHONEOS_DEPLOYMENT_TARGET = %s" % dep_atual)
        print("  SWIFT_VERSION              = %s" % swift_atual)
        print()
        print("para trocar:  python3 Tools/alvo_ios.py {10.3|12.0}")
        return

    escolha = sys.argv[1]
    if escolha not in ALVOS:
        sys.exit("alvo invalido: %s (use 10.3 ou 12.0)" % escolha)

    alvo = ALVOS[escolha]
    novo, n_dep = re.subn(r"IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;",
                          "IPHONEOS_DEPLOYMENT_TARGET = %s;" % alvo["deployment"],
                          texto)
    novo, n_swi = re.subn(r"SWIFT_VERSION = [\d.]+;",
                          "SWIFT_VERSION = %s;" % alvo["swift"],
                          novo)

    if n_dep == 0 or n_swi == 0:
        sys.exit("nao consegui localizar as chaves no pbxproj (dep=%d swift=%d)" % (n_dep, n_swi))

    with open(PBXPROJ, "w") as f:
        f.write(novo)

    print("alvo: %s" % alvo["resumo"])
    print("  IPHONEOS_DEPLOYMENT_TARGET = %s  (%s ocorrencia(s))" % (alvo["deployment"], n_dep))
    print("  SWIFT_VERSION              = %s  (%s ocorrencia(s))" % (alvo["swift"], n_swi))
    print()
    print("de %s/Swift %s  ->  %s/Swift %s" % (dep_atual, swift_atual, alvo["deployment"], alvo["swift"]))


if __name__ == "__main__":
    main()
