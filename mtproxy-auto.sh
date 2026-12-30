#!/usr/bin/env bash
# =============================================================================
#  mtproxy-auto.sh —— 原版交互式 MTProxyTLS 安装 + 自动配自启
#
#  交互流程与上游 ellermister/mtproxy 的 mtproxy.sh 完全一致:
#    选代理模式 -> 选程序版本 -> 填端口 -> 填管理端口 -> 填伪装域名 -> 填 TAG
#  唯一区别: 装完启动后, 自动把「开机自启 + 分钟级守护」配好, 无需手动操作。
#
#  用法:
#    bash mtproxy-auto.sh            # 首次: 拉取原版脚本 + 交互安装 + 自动配自启
#    bash mtproxy-auto.sh start      # 转发给原版 mtproxy.sh 的其他子命令
#    bash mtproxy-auto.sh debug      # 调试运行
#    bash mtproxy-auto.sh reinstall  # 重新配置
# =============================================================================
set -u

WORKDIR="/home/mtproxy"
ORIG="mtproxy.sh"
URL_MT="https://raw.githubusercontent.com/ellermister/mtproxy/master/mtproxy.sh"

log()  { printf '\033[32m[+] %s\033[0m\n' "$*"; }
warn() { printf '\033[33m[!] %s\033[0m\n' "$*"; }

[[ ${EUID} -eq 0 ]] || { echo "请用 root 执行: sudo bash $0" >&2; exit 1; }

mkdir -p "${WORKDIR}"
cd "${WORKDIR}" || exit 1

# 没有原版脚本就先拉取
if [[ ! -f ${ORIG} ]]; then
  log "拉取原版 mtproxy.sh"
  curl -fsSL --retry 3 -o "${ORIG}" "${URL_MT}" || { echo "下载 mtproxy.sh 失败" >&2; exit 1; }
  chmod +x "${ORIG}"
fi

# 原版脚本自带的 bootstrap: 目录里只有脚本时会自动下载完整项目(web.sh 等)
# 直接执行原版脚本, 参数原样透传, 交互流程不变
bash "${ORIG}" "$@"
rc=$?

# 仅在「无参数(首次交互安装)」或 reinstall 后, 自动补配自启
if [[ $# -eq 0 || "${1:-}" == "reinstall" ]]; then
  if [[ -f ${WORKDIR}/config ]]; then
    log "检测到配置已生成, 自动配置开机自启与分钟级守护"
    touch /etc/rc.local
    if ! grep -q "cd ${WORKDIR} && bash ${ORIG} start" /etc/rc.local; then
      echo "cd ${WORKDIR} && bash ${ORIG} start > /dev/null 2>&1 &" >> /etc/rc.local
    fi
    chmod +x /etc/rc.local

    CRONLINE="* * * * * cd ${WORKDIR} && bash ${ORIG} start > /dev/null 2>&1 &"
    if ! crontab -l 2>/dev/null | grep -qF "cd ${WORKDIR} && bash ${ORIG} start"; then
      ( crontab -l 2>/dev/null; echo "${CRONLINE}" ) | crontab -
    fi
    log "自启已配好: /etc/rc.local + crontab 分钟级守护"
  else
    warn "未检测到 config, 可能安装未完成, 未配置自启"
  fi
fi

exit ${rc}
