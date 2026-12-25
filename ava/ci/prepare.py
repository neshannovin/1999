from pathlib import Path
import hashlib, urllib.request, tarfile, io, base64, time

web = Path('web')
def fetch(url):
    for i in range(4):
        try:
            with urllib.request.urlopen(url,timeout=90) as response:
                return response.read()
        except OSError:
            if i == 3:
                raise
            time.sleep(3*(i+1))

wasm = fetch('https://raw.githubusercontent.com/dkaraush/tinyasr/39021c5372df3d311c9968583c60331e03ab097b/web/tinyasr.wasm')
if hashlib.sha1(b'blob '+str(len(wasm)).encode()+b'\0'+wasm).hexdigest() != '6c9551ff018670cd817e98622a7c37583d1b3834':
    raise RuntimeError('Unexpected TinyASR WebAssembly file')
(web/'tinyasr.wasm').write_bytes(wasm)
package = fetch('https://registry.npmjs.org/@browsermt/bergamot-translator/-/bergamot-translator-0.4.9.tgz')
if base64.b64encode(hashlib.sha512(package).digest()).decode() != 'bNuuCwM/JnsIYQCKXcYKFT4Qc5vLMoB8Nbvz8ReIgs7xzebK8Sa+R8iEK8mLvNBe/WaZ6zrPaUQilLsRT/ea8Q==':
    raise RuntimeError('Unexpected Bergamot package')
(web/'worker').mkdir(exist_ok=True)
with tarfile.open(fileobj=io.BytesIO(package),mode='r:gz') as package:
    for name in ['translator-worker.js','bergamot-translator-worker.js','bergamot-translator-worker.wasm']:
        (web/'worker'/name).write_bytes(package.extractfile('package/worker/'+name).read())
