#!/usr/bin/env python3
import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / 'App' / 'Sources' / 'APerfectLittleWorld'
WEB = ROOT / 'WebClient'
SERVER = ROOT / 'WebServer' / 'Sources' / 'APerfectLittleWorldWebServer'


def read(path: Path) -> str:
    return path.read_text(encoding='utf-8', errors='ignore')


def parse_app_tabs():
    vt = read(APP / 'Features/WorldViews/VillageTables.swift')
    m = re.search(r'enum Section\s*:\s*String,\s*CaseIterable\s*\{(.*?)\n\s*var navigationKey', vt, re.S)
    block = m.group(1) if m else vt
    items = []
    for m in re.finditer(r'\b([a-zA-Z_]\w*)\s*=\s*"([^"]+)"', block):
        items.append({'id': m.group(1), 'label': m.group(2)})
    nav = dict(re.findall(r'case \.(\w+):\s*"([^"]+)"', vt))
    return items, nav


def parse_web_tabs():
    html = read(WEB / 'index.html')
    items = []
    for m in re.finditer(r'<button[^>]*data-tab="([^"]+)"[^>]*>(.*?)</button>', html, re.S):
        label = re.sub('<[^<]+?>', '', m.group(2)).strip()
        items.append({'id': m.group(1), 'label': label})
    return items


def parse_app_actions():
    ec = read(APP / 'Application/EngineController.swift')
    actions = []
    allow = re.compile(r'^(rename|add|remove|set|toggle|open|start|stop|advance|pause|resume|build|upgrade|buy|sell|assign|load|create|delete|save|import|export|close|apply)')
    for m in re.finditer(r'\bfunc\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(([^)]*)\)\s*(?:->\s*[^\{]+)?\{', ec):
        name = m.group(1)
        if not allow.match(name):
            continue
        params = re.sub(r'\s+', ' ', m.group(2)).strip()
        actions.append({'name': name, 'params': params})
    # unique preserve order
    seen = set(); out = []
    for a in actions:
        k = (a['name'], a['params'])
        if k in seen:
            continue
        seen.add(k); out.append(a)
    return out


def parse_web_commands():
    gh = read(SERVER / 'GameHost.swift')
    m = re.search(r'enum WebCommand[\s\S]*?private enum CodingKeys', gh)
    block = m.group(0) if m else ''
    cmds = []
    for m in re.finditer(r'case\s+([A-Za-z_][A-Za-z0-9_]*)(\(([^)]*)\))?', block):
        cmds.append({'name': m.group(1), 'params': (m.group(3) or '').strip()})
    return cmds


def parse_webclient_command_uses():
    main = read(WEB / 'src/main.js')
    used = sorted(set(re.findall(r"type:\s*'([A-Za-z_][A-Za-z0-9_]*)'", main)))
    return used


def main_report():
    app_tabs, nav = parse_app_tabs()
    web_tabs = parse_web_tabs()
    app_actions = parse_app_actions()
    web_commands = parse_web_commands()
    web_client_cmds = parse_webclient_command_uses()

    app_tab_ids = [t['id'] for t in app_tabs]
    web_tab_ids = [t['id'] for t in web_tabs]
    missing_tabs = [t for t in app_tab_ids if t not in web_tab_ids]
    extra_tabs = [t for t in web_tab_ids if t not in app_tab_ids]

    server_cmd_names = {c['name'] for c in web_commands}
    missing_in_server = [c for c in web_client_cmds if c not in server_cmd_names]
    unused_server = [c['name'] for c in web_commands if c['name'] not in set(web_client_cmds)]

    # heuristic action coverage: names that appear as web command names
    web_cmd_name_set = server_cmd_names
    uncovered_actions = []
    for a in app_actions:
        n = a['name']
        # ignore obvious internal/non-ui
        if n in {'setMultiplayerSessionActive', 'startClock'}:
            continue
        # direct name match or close rename match
        candidates = {n, n.replace('Household', 'House'), n.replace('FairSouvenirPrice', 'setFairSouvenirPrice')}
        if not any(c in web_cmd_name_set for c in candidates):
            uncovered_actions.append(a)

    mainjs = read(WEB / 'src/main.js')
    mapjs = read(WEB / 'src/map3d.js')
    high = []
    if 'label.walkModeSoon' in mainjs:
        high.append('Walk-modus is placeholder (geen echte walk/interieur-flow).')
    if 'startScavenger' not in mainjs and 'scavengerHunt' not in mainjs.lower().replace('setscavengerhuntenabled',''):
        # rough
        pass
    if 'startScavenger' not in mainjs:
        high.append('Scavenger-hunt speel-flow ontbreekt in web (alleen settings-toggle aanwezig).')
    if 'telephone' not in mainjs.lower() and 'phone' not in mainjs.lower():
        high.append('Telefoon/telefooncel-interactie ontbreekt in web.')
    if 'interior' not in mainjs.lower():
        high.append('Interieur/walk-in flow ontbreekt in web client.')
    if not any(x in mapjs.lower() for x in ['weather', 'rain', 'snow', 'bridge', 'carriage', 'fair']):
        high.append('3D map is basisvormen; mist rijke scene-elementen (weer/kermis/brug/koets-visuals etc.).')
    if 'touch' not in (mainjs + mapjs).lower() and 'pointer' not in mapjs.lower():
        high.append('Touch/pointer-interactie moet gecontroleerd worden.')

    return {
        'summary': {
            'app_tabs': len(app_tabs),
            'web_tabs': len(web_tabs),
            'missing_tabs_in_web': missing_tabs,
            'extra_tabs_in_web': extra_tabs,
            'app_candidate_actions': len(app_actions),
            'webserver_commands': len(web_commands),
            'webclient_command_types_used': len(web_client_cmds),
        },
        'app_tabs': app_tabs,
        'web_tabs': web_tabs,
        'webserver_commands': web_commands,
        'webclient_command_types_used': web_client_cmds,
        'webclient_commands_missing_in_server': missing_in_server,
        'server_commands_not_used_by_webclient': unused_server,
        'app_actions_not_covered_by_webserver_command_name_heuristic': uncovered_actions,
        'high_level_gaps': high,
        'notes': [
            'Heuristisch rapport: naam-matching is geen bewijs van volledige UI-pariteit.',
            'Controleer vooral interactieve flows (walk/interieur/telefoon/scavenger/3D) handmatig of met browser-E2E.',
        ],
    }


def to_markdown(rep):
    s = rep['summary']
    lines = []
    lines.append('# Web parity report (App vs WebClient/WebServer)')
    lines.append('')
    lines.append('## Samenvatting')
    lines.append(f"- App tabs: {s['app_tabs']}")
    lines.append(f"- Web tabs: {s['web_tabs']}")
    lines.append(f"- Ontbrekende tabs in web: {', '.join(s['missing_tabs_in_web']) or 'geen'}")
    lines.append(f"- Extra tabs in web: {', '.join(s['extra_tabs_in_web']) or 'geen'}")
    lines.append(f"- App actie-methodes (heuristisch): {s['app_candidate_actions']}")
    lines.append(f"- WebServer commands: {s['webserver_commands']}")
    lines.append(f"- WebClient command-types gebruikt: {s['webclient_command_types_used']}")
    lines.append('')
    lines.append('## Grote gaten')
    for g in rep['high_level_gaps']:
        lines.append(f'- {g}')
    if not rep['high_level_gaps']:
        lines.append('- Geen grote gaten gedetecteerd door heuristiek.')
    lines.append('')
    lines.append('## WebServer commands')
    for c in rep['webserver_commands']:
        p = f"({c['params']})" if c['params'] else ''
        lines.append(f"- `{c['name']}{p}`")
    lines.append('')
    lines.append('## WebClient gebruikt command-types')
    for c in rep['webclient_command_types_used']:
        lines.append(f'- `{c}`')
    lines.append('')
    lines.append('## WebServer commands niet gebruikt door WebClient')
    for c in rep['server_commands_not_used_by_webclient']:
        lines.append(f'- `{c}`')
    if not rep['server_commands_not_used_by_webclient']:
        lines.append('- geen')
    lines.append('')
    lines.append('## App-acties zonder webserver-command (naam-heuristiek)')
    for a in rep['app_actions_not_covered_by_webserver_command_name_heuristic']:
        p = f"({a['params']})" if a['params'] else '()'
        lines.append(f"- `{a['name']}{p}`")
    if not rep['app_actions_not_covered_by_webserver_command_name_heuristic']:
        lines.append('- geen')
    lines.append('')
    lines.append('## Notities')
    for n in rep['notes']:
        lines.append(f'- {n}')
    return '\n'.join(lines) + '\n'


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--json', action='store_true')
    ap.add_argument('--out', help='Write report to file (markdown unless --json)')
    args = ap.parse_args()
    rep = main_report()
    out = json.dumps(rep, ensure_ascii=False, indent=2) + '\n' if args.json else to_markdown(rep)
    if args.out:
        Path(args.out).write_text(out, encoding='utf-8')
    print(out, end='')
