#!/bin/bash
set -uo pipefail

readonly B="\033[1m"
readonly G="\033[1;32m"
readonly R="\033[1;31m"
readonly C="\033[1;34m"
readonly Y="\033[1;33m"
readonly N="\033[0m"

log()  { printf "${B}${C}::${N} ${B}%s${N}\n" "$*"; }
info() { printf "   ${G}->${N} %s\n" "$*"; }
warn() { printf "   ${Y}!>${N} %s\n" "$*"; }
done_msg() { printf "   ${C}<-${N} %s\n" "$*"; }
err()  { printf "${B}${R}error:${N} %s\n" "$*" >&2; }

[ -r /etc/profile.d/profile.sh ] && . /etc/profile.d/profile.sh

export LD_PRELOAD=""
SUDO=""
[ "$(id -u)" -eq 0 ] || SUDO="sudo -E env PATH=$PATH"

update_system() {
    log "Synchronizing package databases & upgrading system"
    $SUDO pacman -Syu --noconfirm || err "pacman upgrade failed"
    $SUDO pkgfile -u 2>/dev/null || true

    log "Cleaning up stale GPG locks (prevents keyboxd hangs)"
    if [ "$(id -u)" -eq 0 ]; then
        sudo -u nevalyx gpgconf --kill all 2>/dev/null || true
        sudo -u nevalyx find /home/nevalyx/.gnupg -name "*.lock" -delete 2>/dev/null || true
    else
        gpgconf --kill all 2>/dev/null || true
        find ~/.gnupg -name "*.lock" -delete 2>/dev/null || true
    fi

    log "Upgrading AUR packages (with clang alias for CachyOS flag compatibility)"
    $SUDO mkdir -p /tmp/aur-helper
    $SUDO ln -sf /usr/bin/clang /tmp/aur-helper/gcc
    $SUDO ln -sf /usr/bin/clang++ /tmp/aur-helper/g++

    if [ "$(id -u)" -eq 0 ]; then
        sudo -u nevalyx env LD_PRELOAD="" PATH="/tmp/aur-helper:$PATH" paru -Sua --noconfirm || err "paru AUR upgrade failed"
    else
        env PATH="/tmp/aur-helper:$PATH" paru -Sua --noconfirm || err "paru AUR upgrade failed"
    fi
    
    $SUDO rm -rf /tmp/aur-helper

    log "Updating Nmap Script DB"
    $SUDO nmap --script-updatedb > /tmp/update-nmap.log 2>&1 || true
}

update_rust() {
    info "Upgrading Rust toolchain & Cargo binaries"
    $SUDO env RUSTUP_HOME=/opt/rustup rustup update > /tmp/update-rust.log 2>&1
    $SUDO env CARGO_HOME=/opt/cargo CARGO_INSTALL_ROOT=/usr/local cargo install-update -a >> /tmp/update-rust.log 2>&1
    
    $SUDO env CARGO_HOME=/opt/cargo CARGO_INSTALL_ROOT=/usr/local bash -c '
        cargo install --git https://github.com/bee-san/RustScan.git || true
        cargo install --git https://github.com/nabijaczleweli/cargo-update.git || true
        cargo install --git https://github.com/g0h4n/RustHound-CE.git || true
        cargo install --git https://github.com/epi052/feroxbuster.git || true
        cargo install --git https://github.com/sharkdp/bat.git || true
        cargo install --git https://github.com/BurntSushi/ripgrep.git ripgrep || true
        cargo install --git https://github.com/asciinema/asciinema || true
        cargo install --git https://github.com/evilsocket/legba.git --locked || true
        cargo install --git https://github.com/eza-community/eza.git --locked || true
    ' >> /tmp/update-rust.log 2>&1

    done_msg "Rust updates finished (log: /tmp/update-rust.log)"
}

update_go() {
    info "Upgrading Go binaries"
    $SUDO env GOBIN=/opt/go/bin GOPATH=/opt/go gup update > /tmp/update-go.log 2>&1
    $SUDO strip /opt/go/bin/* 2>/dev/null || true
    done_msg "Go updates finished (log: /tmp/update-go.log)"
}

update_python() {
    info "Upgrading Python tools via uv and pipx"
    $SUDO mkdir -p /tmp/nf-wheel
    $SUDO env UV_TOOL_DIR=/opt/uv-tools UV_TOOL_BIN_DIR=/usr/local/bin uv tool upgrade --all > /tmp/update-python.log 2>&1
    
    if [ -d /opt/uv-tools/responder ]; then
        local rdir
        rdir=$($SUDO find /opt/uv-tools/responder -name settings.py 2>/dev/null | head -n 1 | xargs dirname)
        if [ -n "$rdir" ] && [ ! -d "$rdir/certs" ]; then
            $SUDO mkdir -p "$rdir/certs" "$rdir/logs"
            $SUDO openssl req -new -newkey rsa:2048 -days 3650 -nodes -x509 -subj "/C=US/ST=Random/L=Random/O=Random/CN=Responder" -keyout "$rdir/certs/responder.key" -out "$rdir/certs/responder.crt" >/dev/null 2>&1
        fi
    fi

    $SUDO env PIPX_HOME=/opt/pipx PIPX_BIN_DIR=/usr/local/bin pipx upgrade-all >> /tmp/update-python.log 2>&1 || true
    done_msg "Python updates finished (log: /tmp/update-python.log)"
}

update_ruby() {
    info "Upgrading Ruby gems & rehashing"
    $SUDO env RBENV_ROOT=/opt/rbenv gem update --system > /tmp/update-ruby.log 2>&1
    $SUDO env RBENV_ROOT=/opt/rbenv gem update wpscan evil-winrm cmsscan haiti-hash >> /tmp/update-ruby.log 2>&1
    $SUDO env RBENV_ROOT=/opt/rbenv rbenv rehash >> /tmp/update-ruby.log 2>&1
    $SUDO rm -rf /opt/rbenv/versions/*/lib/ruby/gems/*/cache/*
    
    $SUDO wpscan --update --format cli-without-color >> /tmp/update-ruby.log 2>&1 || true
    done_msg "Ruby updates finished (log: /tmp/update-ruby.log)"
}

update_java() {
    if [ -s "/opt/sdkman/bin/sdkman-init.sh" ]; then
        info "Upgrading Java environments"
        $SUDO bash -c 'source /opt/sdkman/bin/sdkman-init.sh && sdk selfupdate force && sdk update && sdk upgrade' > /tmp/update-java.log 2>&1
        done_msg "Java updates finished (log: /tmp/update-java.log)"
    fi
}

update_perl() {
    info "Upgrading Perl CPAN modules"
    $SUDO env LD_PRELOAD="" cpanm --notest Image::ExifTool Net::SSLeay LWP::Protocol::https JSON XML::Writer > /tmp/update-perl.log 2>&1 || true
    $SUDO rm -rf /root/.cpanm/work
    done_msg "Perl updates finished (log: /tmp/update-perl.log)"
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
    done_msg "Git repository updates finished (log: /tmp/update-git.log)"
}

get_latest_github_release() {
    curl -sI "https://github.com/$1/releases/latest" | grep -i '^location:' | sed 's|.*/||' | tr -d '\r'
}

update_standalone_binaries() {
    info "Upgrading standalone binaries (PEASS, Ligolo, Snaffler, etc)"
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
        "/opt/Tools/Privesc|pspy64|https://github.com/DominicBreuker/pspy/releases/download/v1.2.1/pspy64"
        "/opt/hashcat-rules|OneRuleToRuleThemStill.rule|https://github.com/stealthsploit/OneRuleToRuleThemStill/raw/main/OneRuleToRuleThemStill.rule"
        "/opt/hashcat-rules|d3adhob0.rule|https://github.com/praetorian-inc/Hob0Rules/raw/master/d3adhob0.rule"
        "/opt/hashcat-rules|hob064.rule|https://github.com/praetorian-inc/Hob0Rules/raw/master/hob064.rule"
        "/opt/hashcat-rules|best66.rule|https://github.com/hashcat/hashcat/raw/master/rules/best66.rule"
        "/opt/Tools/Wordlists|weakpasswords.txt|https://weakpasswords.net/"
        "/opt/Tools/Privesc|JuicyPotato.exe|https://github.com/ohpe/juicy-potato/releases/download/v0.1/JuicyPotato.exe"
        "/opt/Tools/Privesc|PrintSpoofer64.exe|https://github.com/itm4n/PrintSpoofer/releases/download/v1.0/PrintSpoofer64.exe"
    )

    for entry in "${raw_files[@]}"; do
        IFS='|' read -r dest filename url <<< "$entry"
        echo "Downloading ${filename}..." >> /tmp/update-binaries.log
        $SUDO aria2c -x 4 -s 4 -q -d "$dest" --allow-overwrite=true -o "$filename" "$url" >> /tmp/update-binaries.log 2>&1
    done

    done_msg "Standalone binaries updates finished (log: /tmp/update-binaries.log)"
}

update_nuclei() {
    info "Upgrading Nuclei templates"
    $SUDO nuclei -update-templates > /tmp/update-nuclei.log 2>&1 || true
    done_msg "Nuclei templates updated (log: /tmp/update-nuclei.log)"
}

update_tmux() {
    info "Upgrading Tmux plugins"
    for tpm_dir in /root/.tmux/plugins/tpm /home/nevalyx/.tmux/plugins/tpm; do
        if [ -d "$tpm_dir" ]; then
            (cd "$tpm_dir" && git pull --quiet) 2>/dev/null || true
            "$tpm_dir/bin/install_plugins" 2>/dev/null || true
            "$tpm_dir/bin/update_plugins" all 2>/dev/null || true
        fi
    done
    done_msg "Tmux plugins updated"
}

update_shell_cache() {
    info "Regenerating shell caches"
    zsh -c 'zcompile /etc/zsh/zshrc' 2>/dev/null || true

    rm -f /root/.starship_init.zsh* /root/.zoxide_init.zsh* \
          /home/nevalyx/.starship_init.zsh* /home/nevalyx/.zoxide_init.zsh* \
          2>/dev/null || true

    rm -f /root/.zcompdump* /home/nevalyx/.zcompdump* 2>/dev/null || true

    done_msg "Shell caches regenerated (will rebuild on next login)"
}

cleanup_system() {
    info "Deep cleaning temporary files, build artifacts, and caches"
    
    $SUDO rm -rf /var/tmp/* 2>/dev/null || true

    $SUDO pacman -Sc --noconfirm >/dev/null 2>&1 || true
    $SUDO rm -rf /home/nevalyx/.cache/paru/clone/* /root/.cache/paru/clone/* 2>/dev/null || true

    $SUDO rm -rf /root/.cpanm/work /root/.cache/pip /home/nevalyx/.cache/pip 2>/dev/null || true
    $SUDO rm -rf /opt/go/pkg/mod/cache/* /opt/go/cache/* 2>/dev/null || true
    $SUDO rm -rf /opt/cargo/registry/cache/* /opt/cargo/registry/index/* /opt/cargo/git/db/* 2>/dev/null || true
    $SUDO env UV_CACHE_DIR=/opt/uv-cache uv cache clean >/dev/null 2>&1 || true

    done_msg "System caches and temp files deeply cleaned"
}

main() {
    update_system

    log "Starting parallel environment updates..."
    log "(Tail /tmp/update-*.log for live progress)"
    echo ""

    update_rust &
    update_go &
    update_python &
    update_ruby &
    update_java &
    update_perl &
    wait

    update_git_repos &
    update_standalone_binaries &
    update_nuclei &
    update_tmux &
    wait

    update_shell_cache
    cleanup_system

    printf "\n${G}==>${N} ${B}Toolkit runtime update complete!${N}\n"

    echo ""
    log "Update log summary:"
    for f in /tmp/update-*.log; do
        [ -f "$f" ] && info "$(basename "$f") ($(wc -l < "$f") lines)"
    done
    
    echo ""
    log "Dumping full log contents before cleanup:"
    for f in /tmp/update-*.log; do
        if [ -f "$f" ]; then
            printf "\n${G}=== %s ===${N}\n" "$(basename "$f")"
            cat "$f"
        fi
    done
    
    info "Wiping /tmp leftovers..."
    $SUDO find /tmp -mindepth 1 -maxdepth 1 \
        ! -name "tmux-*" \
        ! -name "wayland-*" \
        ! -name "pulse*" \
        ! -name "dconf" \
        ! -name ".X11-unix" \
        ! -name ".ICE-unix" \
        ! -name "ssh-*" \
        ! -name "ompi.*" \
        -exec rm -rf {} + 2>/dev/null || true
}

main "$@"
