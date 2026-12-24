#!/usr/bin/env python3
"""Comprueba que cada texto de la app está en todos los idiomas."""
import re, sys
from pathlib import Path
raiz = Path(__file__).parent

def literal(s, i):
    """Lee la cadena Swift que empieza en s[i] == '"'. Devuelve (clave con {0}, {1}…, trozos interpolados, posición final)."""
    i += 1; clave = ""; trozos = []
    while s[i] != '"':
        if s[i] == "\\" and s[i + 1] == "(":
            j = i + 2; n = 1
            while n:
                if s[j] == '"': j = literal(s, j)[2]; continue
                n += (s[j] == "(") - (s[j] == ")"); j += 1
            clave += "{%d}" % len(trozos); trozos.append(s[i + 2:j - 1]); i = j
        elif s[i] == "\\": clave += {"n": "\n", '"': '"', "\\": "\\"}[s[i + 1]]; i += 2
        else: clave += s[i]; i += 1
    return clave, trozos, i + 1

def llamadas():
    for f in sorted((raiz / "Sources").rglob("*.swift")):
        s = f.read_text()
        for m in re.finditer(r'\btr\((?=")', s):
            es, _, i = literal(s, m.end())
            i = re.compile(r"\s*,\s*").match(s, i).end()
            if s[i] != '"': print("RARO", f.name, s[m.start():i + 40]); continue
            en, t, _ = literal(s, i)
            yield f.name, s.count("\n", 0, m.start()) + 1, es, en, t
        for m in re.finditer(r'\btr\((?!")', s): 
            if f.name != "Idioma.swift": print("RARO", f.name, s[m.start():m.start() + 90])
def opciones():
    """Los nombres de opciones y de proyectos, que se traducen por su cuenta."""
    s = (raiz / "Sources/Nucleo/Idioma.swift").read_text()
    for b in re.findall(r"private let (?:opciones|propios) = \[(.*?)\]", s, re.S): yield from re.findall(r'": "([^"]+)"', b)

if __name__ == "__main__":
    tabla, fallos = {}, []
    for n, l in enumerate((raiz / "Sources/Nucleo/Traducciones.swift").read_text().split('#"""\n')[1].split('\n"""#')[0].split("\n"), 1):
        p = l.replace("\\n", "\n").split("¦")
        if len(p) != 5 or p[4]: fallos.append(f"línea {n}: tienen que ser 4 textos, cada uno acabado en ¦"); continue
        if p[0] in tabla: fallos.append(f"repetida: {p[0]!r}")
        tabla[p[0]] = p[1:4]
        for t in p[1:4]:
            if sorted(re.findall(r"\{\d\}", t)) != sorted(re.findall(r"\{\d\}", p[0])): fallos.append(f"huecos distintos: {p[0]!r} / {t!r}")
            if (t[:1] == " ") != (p[0][:1] == " ") and p[0] != "%/h" and t[:1] != ",": fallos.append(f"espacio al principio: {t!r}")
            if (t[-1:] == " ") != (p[0][-1:] == " ") and t[-1:] != "’": fallos.append(f"espacio al final: {t!r}")
    usados = {x[3] for x in llamadas()} | set(opciones())
    fallos += [f"falta: {x!r}" for x in sorted(usados - set(tabla))] + [f"sobra: {x!r}" for x in sorted(set(tabla) - usados)]
    print("\n".join(fallos) or f"{len(usados)} textos, completos en todos los idiomas")
    sys.exit(bool(fallos))
