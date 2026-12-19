from pathlib import Path as P
import sys
device='xiaomi_redmi-router-ax6000-110m'
target='CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_'+device
required=['kmod-mt_wifi','luci-app-mtwifi-cfg','luci-theme-argon','dnsmasq-full','ip-full']
modules=['CONFIG_PACKAGE_kmod-'+n for n in ('sched-bpf','veth','nft-queue','nfnetlink-queue')]
excluded=['luci-app-openclash','openclash','mihomo','clash','clash-meta','honk','honk-core',
          'luci-app-honk','luci-lib-daeuniverse','doona','v2ray-geoip','v2ray-geosite']
checks=[target,'CONFIG_KERNEL_DEBUG_INFO_BTF','CONFIG_KERNEL_NET_NS']+['CONFIG_PACKAGE_'+i for i in required]
cfg=P('.config')
if len(sys.argv)>1:
    lines=cfg.read_text().splitlines()
    missing=[i for i in checks if i+'=y' not in lines]
    assert not missing, 'Kconfig dropped required options: '+str(missing)
    assert [i for i in lines if i.startswith('CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_') and i.endswith('=y')]==[target+'=y']
    forbidden=[i for i in excluded if any('CONFIG_PACKAGE_'+i+'='+v in lines for v in 'ym')]
    assert not forbidden, 'unexpected proxy packages '+str(forbidden)
    assert all(any(k+'='+v in lines for v in 'my') for k in modules), 'missing optional kmods'
    sys.exit(0)
base=P('defconfig/mt7986-ax6000.config').read_text().splitlines()
extra=['luci','luci-ssl','luci-compat','luci-i18n-base-zh-cn','luci-app-argon-config',
       'luci-i18n-argon-config-zh-cn','kmod-sched-core','firewall4',
       'kmod-inet-diag','kmod-nft-socket','kmod-nft-nat','ca-bundle','curl']
yes=checks+['CONFIG_PACKAGE_'+s for s in extra]+['CONFIG_'+s for s in (
    'KERNEL_DEBUG_INFO KERNEL_NAMESPACES KERNEL_BPF_EVENTS KERNEL_CGROUP_BPF '
    'TARGET_ROOTFS_SQUASHFS BUILD_LOG LUCI_LANG_zh_Hans').split()]
no=['CONFIG_PACKAGE_'+s for s in ['dnsmasq','ip-tiny','luci-theme-bootstrap-mod',
    'luci-app-upnp','luci-i18n-upnp-zh-cn','miniupnpd']+excluded]+['CONFIG_KERNEL_DEBUG_INFO_REDUCED',
    'CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES','CONFIG_TARGET_ROOTFS_INITRAMFS','CONFIG_KERNEL_DEVMEM']
out=[l for l in base if not l.startswith(('CONFIG_TARGET_DEVICE_','# CONFIG_TARGET_DEVICE_'))
     and l.removeprefix('# ').split(' ')[0].split('=')[0] not in yes+no+modules]
out.extend(k+'=m' for k in modules)
out.extend(k+'=y' for k in yes)
out.extend('# '+k+' is not set' for k in no)
cfg.write_text('\n'.join(out)+'\n')
u=P('files/etc/uci-defaults/zz-rb06-profile')
u.parent.mkdir(exist_ok=True,parents=True)
u.write_text("""#!/bin/sh
uci -q set network.lan.ipaddr='192.168.6.1'
uci -q set luci.main.mediaurlbase='/luci-static/argon'
for cfg in network luci; do uci -q commit "$cfg"; done
exit 0
""")
u.chmod(0o755)
