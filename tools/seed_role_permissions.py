import json
from pathlib import Path

menu = json.loads(Path('lib/data/sider_meni.json').read_text(encoding='utf-8'))
routes = set()

def walk(node):
    if isinstance(node, dict):
        r = node.get('route')
        if isinstance(r, str) and r:
            routes.add(r)
        ch = node.get('children')
        if isinstance(ch, list):
            for c in ch:
                walk(c)
    elif isinstance(node, list):
        for c in node:
            walk(c)

walk(menu.get('sidebarMenu', []))

actions = ['view','add','edit','delete','pdf','download']

def supports_pdf(route: str) -> bool:
    return route.startswith('/sales/') or route.startswith('/accounts/transactions/')

rp = {}
for r in sorted(routes):
    rp[r] = {a: (supports_pdf(r) if a in ('pdf','download') else True) for a in actions}

roles_path = Path('lib/database/roles.json')
roles = json.loads(roles_path.read_text(encoding='utf-8'))
for role in roles:
    if role.get('id') == 'role_admin':
        role['routePermissions'] = rp

roles_path.write_text(json.dumps(roles, ensure_ascii=False), encoding='utf-8')
print(f"Seeded routePermissions for role_admin with {len(rp)} routes")
