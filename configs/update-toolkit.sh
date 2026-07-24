#!/bin/bash
set -euo pipefail

readonly B="\033[1m"
readonly G="\033[1;32m"
readonly R="\033[1;31m"
readonly C="\033[1;34m"
readonly N="\033[0m"

log()  { printf "${B}${C}::${N} ${B}%s${N}\n" "$*"; }
info() { printf "   ${G}->${N} %s\n" "$*"; }
done_msg() { printf "   ${C}<-${N} %s\n" "$*"; }
err()  { printf "${B}${R}error:${N} %s\n" "$*" >&2; exit 1; }

[ -r /etc/profile.d/profile.sh ] && . /etc/profile.d/profile.sh

export LD_PRELOAD=""
SUDO=""
[ "$(id -u)" -eq 0 ] || SUDO="sudo -E env PATH=$PATH"

update_system() {
    log "Synchronizing package databases & upgrading system"
    $SUDO pacman -Syu --noconfirm || err "pacman upgrade failed"
    $SUDO pkgfile -u || err "pkgfile update failed"
    
    log "Upgrading AUR packages"
    if [ "$(id -u)" -eq 0 ]; then
        sudo -u nevalyx env PATH="$PATH" paru -Sua --noconfirm || err "paru AUR upgrade failed"
    else
        paru -Sua --noconfirm || err "paru AUR upgrade failed"
    fi
}

update_rust() {
    info "Upgrading Rust toolchain & Cargo binaries"
    $SUDO env RUSTUP_HOME=/opt/rustup rustup update > /tmp/update-rust.log 2>&1
    $SUDO env CARGO_HOME=/opt/cargo CARGO_INSTALL_ROOT=/usr/local cargo install-update -a >> /tmp/update-rust.log 2>&1
    done_msg "Cargo updates finished"
}

update_go() {
    info "Upgrading Go binaries"
    $SUDO env GOBIN=/opt/go/bin GOPATH=/opt/go gup update > /tmp/update-go.log 2>&1
    $SUDO strip /opt/go/bin/* 2>/dev/null || true
    done_msg "Go updates finished"
}

update_python() {
    info "Upgrading Python tools via uv and pipx"
    $SUDO mkdir -p /tmp/nf-wheel
    $SUDO env UV_TOOL_DIR=/opt/uv-tools UV_TOOL_BIN_DIR=/usr/local/bin uv tool upgrade --all > /tmp/update-python.log 2>&1
    $SUDO env PIPX_HOME=/opt/pipx PIPX_BIN_DIR=/usr/local/bin pipx upgrade-all >> /tmp/update-python.log 2>&1 || true
    done_msg "Python updates finished"
}

update_ruby() {
    info "Upgrading global Ruby gems"
    $SUDO env RBENV_ROOT=/opt/rbenv gem update --system >> /tmp/update-ruby.log 2>&1
    $SUDO env RBENV_ROOT=/opt/rbenv gem update wpscan evil-winrm cmsscan > /tmp/update-ruby.log 2>&1
    done_msg "Ruby updates finished"
}

update_java() {
    if [ -s "/opt/sdkman/bin/sdkman-init.sh" ]; then
        info "Upgrading Java environments"
        $SUDO bash -c 'source /opt/sdkman/bin/sdkman-init.sh && sdk update' > /tmp/update-java.log 2>&1
        done_msg "Java updates finished"
    fi
}

update_git_repos() {
    info "Upgrading Git repositories in /opt/Tools"
    $SUDO find /opt/Tools -name '.git' -type d -prune -execdir sh -c '
        branch=$(git symbolic-ref --short HEAD 2>/dev/null) || branch=""
        if [ -n "$branch" ]; then
            git fetch --depth 1 origin "$branch" && git reset --hard "origin/$branch"
        else
            git fetch --depth 1 origin HEAD && git reset --hard FETCH_HEAD
        fi
    ' \; > /tmp/update-git.log 2>&1
    done_msg "Git repository updates finished"
}

get_latest_github_release() {
    curl -sI "https://github.com/$1/releases/latest" | grep -i '^location:' | sed 's|.*/||' | tr -d '\r'
}

update_standalone_binaries() {
    info "Upgrading Standalone Binaries (Ligolo, PEASS, Snaffler, etc)"
    > /tmp/update-binaries.log

    echo "Downloading PEASS-ng..." >> /tmp/update-binaries.log
    $SUDO aria2c -x 4 -s 4 -q -d /opt/Tools/Privesc/PEASS --allow-overwrite=true -Z \
        "https://github.com/peass-ng/PEASS-ng/releases/latest/download/linpeas.sh" \
        "https://github.com/peass-ng/PEASS-ng/releases/latest/download/winPEASany.exe" \
        "https://github.com/peass-ng/PEASS-ng/releases/latest/download/winPEASx64.exe" >> /tmp/update-binaries.log 2>&1
        
    echo "Downloading ysoserial..." >> /tmp/update-binaries.log
    $SUDO aria2c -x 4 -s 4 -q -d /opt/Tools/Payloads/ysoserial --allow-overwrite=true -o ysoserial-all.jar \
        "https://github.com/frohoff/ysoserial/releases/latest/download/ysoserial-all.jar" >> /tmp/update-binaries.log 2>&1

    local ligolo_ver
    ligolo_ver=$(get_latest_github_release "nicocha30/ligolo-ng" | sed 's/^v//')
    if [ -n "$ligolo_ver" ]; then
        $SUDO rm -rf /opt/Tools/Pivoting/ligolo-ng/ligolo-ng_*
        echo "Downloading Ligolo-ng v${ligolo_ver}..." >> /tmp/update-binaries.log
        $SUDO aria2c -x 4 -s 4 -q -d /opt/Tools/Pivoting/ligolo-ng --allow-overwrite=true -Z \
            "https://github.com/nicocha30/ligolo-ng/releases/download/v${ligolo_ver}/ligolo-ng_agent_${ligolo_ver}_linux_amd64.tar.gz" \
            "https://github.com/nicocha30/ligolo-ng/releases/download/v${ligolo_ver}/ligolo-ng_agent_${ligolo_ver}_windows_amd64.zip" \
            "https://github.com/nicocha30/ligolo-ng/releases/download/v${ligolo_ver}/ligolo-ng_proxy_${ligolo_ver}_windows_amd64.zip" \
            "https://github.com/nicocha30/ligolo-ng/releases/download/v${ligolo_ver}/ligolo-ng_proxy_${ligolo_ver}_linux_amd64.tar.gz" >> /tmp/update-binaries.log 2>&1
        $SUDO bash -c "tar -xzf /opt/Tools/Pivoting/ligolo-ng/ligolo-ng_proxy_${ligolo_ver}_linux_amd64.tar.gz proxy -O > /usr/local/bin/proxy"
        $SUDO chmod +x /usr/local/bin/proxy
        $SUDO rm -f /opt/go/bin/proxy 2>/dev/null || true
    fi

    local snaffler_ver
    snaffler_ver=$(get_latest_github_release "SnaffCon/Snaffler")
    if [ -n "$snaffler_ver" ]; then
        echo "Downloading Snaffler v${snaffler_ver}..." >> /tmp/update-binaries.log
        $SUDO aria2c -x 4 -s 4 -q -d /opt/Tools/Credentials --allow-overwrite=true -o Snaffler.exe \
            "https://github.com/SnaffCon/Snaffler/releases/download/${snaffler_ver}/Snaffler.exe" >> /tmp/update-binaries.log 2>&1
    fi

    local lazagne_ver
    lazagne_ver=$(get_latest_github_release "AlessandroZ/LaZagne")
    if [ -n "$lazagne_ver" ]; then
        echo "Downloading LaZagne v${lazagne_ver}..." >> /tmp/update-binaries.log
        $SUDO aria2c -x 4 -s 4 -q -d /opt/Tools/Credentials --allow-overwrite=true -o LaZagne.exe \
            "https://github.com/AlessandroZ/LaZagne/releases/download/${lazagne_ver}/LaZagne.exe" >> /tmp/update-binaries.log 2>&1
    fi

    local raw_files=(
        "/opt/Tools/Payloads/shells|Invoke-ConPtyShell.ps1|https://raw.githubusercontent.com/antonioCoco/ConPtyShell/refs/heads/master/Invoke-ConPtyShell.ps1"
        "/opt/Tools/Payloads/shells|p0wny-shell.php|https://raw.githubusercontent.com/flozz/p0wny-shell/refs/heads/master/shell.php"
        "/opt/Tools/Payloads/shells|nc64.exe|https://github.com/int0x33/nc.exe/raw/refs/heads/master/nc64.exe"
        "/opt/Tools/AD|powerview.ps1|https://raw.githubusercontent.com/BC-SECURITY/Empire/refs/heads/main/empire/server/data/module_source/situational_awareness/network/powerview.ps1"
        "/opt/Tools/AD|passthecert.py|https://raw.githubusercontent.com/AlmondOffSec/PassTheCert/main/Python/passthecert.py"
        "/opt/Tools/Credentials|ShadowDump.ps1|https://github.com/n0rmh3ll/ShadowDump/raw/refs/heads/main/ShadowDump.ps1"
        "/opt/Tools/Credentials|permutor.py|https://github.com/trevphil/password-permutor/raw/refs/heads/master/permutor.py"
        "/opt/Tools/Credentials|Invoke-Mimikatz.ps1|https://raw.githubusercontent.com/PowerShellMafia/PowerSploit/master/Exfiltration/Invoke-Mimikatz.ps1"
        "/opt/Tools/Privesc|GodPotato-NET4.exe|https://github.com/BeichenDream/GodPotato/releases/latest/download/GodPotato-NET4.exe"
        "/opt/Tools/Privesc|PowerUp.ps1|https://raw.githubusercontent.com/PowerShellMafia/PowerSploit/master/Privesc/PowerUp.ps1"
        "/opt/Tools/Privesc|linux-exploit-suggester.sh|https://raw.githubusercontent.com/mzet-/linux-exploit-suggester/master/linux-exploit-suggester.sh"
        "/opt/Tools/Privesc|jaws-enum.ps1|https://raw.githubusercontent.com/411Hall/JAWS/refs/heads/master/jaws-enum.ps1"
        "/opt/hashcat-rules|OneRuleToRuleThemStill.rule|https://github.com/stealthsploit/OneRuleToRuleThemStill/raw/main/OneRuleToRuleThemStill.rule"
        "/opt/hashcat-rules|d3adhob0.rule|https://github.com/praetorian-inc/Hob0Rules/raw/master/d3adhob0.rule"
        "/opt/hashcat-rules|hob064.rule|https://github.com/praetorian-inc/Hob0Rules/raw/master/hob064.rule"
        "/opt/hashcat-rules|best66.rule|https://github.com/hashcat/hashcat/raw/master/rules/best66.rule"
    )

    for entry in "${raw_files[@]}"; do
        IFS='|' read -r dest filename url <<< "$entry"
        echo "Downloading ${filename}..." >> /tmp/update-binaries.log
        $SUDO aria2c -x 4 -s 4 -q -d "$dest" --allow-overwrite=true -o "$filename" "$url" >> /tmp/update-binaries.log 2>&1
    done

    done_msg "Standalone Binaries updates finished"
}

main() {
    update_system
    
    log "Starting massively parallel environment updates..."
    log "(Logs are split to prevent I/O collisions. Tail /tmp/update-*.log)"
    echo ""

    update_rust &
    update_go &
    update_python &
    update_ruby &
    update_java &
    update_git_repos &
    update_standalone_binaries &
    
    wait
    
    printf "\n${G}==>${N} ${B}Toolkit runtime update complete!${N}\n"
}

main "$@"
