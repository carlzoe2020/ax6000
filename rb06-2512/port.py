"""Overlay the tracked MTK delta and derive a single 110 MiB board from stock."""
from pathlib import Path as P
import subprocess as sp

def git(*args):
    return sp.check_output(['git', *args])
def adapt():
    base=P('target/linux/mediatek')
    stock='xiaomi_redmi-router-ax6000-stock'
    new=stock.replace('stock','110m')
    stem='mt7986a-'+stock.replace('_','-')
    dts=(base/'dts'/(stem+'.dts')).read_text()
    assert 'mediatek,nmbm;' in dts and 'partition@5c0000' in dts
    dts=dts.split('partition@600000 {')[0].replace('stock layout','110m layout').replace('ax6000-stock','ax6000-110m')
    dts+='''partition@600000 {
        label = "ubi";
        reg = <0x600000 0x6e00000>;
    };
};
'''
    (base/'dts'/(stem.replace('stock','110m')+'.dts')).write_text(dts)
    mk=base/'image/filogic.mk'
    text=mk.read_text()
    entry=text.split('define Device/'+stock+'\n')[1].split('TARGET_DEVICES += '+stock)[0]
    assert 'sysupgrade-tar | append-metadata' in entry
    entry=entry.split('ifeq ($(IB),)')[0].replace('ax6000-stock','ax6000-110m').replace('stock layout','110m layout')
    mk.write_text(text+'\ndefine Device/'+new+'\n'+entry+
                  '  IMAGES := sysupgrade.bin\n  IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata\nendef\nTARGET_DEVICES += '+new+'\n')
    # Inherit port and MAC mappings, never the stock two-partition upgrade case.
    board=base/'filogic/base-files/etc/board.d'
    for path in board.glob('*'):
        if not path.is_file():
            continue
        data=path.read_text()
        key='xiaomi,redmi-router-ax6000-stock|\\'
        if key in data:
            path.write_text(data.replace(key,key.replace('stock','110m')+'\n\t'+key))
    assert (board/'02_network').read_text().count('xiaomi,redmi-router-ax6000-110m')>=2
    upgrade=(base/'filogic/base-files/lib/upgrade/platform.sh').read_text()
    assert '*)\n\t\tnand_do_upgrade "$1"' in upgrade
    assert '*)\n\t\tnand_do_platform_check "$board" "$1"' in upgrade

if __name__=='__main__':
    donor='6b6cb49719cc3ec228ee373fe767ddf48c525a70'
    names=set(P('../paths0').read_bytes().split(b'\0'))-{b''}
    tracked=set(git('ls-files','-z').split(b'\0'))
    available=set(git('ls-tree','-rz','--name-only',donor).split(b'\0'))
    paths=sorted((names & (tracked|available)) | {p for p in available if p.startswith(b'defconfig/')})
    assert b'defconfig/mt7986-ax6000.config' in paths
    sp.run(['git','--literal-pathspecs','restore','--source='+donor,'--staged','--worktree',
            '--pathspec-from-file=-','--pathspec-file-nul'],input=b'\0'.join(paths)+b'\0',check=True)
    adapt()
