"""Check the built target, kernel config, UBI placement and actual squashfs."""
from pathlib import Path as P
import tarfile, hashlib, shutil, subprocess as sp, json, tempfile
tree=P('firmware')
board='xiaomi_redmi-router-ax6000-110m'
def only(paths):
    vals=list(paths)
    assert len(vals)==1,vals
    return vals[0]
def cmd(*argv):
    return sp.check_output(argv,text=True).strip()
image=only((tree/'bin/targets/mediatek/filogic').glob('*'+board+'-squashfs-sysupgrade.bin'))
assert image.stat().st_size < 96*1024**2, 'too little headroom for UBI and writable data'
kernel=only((tree/'build_dir').glob('target-*/linux-mediatek_filogic/linux-6.12.*/.config'))
settings=kernel.read_text().splitlines()
for key in 'DEBUG_INFO_BTF BPF_SYSCALL BPF_JIT NET_NS NET_CLS_BPF NET_ACT_BPF VETH'.split():
    assert any('CONFIG_'+key+'='+v in settings for v in 'ym'),key
dtbs=list(kernel.parent.parent.rglob('*mt7986a-xiaomi-redmi-router-ax6000-110m.dtb'))
assert dtbs,'missing board DTB'
for dt in dtbs:
    assert cmd('fdtget',dt,'/','compatible').split()[0]==board.replace('_',',')
    nodes=cmd('dtc','-q','-I','dtb','-O','dts',dt)
    assert 'mediatek,nmbm;' in nodes and 'ubi_kernel' not in nodes
    part=nodes.split('partition@600000 {')[1].split('};')[0]
    assert 'label = "ubi"' in part and 'reg = <0x600000 0x6e00000>' in part
with tempfile.TemporaryDirectory() as d:
    meta=P(d)/'metadata.json'
    sp.run([tree/'staging_dir/host/bin/fwtool','-i',meta,image],check=True)
    info=json.loads(meta.read_text())
    assert board.replace('_',',') in info['supported_devices'],info
    assert info['version']['version'].startswith('25.12.2'),info
    root=P(d)/'root.squashfs'
    with tarfile.open(image,'r:') as t:
        prefix='sysupgrade-'+board+'/'
        assert t.getmember(prefix+'kernel').size>1024**2
        with root.open('wb') as f:
            shutil.copyfileobj(t.extractfile(prefix+'root'),f)
    names=cmd('unsquashfs','-ls',root).splitlines()
    for item in ('usr/bin/honk-core','etc/init.d/honk','etc/init.d/openclash',
                 'etc/openclash/core/clash_meta','usr/share/luci/menu.d/luci-app-honk.json',
                 'www/luci-static/argon','etc/uci-defaults/zz-rb06-profile'):
        assert 'squashfs-root/'+item in names,item
    assert any('mt_wifi.ko' in n for n in names),'MTK Wi-Fi module missing'
    for item in ('usr/bin/honk-core','etc/openclash/core/clash_meta'):
        data=sp.check_output(['unsquashfs','-cat',root,item])
        assert len(data)>1024**2 and data[:4]==b'\x7fELF' and data[18:20]==b'\xb7\x00',item
    defaults=cmd('unsquashfs','-cat',root,'etc/uci-defaults/zz-rb06-profile')
    for setting in ("openclash.config.enable='0'", "honk.config.enabled='0'"):
        assert setting in defaults,setting
    print(f'Firmware {image.stat().st_size/2**20:.1f} MiB. Measure overlay on the device.')
    shutil.copy(meta,'provenance/')
optional=P('optional-kmods')
optional.mkdir(exist_ok=True)
for pkg in (tree/'bin/targets/mediatek/filogic').rglob('kmod-*'):
    if pkg.is_file() and pkg.suffix in {'.apk','.ipk'}:
        shutil.copy2(pkg,optional)
assert any(optional.glob('kmod-*')), 'missing kernel module packages'
(optional/'sha256sums').write_text(''.join(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+p.name+'\n' for p in sorted(optional.glob('kmod-*'))))
dest=P('result')
shutil.copytree('provenance',dest)
shutil.copy2(image,dest)
shutil.copy2(kernel,dest/'kernel.config')
shutil.copy2('rb06-2512/README.md',dest)
(dest/'sha256sums').write_text(''.join(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+p.name+'\n' for p in sorted(dest.iterdir()) if p.is_file()))
print(image, image.stat().st_size, 'bytes; static checks only, no hardware boot test.')
