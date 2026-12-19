"""Integrate upstream honk init/LuCI files, and verify both release binaries."""
from pathlib import Path as P
import subprocess as sp
import hashlib, tarfile, json, shutil, gzip, re, io

def fetch(url):
    return sp.check_output(['curl','-fsSL','--retry','4','--max-time','240',url])
def download(repo,ref,pattern):
    info=json.loads(fetch('https://api.github.com/repos/'+repo+'/releases/'+ref))
    candidates=[a for a in info['assets'] if re.fullmatch(pattern,a['name'])]
    assert len(candidates)==1,[a['name'] for a in info['assets']]
    a=candidates[0]
    url=a['browser_download_url']
    assert url.startswith('https://github.com/'+repo+'/releases/download/')
    data=fetch(url)
    digest='sha256:'+hashlib.sha256(data).hexdigest()
    assert a.get('digest')==digest, 'missing or mismatched release digest for '+url
    with open('../provenance/assets.txt','a') as log:
        print(digest,url,file=log)
    return data
def binary(path,data):
    assert data[:6]==b'\x7fELF\x02\x01' and data[18:20]==b'\xb7\x00', 'expected AArch64 ELF'
    path.parent.mkdir(exist_ok=True,parents=True)
    path.write_bytes(data)
    path.chmod(0o755)

for pkg in ['honk','luci-app-honk','luci-lib-daeuniverse','vmlinux-btf-builtin']:
    shutil.copytree(P('../dae')/pkg,P('package')/pkg)
h=P('package/honk')
mk=h/'Makefile'
source=mk.read_text()
assert 'v0.1.0-beta.7' in source
source=source.replace('+vmlinux-btf ', '+vmlinux-btf-builtin ')
# Use the project's release with eBPF and embedded doona, no local Rust toolchain.
source=source[:source.index('define Build/Prepare')]+'''define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
	$(CP) $(PKG_DIR)/prebuilt/* $(PKG_BUILD_DIR)/
endef

define Build/Compile
endef

'''+source[source.index('define Package/honk/conffiles'):]
mk.write_text(source)
data=download('daeuniverse/honk','tags/v0.1.0-beta.7',r'honk-core-.*-aarch64-unknown-linux-musl-full\.tar\.gz')
with tarfile.open(fileobj=io.BytesIO(data),mode='r:gz') as t:
    def read(name):
        member,=[m for m in t if m.isfile() and len(P(m.name).parts)==2 and P(m.name).name==name]
        return t.extractfile(member).read()
    binary(h/'prebuilt/honk-core',read('honk-core'))
    (h/'prebuilt/LICENSE').write_bytes(read('LICENSE'))
data=download('MetaCubeX/mihomo','latest',r'mihomo-linux-arm64-v[0-9.]+\.gz')
binary(P('files/etc/openclash/core/clash_meta'),gzip.decompress(data))
