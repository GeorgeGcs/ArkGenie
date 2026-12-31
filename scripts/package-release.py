"""Verify the hvigor release outputs and assemble the offline distribution."""

import argparse
import hashlib
import io
import json
import re
import tarfile
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUTS = Path('build/default/outputs/default')
MODULES = ('core', 'genui', 'chat-ui', 'rich-markdown')
CARDS = Path('entry/src/main/resources/rawfile/cards')
MEDIA = CARDS.parent / 'media'


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def check_module(manifest, name, app):
    built = manifest['app']
    require(manifest['module']['name'] == name, f'Unexpected module for {name}')
    require(built['buildMode'] == 'release' and built['debug'] is False,
            f'{name} must be built in release mode')
    for key in ('versionName', 'versionCode'):
        require(built[key] == app[key], f'{name} has a stale {key}')


def check_har(data, module, app, licenses):
    name = module.replace('-', '_')
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        def read(path):
            return archive.extractfile('package/' + path).read()

        check_module(json.loads(read('src/main/module.json')), name, app)
        package = json.loads(read('oh-package.json5'))
        meta = package['metadata']
        require(package['name'] == '@arkgenie/' + module, f'Wrong package for {module}')
        require(package['version'] == app['versionName'], f'Stale HAR for {module}')
        require(meta['byteCodeHar'] is True and meta['debug'] is False and
                meta['useNormalizedOHMUrl'] is True and package['compatibleSdkVersion'] == 20,
                f'Unexpected build options for {module}')
        require(read('Index.d.ets') and read('ets/modules.abc'), f'Incomplete HAR for {module}')
        require('@ohos/mpchart' not in package['dependencies'], f'Demo dependency leaked into {module}')
        if module == 'rich-markdown':
            source = json.loads((ROOT / module / 'oh-package.json5').read_bytes())
            require(package['dependencies'].get('@luvi/lv-markdown-in') ==
                    source['dependencies']['@luvi/lv-markdown-in'], 'Stale Markdown engine')
        for dependency in package['dependencies']:
            if dependency.startswith('@arkgenie/'):
                require(meta['dependencyPkgVersion'][dependency] == app['versionName'],
                        f'{module} uses a stale {dependency}')
        for path, content in licenses.items():
            if path.startswith(module + '/'):
                require(read(path.split('/', 1)[1]).splitlines() == content.splitlines(),
                        f'HAR license mismatch for {path}')


def check_hap(data, app, licenses, cards, media):
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        require(archive.testzip() is None, 'HAP failed CRC validation')
        manifest = json.loads(archive.read('module.json'))
        check_module(manifest, 'entry', app)
        require(manifest['app']['bundleName'] == app['bundleName'] and
                archive.getinfo('ets/modules.abc').file_size, 'Invalid demo HAP')
        for path, content in licenses.items():
            name = 'resources/rawfile/third_party/' + Path(path).name
            require(archive.read(name).splitlines() == content.splitlines(), f'HAP license mismatch for {name}')
        for path, content in cards.items():
            name = 'resources/rawfile/cards/' + Path(path).name
            require(json.loads(archive.read(name)) == json.loads(content), f'Stale demo card {name}')
        for path, content in media.items():
            name = 'resources/rawfile/media/' + Path(path).name
            require(archive.read(name) == content, f'Stale demo media {name}')
            require(archive.getinfo(name).compress_type == zipfile.ZIP_STORED,
                    f'Media must be readable through a raw file descriptor: {name}')


def examples():
    for mode, modules in [('native', MODULES[:-1]), ('enhanced', MODULES)]:
        paths = {'@arkgenie/' + m: 'libs/' + m.replace('-', '_') + '.har' for m in modules}
        deps = {k: 'file:./' + v for k, v in paths.items()}
        # Resolve source-relative references carried by transitive HAR dependencies.
        overrides = {'@arkgenie/' + m: deps['@arkgenie/' + m] for m in modules[:-1]}
        entry = {k: 'file:../' + v for k, v in paths.items()}
        configs = {
            'oh-package.json5': {'dependencies': deps, 'overrides': overrides},
            'entry/oh-package.json5': {'dependencies': entry}
        }
        for path, config in configs.items():
            yield f'examples/{mode}/{path}', (json.dumps(config, indent=2) + '\n').encode()


def sums(files):
    return ''.join(f'{hashlib.sha256(data).hexdigest()}  {path}\n'
                   for path, data in sorted(files.items())).encode()


def read_text_file(path):
    # Git can check out the same file with LF or CRLF on different machines.
    return path.read_bytes().replace(b'\r\n', b'\n')


def assemble():
    app = json.loads((ROOT / 'AppScope/app.json5').read_bytes())['app']
    version = app['versionName']
    require(re.fullmatch(r'\d+\.\d+\.\d+', version), 'Expected a numeric release version')
    for module in ('', 'entry', *MODULES):
        package = json.loads((ROOT / module / 'oh-package.json5').read_bytes())
        require(package['version'] == version, f'Version mismatch in {module}/oh-package.json5')

    files = {name: read_text_file(ROOT / name) for name in (
        'README.md', 'LICENSE', 'CHANGELOG.md', 'THIRD_PARTY_NOTICES.md', 'tests/README.md')}
    for doc in (ROOT / 'docs/guide').glob('*.md'):
        files[doc.relative_to(ROOT).as_posix()] = read_text_file(doc)
    for image in set(re.findall(r'\((docs/images/[\w-]+\.jpeg)\)', files['README.md'].decode())):
        files[image] = (ROOT / image).read_bytes()

    licenses = {}
    for module in (*MODULES, 'entry'):
        folder = ROOT / module / 'src/main/resources/rawfile/third_party'
        for path in (*folder.glob('*.LICENSE'), *folder.glob('*.NOTICE')):
            licenses[path.relative_to(ROOT).as_posix()] = read_text_file(path)
    for path in re.findall(r'\(([^)]+\.(?:LICENSE|NOTICE))\)', files['THIRD_PARTY_NOTICES.md'].decode()):
        require(licenses.get(path), f'Missing license {path}')
    cards = {p.relative_to(ROOT).as_posix(): read_text_file(p) for p in (ROOT / CARDS).glob('*.json')}
    require(licenses and cards, 'Missing licenses or demo cards')
    files.update(licenses)
    files.update(cards)
    media = {(MEDIA / name).as_posix(): (ROOT / MEDIA / name).read_bytes()
             for name in ('lake.m4a', 'sunset.mp4')}
    files.update(media)
    # The demo can be copied onto a blank Stage app. Minimal host configs
    # remain independent of MPChart, including the enhanced Markdown example.
    demo = ROOT / 'entry/src/main'
    for source in (demo / 'ets').rglob('*.ets'):
        files[source.relative_to(ROOT).as_posix()] = read_text_file(source)
    config = files['entry/src/main/ets/config/DemoConfig.ets'].decode()
    require("static apiKey: string = '';" in config and 'static useMock: boolean = true;' in config,
            'Restore the offline demo defaults before packaging')
    image = 'entry/src/main/resources/base/media/lake_ride.svg'
    files[image] = read_text_file(ROOT / image)
    files.update(examples())
    demo_entry = json.loads(files['examples/enhanced/entry/oh-package.json5'])
    chart = json.loads((ROOT / 'entry/oh-package.json5').read_bytes())['dependencies']['@ohos/mpchart']
    demo_entry['dependencies']['@ohos/mpchart'] = chart
    files['examples/demo/entry/oh-package.json5'] = (json.dumps(demo_entry, indent=2) + '\n').encode()
    files['examples/demo/oh-package.json5'] = files['examples/enhanced/oh-package.json5']
    for module in MODULES:
        name = module.replace('-', '_') + '.har'
        data = (ROOT / module / OUTPUTS / name).read_bytes()
        check_har(data, module, app, licenses)
        files['libs/' + name] = data

    hap = (ROOT / 'entry' / OUTPUTS / 'entry-default-unsigned.hap').read_bytes()
    check_hap(hap, app, licenses, cards, media)
    files['SHA256SUMS'] = sums(files)
    output = io.BytesIO()
    with zipfile.ZipFile(output, 'w') as archive:
        for path, data in sorted(files.items()):
            info = zipfile.ZipInfo(path)
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            archive.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED)
    return {f'ArkGenie-{version}-HAR.zip': output.getvalue(),
            f'ArkGenie-{version}-Demo-unsigned.hap': hap}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT / 'build/release')
    output = parser.parse_args().output.resolve()
    artifacts = assemble()
    artifacts['SHA256SUMS'] = sums(artifacts)
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output) as staging:
        for name, data in artifacts.items():
            (Path(staging) / name).write_bytes(data)
        for name in artifacts:
            print((Path(staging) / name).replace(output / name))


if __name__ == '__main__':
    main()
