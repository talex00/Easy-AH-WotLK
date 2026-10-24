#!/usr/bin/env python3
"""Offline smoke-test harness for the EasyAH 3.3.5a port.

Runs the real addon files (in TOC order) inside Lua 5.1 (lupa) against a
mock of the WoW 3.3.5a API (wow.lua), then executes the scenario in
scenario.py (login, AH open, searches, filters, posting, auctions/bids tabs,
cancel, tooltips, disenchant, slash commands, settings, AH close).

Requirements:
  pip install lupa
  WOW_FRAMEXML=/path/to/unpacked/3.3.5a/Interface/FrameXML
    (needs GlobalStrings.lua and Constants.lua of the 3.3.5a client;
     Blizzard files are not shipped with this repository)

Usage (from the repository root or from tests/):
  WOW_FRAMEXML=... python3 tests/run.py
"""
import os, sys
try:
    import lupa.lua51 as L
except ImportError:
    sys.exit('lupa is required: pip install lupa')

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.environ.get('EASYAH_DIR', os.path.dirname(HERE))
FRAMEXML = os.environ.get('WOW_FRAMEXML')
if not FRAMEXML or not os.path.isfile(os.path.join(FRAMEXML, 'GlobalStrings.lua')):
    sys.exit('Set WOW_FRAMEXML to a folder with the 3.3.5a GlobalStrings.lua and Constants.lua')

lua = L.LuaRuntime(unpack_returned_tuples=True)
_load = lua.eval('function(src, name) local f, e = loadstring(src, name); if not f then error(e) end; return f end')

def run_source(src, chunkname, *args):
    return _load(src, '@' + chunkname)(*args)

def run_file(path, chunkname=None, *args):
    src = open(path, encoding='utf-8', errors='replace').read()
    return run_source(src, chunkname or os.path.basename(path), *args)

run_file(os.path.join(FRAMEXML, 'GlobalStrings.lua'), 'GlobalStrings.lua')
# only the plain constant tables at the top of Constants.lua are needed
constants = open(os.path.join(FRAMEXML, 'Constants.lua'), encoding='utf-8', errors='replace').read().splitlines()
run_source('\n'.join(constants[:86]), 'Constants.lua')
run_file(os.path.join(HERE, 'wow.lua'), 'wow.lua')
H = lua.globals().HARNESS

toc = open(os.path.join(ADDON, 'EasyAH.toc'), encoding='utf-8').read().splitlines()
files = [l.strip() for l in toc if l.strip() and not l.startswith('#')]
traceback = lua.eval('function(f, ...) local args, n = {...}, select("#", ...); local ok, err = xpcall(function() return f(unpack(args, 1, n)) end, debug.traceback); return ok, err end')
load_errors = 0
for f in files:
    if not f.endswith('.lua'):
        continue
    path = os.path.join(ADDON, f.replace('\\', '/'))
    src = open(path, encoding='utf-8').read()
    chunk = lua.eval('function(src, name) return loadstring(src, name) end')(src, '@' + f)
    if isinstance(chunk, tuple):
        print('SYNTAX', chunk); load_errors += 1; continue
    ok, err = traceback(chunk, 'EasyAH', lua.table())
    if not ok:
        load_errors += 1
        print('LOAD ERROR in', f, '\n', err)
print('files loaded, load errors:', load_errors)
exec(open(os.path.join(HERE, 'scenario.py'), encoding='utf-8').read())
