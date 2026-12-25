"""Run on macOS to validate the app dictionaries before packaging."""
from pathlib import Path
import plistlib
import re
import subprocess

root = Path(__file__).resolve().parents[1]
languages = ('it', 'en', 'fr', 'de')

def read(path):
    data = subprocess.check_output(['plutil', '-convert', 'binary1', '-o', '-', path])
    return plistlib.loads(data)

def placeholders(text):
    return re.findall(r'%(?:%|@|(?:0?\d*)d)', text)

tables = {lang: read(root / 'Shared/Locales' / (lang + '.lproj') / 'Localizable.strings')
          for lang in languages}
for lang, entries in tables.items():
    assert entries.keys() == tables['it'].keys(), lang
    for key, translation in entries.items():
        assert translation.strip(), (lang, key)
        assert placeholders(key) == placeholders(translation), (lang, key, translation)

for directory in ['Shared', 'AltoBar', 'ClipBar', 'NetBar', 'TokenBar', 'ToolBar']:
    for path in (root / directory).glob('*.swift'):
        for key in re.findall(r'NSLocalizedString\(\s*"([^"]+)"', path.read_text()):
            assert key in tables['it'], (path, key)

for key in re.findall(r'case \w+ = "([^"]+)"', (root/'ToolBar/Export.swift').read_text()):
    assert key in tables['it'] or key in ('JPEG','PNG','HEIC','WebP'), key
print(len(tables['it']), 'keys checked in', ', '.join(languages))
