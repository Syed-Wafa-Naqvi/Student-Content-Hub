"""Module find_missing.py: backend logic for Student Content Hub."""
import ast, pathlib

ROOT = pathlib.Path(".")
APPS = ["authentication", "resources", "ratings", "reports", "core_project"]

def defined_names(path):
    if not path.exists():
        return None
    tree = ast.parse(path.read_text())
    names = set()
    for n in tree.body:
        if isinstance(n, (ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)):
            names.add(n.name)
        elif isinstance(n, ast.Assign):
            names.update(t.id for t in n.targets if isinstance(t, ast.Name))
        elif isinstance(n, ast.AnnAssign) and isinstance(n.target, ast.Name):
            names.add(n.target.id)
        elif isinstance(n, (ast.Import, ast.ImportFrom)):
            names.update((a.asname or a.name).split(".")[0] for a in n.names)
    return names

for app in APPS:
    for f in sorted((ROOT / app).glob("*.py")):
        for n in ast.walk(ast.parse(f.read_text())):
            if not isinstance(n, ast.ImportFrom) or not n.module:
                continue
            if n.level == 1:
                target = ROOT / app / (n.module.replace(".", "/") + ".py")
            elif n.level == 0 and n.module.split(".")[0] in APPS:
                target = ROOT / (n.module.replace(".", "/") + ".py")
            else:
                continue
            names = defined_names(target)
            if names is None:
                print(f"MISSING FILE   {f}  ->  {target}")
                continue
            for a in n.names:
                if a.name != "*" and a.name not in names:
                    print(f"MISSING NAME   {f}  ->  '{a.name}' not in {target}")
