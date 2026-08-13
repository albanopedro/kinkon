#!/usr/bin/env python3
"""
Porte fiel (linha a linha) de KinKonController.swift e SpeedMonitor.swift.

Objetivo: validar o ALGORITMO contra os cenarios da spec sem depender do Xcode.
Isto NAO substitui rodar KinKonTests.swift no Xcode -- nao valida a compilacao
Swift, so a logica.
"""
import math

MAX_PLAUSIBLE_KMH = 300.0
MIN_HYSTERESIS_KMH = 1.0
MPS_TO_KMH = 3.6


class KinKonController:
    def __init__(self, trigger=100.0, hysteresis=5.0):
        self.trigger = trigger
        self._hysteresis = max(MIN_HYSTERESIS_KMH, hysteresis)
        self.enabled = True
        self.state = "armed"
        self.trigger_count = 0
        self.last_valid = None

    @property
    def hysteresis(self):
        return self._hysteresis

    @property
    def reset_speed(self):
        return self.trigger - self._hysteresis

    def is_valid(self, kmh):
        if not math.isfinite(kmh):
            return False
        if kmh < 0.0:
            return False
        if kmh > MAX_PLAUSIBLE_KMH:
            return False
        return True

    def update(self, kmh):
        if not self.is_valid(kmh):
            return False
        self.last_valid = kmh
        if not self.enabled:
            self.state = "armed"
            return False
        if self.state == "armed":
            if kmh >= self.trigger:
                self.state = "triggered"
                self.trigger_count += 1
                return True
        else:  # triggered
            if kmh < self.reset_speed:
                self.state = "armed"
        return False


class SpeedMonitor:
    def __init__(self):
        self.max_h_acc = 50.0
        self.max_s_acc = 5.0
        self.max_accel = 12.0
        self.accel_tol = 2.0
        self.gap_reset = 5.0
        self.alpha = 0.6
        self.rejections_before_resync = 2
        self.absolute_max_kmh = 300.0
        self.filtered = None
        self.last_ts = None
        self.consecutive_rejections = 0
        self.last_rejection = None

    def reset(self):
        self.filtered = None
        self.last_ts = None
        self.consecutive_rejections = 0
        self.last_rejection = None

    def _accept(self, kmh, ts):
        self.filtered = kmh
        self.last_ts = ts
        self.consecutive_rejections = 0
        self.last_rejection = None
        return kmh

    def process(self, speed_mps, ts, speed_acc=-1.0, h_acc=10.0):
        if not math.isfinite(speed_mps) or speed_mps < 0.0:
            self.last_rejection = "invalidSpeed"
            return None
        if not math.isfinite(h_acc) or h_acc < 0.0 or h_acc > self.max_h_acc:
            self.last_rejection = "poorHorizontalAccuracy"
            return None
        if math.isfinite(speed_acc) and speed_acc >= 0.0 and speed_acc > self.max_s_acc:
            self.last_rejection = "poorSpeedAccuracy"
            return None

        raw = speed_mps * MPS_TO_KMH
        if raw > self.absolute_max_kmh:
            self.last_rejection = "invalidSpeed"
            return None

        if self.filtered is None or self.last_ts is None:
            return self._accept(raw, ts)

        dt = ts - self.last_ts
        if dt <= 0.0 or dt > self.gap_reset:
            return self._accept(raw, ts)

        max_delta = (self.max_accel * dt + self.accel_tol) * MPS_TO_KMH
        if abs(raw - self.filtered) > max_delta:
            self.consecutive_rejections += 1
            if self.consecutive_rejections < self.rejections_before_resync:
                self.last_rejection = "implausibleJump"
                self.last_ts = ts
                return None
            return self._accept(raw, ts)

        self.consecutive_rejections = 0
        self.last_rejection = None
        smoothed = self.alpha * raw + (1.0 - self.alpha) * self.filtered
        self.filtered = smoothed
        self.last_ts = ts
        return smoothed


# ---------------------------------------------------------------- verificacao

FAILURES = []
PASSES = 0


def check(name, actual, expected):
    global PASSES
    ok = actual == expected
    if ok:
        PASSES += 1
    else:
        FAILURES.append(f"{name}: esperado {expected}, obtido {actual}")
    print(f"  [{'OK ' if ok else 'FALHA'}] {name}: {actual} (esperado {expected})")


def check_true(name, cond):
    global PASSES
    if cond:
        PASSES += 1
    else:
        FAILURES.append(name)
    print(f"  [{'OK ' if cond else 'FALHA'}] {name}")


def fires(speeds, trigger=100.0, hysteresis=5.0):
    c = KinKonController(trigger, hysteresis)
    n = 0
    for s in speeds:
        if c.update(s):
            n += 1
    assert n == c.trigger_count
    return n


def mps(kmh):
    return kmh / MPS_TO_KMH


print("=" * 68)
print("SECAO 16 -- cenarios obrigatorios da spec")
print("=" * 68)
check("99 -> 100", fires([99, 100]), 1)
check("100 -> 101", fires([100, 101]), 1)
check("100 -> 110 -> 120", fires([100, 110, 120]), 1)
check("100 -> 95", fires([100, 95]), 1)
check("100 -> 94 -> 100", fires([100, 94, 100]), 2)
check("100 -> 120 -> 94 -> 100", fires([100, 120, 94, 100]), 2)
check("100 -> 120 -> 99 -> 100", fires([100, 120, 99, 100]), 1)
check("velocidades invalidas",
      fires([-1.0, -0.5, float("nan"), float("inf"), float("-inf"), 500.0, 9999.0]), 0)

print()
print("=" * 68)
print("SECOES 5 / 6 / 29 / 30 -- regra fundamental")
print("=" * 68)
check("100->110->120->130 nao repete", fires([100, 110, 120, 130]), 1)
check("subida e descida completa",
      fires([90, 95, 99, 100, 101, 105, 110, 120, 130, 140, 130, 120, 110, 100, 99, 96, 95]), 1)
check("exemplo secao 6: 100->120->110->100->99->98->96->95",
      fires([100, 120, 110, 100, 99, 98, 96, 95]), 1)
check("oscilacao 99/100 x4", fires([99, 100, 99, 100, 99, 100, 99, 100]), 1)
check("ciclo completo com rearme",
      fires([100, 120, 110, 100, 99, 98, 96, 95, 94, 99, 100]), 2)
check("sequencia do modo de teste (secao 15)",
      fires([99, 100, 110, 120, 94, 100]), 2)

print()
print("=" * 68)
print("Estado, histerese e leituras invalidas")
print("=" * 68)
c = KinKonController()
check_true("inicia ARMADO", c.state == "armed")
check_true("99 nao dispara", not c.update(99))
check_true("100 dispara", c.update(100))
check_true("estado = TRIGGERED", c.state == "triggered")
check_true("130 nao redispara", not c.update(130))
check_true("95 NAO rearma (regra e speed < reset)", (c.update(95), c.state)[1] == "triggered")
check_true("94.9 rearma", (c.update(94.9), c.state)[1] == "armed")

c = KinKonController()
c.update(100)
c.update(-1)
check_true("leitura invalida preserva TRIGGERED", c.state == "triggered")
c.update(float("nan"))
check_true("NaN preserva TRIGGERED", c.state == "triggered")
c.update(94)
check_true("94 rearma depois dos invalidos", c.state == "armed")

check("gatilho 80 / hist 10: 80,75,71,80", fires([80, 75, 71, 80], 80, 10), 1)
check("gatilho 80 / hist 10: 80,69,80", fires([80, 69, 80], 80, 10), 2)
c = KinKonController(100, 0)
check_true("histerese 0 e elevada ao minimo", c.reset_speed < c.trigger)

c = KinKonController()
c.enabled = False
for s in [99, 100, 120, 94, 100]:
    c.update(s)
check("desligado nunca dispara", c.trigger_count, 0)

print()
print("=" * 68)
print("SECAO 9 -- filtro de GPS")
print("=" * 68)
m = SpeedMonitor()
v = m.process(mps(100), 0)
check_true("conversao m/s -> km/h exata", abs(v - 100.0) < 1e-9)

m = SpeedMonitor()
check_true("speed negativo descartado", m.process(-1, 0) is None)
check_true("precisao horizontal negativa descartada", m.process(mps(50), 1, h_acc=-1) is None)
check_true("precisao horizontal ruim descartada", m.process(mps(50), 2, h_acc=200) is None)
check_true("precisao de velocidade ruim descartada", m.process(mps(50), 3, speed_acc=40) is None)

m = SpeedMonitor()
t = 0.0
for _ in range(5):
    m.process(mps(90), t); t += 1
check_true("pico isolado 90 -> 250 rejeitado", m.process(mps(250), t) is None)
t += 1
rec = m.process(mps(91), t)
check_true("leitura coerente seguinte aceita", rec is not None and abs(rec - 91) < 2.0)

m = SpeedMonitor()
c = KinKonController()
t = 0.0
for kmh in [80, 80, 81, 80, 250, 80, 81]:
    f = m.process(mps(kmh), t)
    if f is not None:
        c.update(f)
    t += 1
check("pico de GPS nao dispara o Kin-Kon", c.trigger_count, 0)

m = SpeedMonitor()
t = 0.0
for _ in range(3):
    m.process(mps(40), t); t += 1
check_true("1o salto 40->110 rejeitado", m.process(mps(110), t) is None)
t += 1
res = m.process(mps(110), t)
check_true("2o salto consecutivo re-sincroniza em 110",
           res is not None and abs(res - 110.0) < 1.0)

m = SpeedMonitor()
c = KinKonController()
t = 0.0
m.process(mps(95), t); t += 1
amostras = 0
for _ in range(6):
    f = m.process(mps(105), t)
    if f is not None:
        amostras += 1
        c.update(f)
        if c.trigger_count > 0:
            break
    t += 1
check("aceleracao real 95->105 dispara", c.trigger_count, 1)
check_true(f"filtro responsivo: disparou em {amostras} amostra(s), limite 3", amostras <= 3)

m = SpeedMonitor()
m.process(mps(90), 0)
m.reset()
check_true("reset limpa o filtro", m.filtered is None)
v = m.process(mps(120), 100)
check_true("apos reset aceita novo valor cru", abs(v - 120.0) < 1e-9)

# Simulacao de viagem realista com ruido de GPS de +-1.5 km/h.
import random
random.seed(1234)
m = SpeedMonitor()
c = KinKonController()
t = 0.0
perfil = ([60] * 10 + list(range(60, 131, 2)) + [130] * 10 +
          list(range(130, 59, -2)) + [60] * 10 +
          list(range(60, 131, 2)) + [130] * 5)
for real in perfil:
    ruido = random.uniform(-1.5, 1.5)
    f = m.process(mps(max(0.0, real + ruido)), t, h_acc=8.0, speed_acc=1.0)
    if f is not None:
        c.update(f)
    t += 1
check("viagem realista com ruido: 2 excessos -> 2 disparos", c.trigger_count, 2)

print()
print("=" * 68)
if FAILURES:
    print(f"RESULTADO: {PASSES} passaram, {len(FAILURES)} FALHARAM")
    for f in FAILURES:
        print(f"  - {f}")
    raise SystemExit(1)
print(f"RESULTADO: todos os {PASSES} testes passaram.")
print("=" * 68)
