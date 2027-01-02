"""Where the file of a model lies, for everything that writes or reads one. The game finds it with scripts/models.gd, whose list
of folders is read here."""
import os, re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.realpath(os.path.join(HERE, '../../assets/models'))


def folders():
    """The folders whose models go by their names alone."""
    with open(os.path.join(HERE, '../../scripts/models.gd'), encoding='utf-8') as f:
        return re.findall(r'"([^"]+)"', f.read().split('const FOLDERS := [')[1].split(']')[0])


def file(out, name, new='buildings'):
    """The path of `name`.glb for a tool that works in `out`. In any folder but assets/models itself: right there. In assets/models:
    where the model lies already. A new one goes to `new`, a trim to its folder and a trophy to its own: move what belongs elsewhere."""
    if os.path.realpath(out) != ROOT or '/' in name:
        return os.path.join(out, name + '.glb')
    for folder in folders():
        path = os.path.join(ROOT, folder, name + '.glb')
        if os.path.exists(path):
            return path
    new = 'buildings/trims' if name.startswith('trim_') else 'trophies' if name.startswith('trophy_') else new
    return os.path.join(ROOT, new, name + '.glb')
