#!/usr/bin/env python3
"""
build_res.py - rigenera HoloObj.res (risorse incorporate nell'exe) senza RAD Studio.

Legge HoloObj.rc (righe NOME RCDATA "percorso") e scrive HoloObj.res nel formato
delle risorse Win32 (lo stesso prodotto da brcc32: tipo RT_RCDATA = 10, nome in
maiuscolo, lingua 0x0409, flag 0x0030). E' l'alternativa a TOOLS\\build_res.bat
per chi non ha brcc32 nel PATH; il risultato si collega con {$R HoloObj.res}.

Uso (da qualsiasi cartella):
    python TOOLS/build_res.py
"""
import os, re, struct, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RT_RCDATA = 10
LANG_ID = 0x0409
MEMORY_FLAGS = 0x0030


def pad4(data):
    return data + b'\0' * (-len(data) % 4)


def entry(name, data):
    """Una risorsa: intestazione (dimensioni, tipo, nome, campi fissi) e dati, allineati a 4 byte."""
    ident = struct.pack('<HH', 0xFFFF, RT_RCDATA) + name.upper().encode('utf-16-le') + b'\0\0'
    ident = pad4(ident)
    fixed = struct.pack('<IHHII', 0, MEMORY_FLAGS, LANG_ID, 0, 0)
    header = struct.pack('<II', len(data), 8 + len(ident) + len(fixed)) + ident + fixed
    return pad4(header + data)


def main():
    rc = open(os.path.join(ROOT, 'HoloObj.rc'), encoding='utf-8').read()
    rc = re.sub(r'/\*.*?\*/', '', rc, flags=re.S)
    items = re.findall(r'^\s*(\w+)\s+RCDATA\s+"([^"]+)"', rc, re.M)
    if not items:
        sys.exit('HoloObj.rc: nessuna risorsa RCDATA trovata')
    out = struct.pack('<IIHHHHIHHII', 0, 32, 0xFFFF, 0, 0xFFFF, 0, 0, 0, 0, 0, 0)
    for name, path in items:
        path = path.replace('\\\\', os.sep).replace('\\', os.sep)
        with open(os.path.join(ROOT, path), 'rb') as f:
            out += entry(name, f.read())
        print('%-16s %s' % (name, path))
    with open(os.path.join(ROOT, 'HoloObj.res'), 'wb') as f:
        f.write(out)
    print('Scritto HoloObj.res (%d risorse). Ricompilare il progetto.' % len(items))


if __name__ == '__main__':
    main()
