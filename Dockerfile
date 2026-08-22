# syntax=docker/dockerfile:1
FROM docker.io/cachyos/cachyos-v3:latest

LABEL maintainer="Enfilade0x" \
      description="pentesting & security toolkit"

ARG RUBY_MAIN=4.0.5
ARG RUBY_COMPAT=3.3.8
ARG JAVA_VERSION=21.0.11-jbr

SHELL ["/bin/bash", "-eo", "pipefail", "-c"]

ENV GOAMD64=v3 \
    CGO_ENABLED=1 \
    CARGO_HOME=/opt/cargo \
    CARGO_INSTALL_ROOT=/usr/local \
    RUSTUP_HOME=/opt/rustup \
    GOPATH=/opt/go \
    GOBIN=/opt/go/bin \
    GOCACHE=/opt/go/cache \
    RBENV_ROOT=/opt/rbenv \
    SDKMAN_DIR=/opt/sdkman \
    UV_TOOL_DIR=/opt/uv-tools \
    UV_TOOL_BIN_DIR=/usr/local/bin \
    UV_PYTHON_INSTALL_DIR=/opt/uv-python \
    PIPX_HOME=/opt/pipx \
    PIPX_BIN_DIR=/usr/local/bin \
    CC=/usr/bin/clang \
    CXX=/usr/bin/clang++ \
    CGO_CFLAGS="-march=native -O3 -pipe -flto -fno-plt -fno-semantic-interposition -ffunction-sections -fdata-sections -falign-functions=32 -mprefer-vector-width=256 -fomit-frame-pointer -fno-math-errno -fno-trapping-math" \
    CGO_CXXFLAGS="-march=native -O3 -pipe -flto -fno-plt -fno-semantic-interposition -ffunction-sections -fdata-sections -falign-functions=32 -mprefer-vector-width=256 -fomit-frame-pointer -fno-math-errno -fno-trapping-math" \
    CGO_LDFLAGS="-flto --ld-path=mold -Wl,-O3 -Wl,--gc-sections -Wl,--sort-common -Wl,--as-needed -Wl,-z,now" \
    GOFLAGS="-trimpath -ldflags=-s" \
    CFLAGS="-march=native -O3 -pipe -flto -fno-plt -fno-semantic-interposition -ffunction-sections -fdata-sections -falign-functions=32 -mprefer-vector-width=256 -fomit-frame-pointer -fno-math-errno -fno-trapping-math" \
    CXXFLAGS="-march=native -O3 -pipe -flto -fno-plt -fno-semantic-interposition -ffunction-sections -fdata-sections -falign-functions=32 -mprefer-vector-width=256 -fomit-frame-pointer -fno-math-errno -fno-trapping-math" \
    LDFLAGS="-flto --ld-path=mold -Wl,-O3 -Wl,--gc-sections -Wl,--sort-common -Wl,--as-needed -Wl,-z,now" \
    MIMALLOC_ALLOW_LARGE_OS_PAGES="1" \
    RUBYOPT="--yjit --yjit-exec-mem-size=128" \
    PYTHONOPTIMIZE="1" \
    PYTHONMALLOC="malloc" \
    PATH="/usr/local/bin:/opt/go/bin:/opt/cargo/bin:/opt/rbenv/shims:/opt/rbenv/bin:/opt/sdkman/candidates/java/current/bin:/usr/bin/core_perl:/usr/bin/vendor_perl:${PATH}"

COPY configs/makepkg.conf  /etc/makepkg.conf
COPY configs/rust.conf     /etc/makepkg.conf.d/rust.conf

RUN --mount=type=cache,target=/var/cache/pacman/pkg,sharing=locked,id=v3 \
    sed -i '/^\[options\]/a DisableSandboxNetwork' /etc/pacman.conf && \
    pacman-key --init && pacman-key --populate cachyos && \
    pacman --noconfirm -Syyu && \
    pacman --noconfirm -S \
        base-devel git curl aria2 cmake unzip zip make gcc \
        openbsd-netcat tmux zsh neovim nano less util-linux tree \
        zsh-autosuggestions pkgfile \
        mimalloc mold lld llvm clang mingw-w64-gcc \
        libxkbcommon qt6-base qt6-websockets qt6-declarative qt6-svg \
        pkg-config openssl libyaml libffi readline postgresql nikto \
        unibilium libxml2 libxslt fping krb5 nmap \
        python perl bind zig rsync cifs-utils nfs-utils \
        socat tcpdump smbclient rlwrap freerdp swaks whois traceroute jq sshpass \
        upx ocl-icd paru mono dotnet-sdk dotnet-runtime \
        masscan wget hping redis net-snmp openldap sqlite \
        noto-fonts ttf-firacode-nerd fontconfig firefox-wayland-cachy-hg

ENV LD_PRELOAD=/usr/lib/libmimalloc.so

RUN useradd -m -G wheel nevalyx && \
    echo "%wheel ALL=(ALL) NOPASSWD: ALL" >> /etc/sudoers && \
    mkdir -p /opt/{cargo,rustup,go/cache,rbenv,uv-tools,uv-python} && \
    chown -R nevalyx:nevalyx /opt/{cargo,rustup,go,rbenv,uv-tools,uv-python}

USER nevalyx

RUN --mount=type=cache,target=/var/cache/pacman/pkg,sharing=locked,id=v3 \
    --mount=type=cache,target=/home/nevalyx/.cache/paru,uid=1000,id=paru-v3 \
    rm -rf /home/nevalyx/.cache/paru/clone/{seclists,hydra-git,proxychains-ng-git} && \
    echo -e "y\ny\n" | paru -Syyu --noconfirm --needed --ignore mesa-git \
        rustup go uv cpanminus \
        rbenv ruby-build readline \
        postgresql \
        hashcat-utils \
        proxychains-ng-git openvpn powershell-bin fzf termshark john hcxkeys \
        hydra-git seclists \
        zsh-fast-syntax-highlighting \
        zsh-history-substring-search \
        nbtscan onesixtyone netdiscover google-chrome dnsenum2

RUN rustup toolchain install nightly && \
    rustup default nightly

USER root

RUN export LD_PRELOAD="" && \
    RUBY_CONFIGURE_OPTS="--with-mimalloc --enable-yjit --with-readline-dir=/usr" \
    rbenv install --verbose ${RUBY_MAIN} && \
    rbenv global ${RUBY_MAIN} && \
    RUBY_CONFIGURE_OPTS="--with-mimalloc --enable-yjit --with-readline-dir=/usr" \
    rbenv install --verbose ${RUBY_COMPAT}

USER nevalyx

RUN --mount=type=cache,target=/var/cache/pacman/pkg,sharing=locked,id=v3 \
    --mount=type=cache,target=/home/nevalyx/.cache/paru,uid=1000,id=paru-v3 \
    export LD_PRELOAD="" && \
    bundle config set --global build.eventmachine "--with-cflags=-Wno-error -Wno-deprecated-declarations -Wno-incompatible-pointer-types -Wno-int-conversion --with-cxxflags=-Wno-error -Wno-deprecated-declarations" && \
    paru -S --noconfirm metasploit-git && \
    mkdir -p /tmp/helper && \
    ln -s /usr/bin/clang   /tmp/helper/gcc && \
    ln -s /usr/bin/clang++ /tmp/helper/g++ && \
    ln -s /usr/bin/mold    /tmp/helper/ld && \
    PATH="/tmp/helper:${PATH}" MAINTAINER_MODE=1 \
    paru -S --noconfirm hashcat-git && \
    rm -rf /tmp/helper && \
    paru -S --noconfirm exploitdb && \
    paru -S --noconfirm --mflags "--nocheck --skipinteg" --overwrite '/usr/lib64' ntpsec

RUN --mount=type=cache,target=/var/cache/pacman/pkg,sharing=locked,id=v3 \
    --mount=type=cache,target=/home/nevalyx/.cache/paru,uid=1000,id=paru-v3 \
    cd /tmp && paru -G sliver-git && cd sliver-git && \
    sed -i '/completion/d' PKGBUILD && \
    makepkg -si --noconfirm && \
    cd / && rm -rf /tmp/sliver-git


USER root

RUN chown -R nevalyx:nevalyx /opt/{cargo,rustup,go,rbenv,uv-tools,uv-python}

COPY configs/cargo-config.toml   /opt/cargo/config.toml
COPY configs/profile.sh          /etc/profile.d/profile.sh
COPY configs/update-toolkit.sh   /usr/local/bin/update-toolkit
COPY configs/zshrc               /etc/zsh/zshrc
COPY configs/starship.toml       /etc/starship.toml

RUN curl -s "https://get.sdkman.io" | bash && \
    bash -c "source /opt/sdkman/bin/sdkman-init.sh && sdk install java ${JAVA_VERSION}" && \
    chmod +x /usr/local/bin/update-toolkit && \
    touch /etc/skel/.zshrc && \
    echo '#!/bin/bash' > /usr/local/bin/sdk && \
    echo 'source /opt/sdkman/bin/sdkman-init.sh && sdk "$@"' >> /usr/local/bin/sdk && \
    chmod +x /usr/local/bin/sdk && \
    ln -s /usr/bin/core_perl/pod2man /usr/bin/pod2man

RUN --mount=type=cache,target=/opt/cargo/registry,id=v3 \
    --mount=type=cache,target=/opt/cargo/git,id=v3 \
    export LD_PRELOAD="" && \
    cargo install --git https://github.com/bee-san/RustScan.git && \
    cargo install --git https://github.com/nabijaczleweli/cargo-update.git && \
    cargo install --git https://github.com/g0h4n/RustHound-CE.git && \
    cargo install --git https://github.com/epi052/feroxbuster.git && \
    cargo install --git https://github.com/sharkdp/bat.git && \
    cargo install --git https://github.com/BurntSushi/ripgrep.git ripgrep && \
    cargo install --git https://github.com/asciinema/asciinema && \
    cargo install --git https://github.com/evilsocket/legba.git --locked && \
    cargo install fd-find zoxide starship bottom du-dust procs gping jaq gitoxide

RUN --mount=type=cache,target=/opt/cargo/registry,id=v3 \
    --mount=type=cache,target=/opt/cargo/git,id=v3 \
    export LD_PRELOAD="" && \
    cargo install --git https://github.com/eza-community/eza.git --locked

RUN --mount=type=cache,target=/opt/go/pkg/mod,id=v3 \
    --mount=type=cache,target=/opt/go/cache,id=v3 \
    export LD_PRELOAD="" && \
    go install -trimpath -ldflags="-s -w" github.com/ffuf/ffuf/v2@latest && \
    go install -trimpath -ldflags="-s -w" github.com/OJ/gobuster/v3@latest && \
    go install -trimpath -ldflags="-s -w" github.com/ropnop/kerbrute@latest && \
    go install -trimpath -ldflags="-s -w" github.com/owasp-amass/amass/v5/cmd/amass@main && \
    go install -trimpath -ldflags="-s -w" github.com/jpillora/chisel@latest && \
    go install -trimpath -ldflags="-s -w" github.com/hahwul/dalfox/v2@latest && \
    go install -trimpath -ldflags="-s -w" github.com/sensepost/gowitness@latest && \
    go install -trimpath -ldflags="-s -w" github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest && \
    go install -trimpath -ldflags="-s -w" github.com/projectdiscovery/naabu/v2/cmd/naabu@latest && \
    go install -trimpath -ldflags="-s -w" github.com/nao1215/gup@latest && \
    go install -trimpath -ldflags="-s -w" github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest && \
    go install -trimpath -ldflags="-s -w" github.com/projectdiscovery/httpx/cmd/httpx@latest && \
    go install -trimpath -ldflags="-s -w" github.com/projectdiscovery/dnsx/cmd/dnsx@latest && \
    go install -trimpath -ldflags="-s -w" github.com/patrickhener/goshs@latest && \
    go install -v -trimpath -ldflags="-s -w" github.com/halilkirazkaya/arsenal-ng/cmd/arsenal-ng@latest && \
    go install -trimpath -ldflags="-s -w" github.com/ropnop/go-windapsearch/cmd/windapsearch@latest && \
    go install -trimpath -ldflags="-s -w" "github.com/FalconOpsLLC/goexec@latest" && \
    go install -trimpath -ldflags="-s -w" github.com/rs/curlie@latest && \
    go install -trimpath -ldflags="-s -w" github.com/projectdiscovery/katana/cmd/katana@latest && \
    go install -trimpath -ldflags="-s -w" github.com/lc/gau/v2/cmd/gau@latest && \
    go install -trimpath -ldflags="-s -w" github.com/RedTeamPentesting/pretender@latest && \
    go install -trimpath -ldflags="-s -w" github.com/BishopFox/jsluice/cmd/jsluice@latest && \
    go install -trimpath -ldflags="-s -w" github.com/muesli/duf@latest && \
    go install -trimpath -ldflags="-s -w" github.com/Macmod/godap@latest && \
    go install -trimpath -ldflags="-s -w" github.com/betterleaks/betterleaks@latest

RUN --mount=type=cache,target=/opt/uv-cache,id=v3 \
    export LD_PRELOAD="" UV_CACHE_DIR=/opt/uv-cache UV_LINK_MODE=copy && \
    uv tool install pipx && \
    uv tool install https://github.com/dirkjanm/BloodHound.py.git && \
    uv tool install https://github.com/CravateRouge/bloodyAD.git && \
    uv tool install https://github.com/ly4k/Certipy.git && \
    uv tool install https://github.com/commixproject/commix.git && \
    uv tool install https://github.com/zblurx/dploot.git && \
    uv tool install https://github.com/darkoperator/dnsrecon.git && \
    uv tool install https://github.com/login-securite/DonPAPI.git && \
    uv tool install git+https://github.com/fortra/impacket.git && \
    pipx install git+https://github.com/ThePorgs/impacket.git --suffix=-porgs && \
    uv tool install https://github.com/mitmproxy/mitmproxy.git && \
    uv tool install https://github.com/Pennyw0rth/NetExec.git && \
    uv tool install https://github.com/skelsec/pypykatz.git && \
    uv tool install https://github.com/ShutdownRepo/pywhisker.git && \
    uv tool install https://github.com/Hackndo/sprayhound.git && \
    uv tool install https://github.com/adityatelange/evil-winrm-py.git && \
    uv tool install https://github.com/sshuttle/sshuttle.git && \
    uv tool install https://github.com/EnableSecurity/wafw00f.git && \
    uv tool install whatweb && \
    uv tool install sqlmap && \
    uv tool install https://github.com/cddmp/enum4linux-ng.git && \
    uv tool install lsassy && \
    uv tool install --with pycryptodome ldapdomaindump && \
    uv tool install smbmap && \
    uv tool install pywerview && \
    uv tool install adidnsdump && \
    uv tool install certsync && \
    uv tool install https://github.com/synacktiv/GPOddity.git && \
    uv tool install masky && \
    uv tool install arjun && \
    uv tool install https://github.com/garrettfoster13/pre2k.git && \
    uv tool install https://github.com/yaap7/ldapsearch-ad.git && \
    uv tool install https://github.com/arthaud/git-dumper.git && \
    uv tool install fierce && \
    uv tool install pwncat-vl && \
    uv tool install cupp && \
    uv tool install https://github.com/AutoRecon/AutoRecon.git && \
    uv tool install https://github.com/sc0tfree/updog.git && \
    uv tool install https://github.com/ShutdownRepo/uberfile.git && \
    uv tool install https://github.com/CravateRouge/kerbad.git && \
    uv tool install git+https://github.com/ShutdownRepo/httpmethods && \
    uv tool install https://github.com/dtrx-py/dtrx.git && \
    uv tool install https://github.com/strikoder/NagoyaSpray.git && \
    uv tool install --with yara-python --with pycryptodome --with capstone https://github.com/volatilityfoundation/volatility3.git && \
    uv tool install https://github.com/roys/cewler.git && \
    uv tool install coercer && \
    uv tool install https://github.com/franc-pentest/ldeep.git && \
    uv tool install wsgidav && \
    uv tool install https://github.com/p0dalirius/smbclient-ng.git && \
    uv tool install autobloody && \
    uv tool install smtp-user-enum && \
    uv tool install https://github.com/Hackndo/pygpoabuse.git && \
    uv tool install --python 3.10 --with setuptools https://github.com/SamJoan/droopescan.git && \
    uv tool install https://github.com/laramies/theHarvester.git && \
    uv tool install https://github.com/bee-san/Name-That-Hash.git

RUN --mount=type=cache,target=/opt/uv-cache,id=v3 \
    export CC=gcc CXX=g++ \
           CFLAGS="-march=native -O3 -pipe -flto -fno-plt -ffunction-sections -fdata-sections -fomit-frame-pointer -Wno-implicit-function-declaration -Wno-incompatible-pointer-types -Wno-int-conversion -fno-math-errno -fno-trapping-math" \
           CXXFLAGS="-march=native -O3 -pipe -flto -fno-plt -ffunction-sections -fdata-sections -fomit-frame-pointer -Wno-implicit-function-declaration -Wno-incompatible-pointer-types -Wno-int-conversion -fno-math-errno -fno-trapping-math" \
           LDFLAGS="-fuse-ld=mold -flto -Wl,-O3 -Wl,--gc-sections -Wl,--as-needed" \
           UV_CACHE_DIR=/opt/uv-cache UV_LINK_MODE=copy \
           LD_PRELOAD="" && \
    uv run --with pip --no-project -- pip wheel netifaces==0.11.0 --no-deps -w /tmp/nf-wheel && \
    uv tool install --find-links /tmp/nf-wheel mitm6 && \
    uv tool install --find-links /tmp/nf-wheel https://github.com/lgandx/Responder.git && \
    RDIR=$(dirname $(find /opt/uv-tools/responder-poisoner -name settings.py | head -n 1)) && \
    mkdir -p "$RDIR/certs" "$RDIR/logs" && \
    openssl req -new -newkey rsa:2048 -days 3650 -nodes -x509 -subj "/C=US/ST=Random/L=Random/O=Random/CN=Responder" -keyout "$RDIR/certs/responder.key" -out "$RDIR/certs/responder.crt"

RUN export LD_PRELOAD="" && \
    gem install wpscan evil-winrm cmsscan haiti-hash && \
    rbenv rehash && \
    rm -rf /opt/rbenv/versions/*/lib/ruby/gems/*/cache/* && \
    (cpanm --notest Image::ExifTool Net::SSLeay LWP::Protocol::https JSON XML::Writer || \
    ( perl -MImage::ExifTool -e 1 && perl -MNet::SSLeay -e 1 && perl -MLWP::Protocol::https -e 1 && perl -MJSON -e 1 && perl -MXML::Writer -e 1 )) && \
    rm -rf /root/.cpanm/work

RUN for cmd in msfconsole msfd msfdb msfrpc msfrpcd msfvenom msfrop msfbinscan msfelfscan msfmachscan msfpescan; do \
        echo -e "#!/bin/bash\ncd /opt/metasploit-git && bundle exec ./$cmd \"\$@\"" > "/usr/local/bin/$cmd" && \
        chmod +x "/usr/local/bin/$cmd"; \
    done && \
    sed -i 's/Process.uid.zero?/false/g' /opt/metasploit-git/msfdb

RUN mkdir -p /opt/Tools/{AD,Privesc,Credentials,Databases,C2,Payloads,Pivoting,Recon,LateralMovement,DefenseEvasion,Spoofing_Relaying,Web,Misc,Wordlists} && \
    mkdir -p /opt/Tools/Pivoting/ligolo-ng && \
    mkdir -p /opt/Tools/Payloads/shells /opt/Tools/Payloads/ysoserial && \
    mkdir -p /opt/Tools/Privesc/PEASS && \
    mkdir -p /opt/hashcat-rules && \
    git clone --depth 1 https://github.com/dirkjanm/krbrelayx.git /opt/Tools/Spoofing_Relaying/krbrelayx && \
    git clone --depth 1 https://github.com/Kevin-Robertson/Inveigh.git /opt/Tools/Spoofing_Relaying/Inveigh && \
    git clone --depth 1 https://github.com/Greenwolf/ntlm_theft.git /opt/Tools/Payloads/ntlm_theft && \
    git clone --depth 1 https://github.com/ambionics/phpggc.git /opt/Tools/Payloads/phpggc && \
    git clone --depth 1 https://github.com/synacktiv/php_filter_chain_generator.git /opt/Tools/Payloads/php_filter_chain && \
    git clone --depth 1 https://github.com/samratashok/nishang.git /opt/Tools/Payloads/nishang && \
    git clone --depth 1 https://github.com/Adaptix-Framework/AdaptixC2.git /opt/Tools/C2/AdaptixC2 && \
    git clone --depth 1 https://github.com/Adaptix-Framework/Extension-Kit.git /opt/Tools/C2/AdaptixC2/Extension-Kit && \
    git clone --depth 1 https://github.com/r3motecontrol/Ghostpack-CompiledBinaries.git /opt/Tools/AD/Ghostpack && \
    git clone --depth 1 https://github.com/Flangvik/SharpCollection.git /opt/Tools/AD/SharpCollection && \
    git clone --depth 1 https://github.com/SpecterOps/SharpHound.git /opt/Tools/AD/SharpHound && \
    git clone --depth 1 https://github.com/p0dalirius/pyLDAPWordlistHarvester.git /opt/Tools/AD/pyLDAPWordlistHarvester && \
    git clone --depth 1 https://github.com/mandiant/ADFSpoof.git /opt/Tools/AD/ADFSpoof && \
    git clone --depth 1 https://github.com/dirkjanm/PKINITtools.git /opt/Tools/AD/PKINITtools && \
    git clone --depth 1 https://github.com/cyberark/shimit.git /opt/Tools/AD/shimit && \
    git clone --depth 1 https://github.com/ShutdownRepo/targetedKerberoast.git /opt/Tools/AD/targetedKerberoast && \
    git clone --depth 1 https://github.com/Mr-Un1k0d3r/SCShell.git /opt/Tools/LateralMovement/SCShell && \
    git clone --depth 1 https://github.com/Arvanaghi/SessionGopher.git /opt/Tools/Credentials/SessionGopher && \
    git clone --depth 1 https://github.com/unode/firefox_decrypt.git /opt/Tools/Credentials/firefox_decrypt && \
    git clone --depth 1 https://github.com/kmahyyg/mremoteng-decrypt.git /opt/Tools/Credentials/mremoteng-decrypt && \
    git clone --depth 1 https://github.com/NeCr00/Credential-Hunting.git /opt/Tools/Credentials/Credential-Hunting && \
    git clone --depth 1 https://github.com/insidetrust/statistically-likely-usernames.git /opt/Tools/Wordlists/statistically-likely-usernames && \
    git clone --depth 1 https://github.com/n0kovo/n0kovo_subdomains.git /opt/Tools/Wordlists/n0kovo_subdomains && \
    git clone --depth 1 https://github.com/attackdebris/kerberos_enum_userlists.git /opt/Tools/Wordlists/kerberos_enum_userlists && \
    git clone --depth 1 https://github.com/TCM-Security/pnpt-wordlists.git /opt/Tools/Wordlists/pnpt-wordlists && \
    git clone --depth 1 https://github.com/quentinhardy/odat.git /opt/Tools/Databases/odat && \
    git clone --depth 1 https://github.com/hacktrackgnulinux/snmpcheck.git /opt/Tools/Recon/snmpcheck && \
    git clone --depth 1 https://github.com/urbanadventurer/username-anarchy.git /opt/Tools/Recon/username-anarchy && \
    git clone --depth 1 https://github.com/BlackSnufkin/BYOVD.git /opt/Tools/DefenseEvasion/BYOVD && \
    git clone --depth 1 https://github.com/jakobfriedl/precompiled-binaries.git /opt/Tools/Misc/precompiled-binaries && \
    git clone --depth 1 https://github.com/Ridter/noPac.git /opt/Tools/AD/noPac && \
    git clone --depth 1 https://github.com/zyn3rgy/LdapRelayScan.git /opt/Tools/AD/LdapRelayScan && \
    git clone --depth 1 https://github.com/evilmog/ntlmv1-multi.git /opt/Tools/AD/ntlmv1-multi && \
    git clone --depth 1 https://github.com/bitsadmin/wesng.git /opt/Tools/Privesc/wesng && \
    git clone --depth 1 https://github.com/Noz2/RootHound.git /opt/Tools/Privesc/RootHound && \
    git clone --depth 1 https://github.com/NetDirect/nfsshell.git /opt/Tools/Misc/nfsshell && \
    git clone --depth 1 https://github.com/GerbenJavado/LinkFinder.git /opt/Tools/Web/LinkFinder && \
    git clone --depth 1 https://github.com/micahvandeusen/gMSADumper.git /opt/Tools/AD/gMSADumper && \
    git clone --depth 1 https://github.com/felixbillieres/pyGoldenGMSA.git /opt/Tools/AD/pyGoldenGMSA && \
    git clone --depth 1 https://github.com/61106960/adPEAS.git /opt/Tools/AD/adPEAS && \
    LIGOLO_VER=$(curl -sI https://github.com/nicocha30/ligolo-ng/releases/latest | grep -i '^location:' | sed 's|.*/||' | tr -d '\r' | sed 's/^v//') && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Pivoting/ligolo-ng -Z \
        "https://github.com/nicocha30/ligolo-ng/releases/download/v${LIGOLO_VER}/ligolo-ng_agent_${LIGOLO_VER}_linux_amd64.tar.gz" \
        "https://github.com/nicocha30/ligolo-ng/releases/download/v${LIGOLO_VER}/ligolo-ng_agent_${LIGOLO_VER}_windows_amd64.zip" \
        "https://github.com/nicocha30/ligolo-ng/releases/download/v${LIGOLO_VER}/ligolo-ng_proxy_${LIGOLO_VER}_windows_amd64.zip" \
        "https://github.com/nicocha30/ligolo-ng/releases/download/v${LIGOLO_VER}/ligolo-ng_proxy_${LIGOLO_VER}_linux_amd64.tar.gz" && \
    tar -xzf /opt/Tools/Pivoting/ligolo-ng/ligolo-ng_proxy_${LIGOLO_VER}_linux_amd64.tar.gz proxy -O > /usr/local/bin/proxy && \
    chmod +x /usr/local/bin/proxy && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Payloads/shells -o Invoke-ConPtyShell.ps1 "https://raw.githubusercontent.com/antonioCoco/ConPtyShell/refs/heads/master/Invoke-ConPtyShell.ps1" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Payloads/shells -o p0wny-shell.php "https://raw.githubusercontent.com/flozz/p0wny-shell/refs/heads/master/shell.php" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Payloads/shells -o nc64.exe "https://github.com/int0x33/nc.exe/raw/refs/heads/master/nc64.exe" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Payloads/ysoserial -o ysoserial-all.jar "https://github.com/frohoff/ysoserial/releases/latest/download/ysoserial-all.jar" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/AD -o powerview.ps1 "https://raw.githubusercontent.com/BC-SECURITY/Empire/refs/heads/main/empire/server/data/module_source/situational_awareness/network/powerview.ps1" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/AD -o passthecert.py "https://raw.githubusercontent.com/AlmondOffSec/PassTheCert/main/Python/passthecert.py" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Credentials -o ShadowDump.ps1 "https://github.com/n0rmh3ll/ShadowDump/raw/refs/heads/main/ShadowDump.ps1" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Credentials -o permutor.py "https://github.com/trevphil/password-permutor/raw/refs/heads/master/permutor.py" && \
    LAZAGNE_VER=$(curl -sI https://github.com/AlessandroZ/LaZagne/releases/latest | grep -i '^location:' | sed 's|.*/||' | tr -d '\r') && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Credentials -o LaZagne.exe "https://github.com/AlessandroZ/LaZagne/releases/download/${LAZAGNE_VER}/LaZagne.exe" && \
    SNAFFLER_VER=$(curl -sI https://github.com/SnaffCon/Snaffler/releases/latest | grep -i '^location:' | sed 's|.*/||' | tr -d '\r') && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Credentials -o Snaffler.exe "https://github.com/SnaffCon/Snaffler/releases/download/${SNAFFLER_VER}/Snaffler.exe" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Privesc/PEASS -Z \
        "https://github.com/peass-ng/PEASS-ng/releases/latest/download/linpeas.sh" \
        "https://github.com/peass-ng/PEASS-ng/releases/latest/download/winPEASany.exe" \
        "https://github.com/peass-ng/PEASS-ng/releases/latest/download/winPEASx64.exe" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Privesc -o JuicyPotato.exe "https://github.com/ohpe/juicy-potato/releases/download/v0.1/JuicyPotato.exe" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Privesc -o PrintSpoofer64.exe "https://github.com/itm4n/PrintSpoofer/releases/download/v1.0/PrintSpoofer64.exe" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Privesc -o GodPotato-NET4.exe "https://github.com/BeichenDream/GodPotato/releases/download/V1.20/GodPotato-NET4.exe" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Privesc -o PowerUp.ps1 "https://raw.githubusercontent.com/PowerShellMafia/PowerSploit/master/Privesc/PowerUp.ps1" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Credentials -o Invoke-Mimikatz.ps1 "https://raw.githubusercontent.com/PowerShellMafia/PowerSploit/master/Exfiltration/Invoke-Mimikatz.ps1" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Privesc -o linux-exploit-suggester.sh "https://raw.githubusercontent.com/mzet-/linux-exploit-suggester/master/linux-exploit-suggester.sh" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Privesc -o jaws-enum.ps1 "https://raw.githubusercontent.com/411Hall/JAWS/refs/heads/master/jaws-enum.ps1" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Privesc -o pspy64 "https://github.com/DominicBreuker/pspy/releases/download/v1.2.1/pspy64" && \
    aria2c -x 16 -s 16 -q -d /opt/hashcat-rules -o OneRuleToRuleThemStill.rule "https://github.com/stealthsploit/OneRuleToRuleThemStill/raw/main/OneRuleToRuleThemStill.rule" && \
    aria2c -x 16 -s 16 -q -d /opt/hashcat-rules -o d3adhob0.rule "https://github.com/praetorian-inc/Hob0Rules/raw/master/d3adhob0.rule" && \
    aria2c -x 16 -s 16 -q -d /opt/hashcat-rules -o hob064.rule "https://github.com/praetorian-inc/Hob0Rules/raw/master/hob064.rule" && \
    aria2c -x 16 -s 16 -q -d /opt/hashcat-rules -o best66.rule "https://github.com/hashcat/hashcat/raw/master/rules/best66.rule" && \
    aria2c -x 16 -s 16 -q -d /opt/Tools/Wordlists -o weakpasswords.txt "https://weakpasswords.net/"

COPY configs/.tmux.conf /root/.tmux.conf
COPY configs/.tmux.conf /home/nevalyx/.tmux.conf

RUN git clone --depth 1 https://github.com/tmux-plugins/tpm /root/.tmux/plugins/tpm && \
    git clone --depth 1 https://github.com/tmux-plugins/tpm /home/nevalyx/.tmux/plugins/tpm && \
    chown -R nevalyx:nevalyx /home/nevalyx/.tmux /home/nevalyx/.tmux.conf

RUN chsh -s /bin/zsh root && \
    rbenv rehash && \
    chmod -R a+rX /opt /usr/local/bin && \
    rm -rf /tmp/* /var/tmp/* /root/.cache /home/nevalyx/.cache \
        /opt/go/pkg/mod/cache /opt/go/cache \
        /opt/cargo/registry /opt/cargo/git && \
    pacman -Scc --noconfirm 2>/dev/null || true; \
    sed -i '/en_US.UTF-8/s/^#//g' /etc/locale.gen && locale-gen; \
    mkdir -p /etc/OpenCL/vendors && echo "libnvidia-opencl.so.1" > /etc/OpenCL/vendors/nvidia.icd; \
    zsh -c 'zcompile /etc/zsh/zshrc'; \
    chown -R nevalyx:nevalyx /home/nevalyx

RUN tempfile=$(mktemp) \
    && curl -o $tempfile https://raw.githubusercontent.com/wezterm/wezterm/main/termwiz/data/wezterm.terminfo \
    && tic -x -o /usr/share/terminfo $tempfile \
    && rm $tempfile

RUN pkgfile --update

ENV LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8

WORKDIR /root

SHELL ["/bin/zsh", "-c"]

HEALTHCHECK --interval=60s --timeout=5s --retries=3 \
    CMD /bin/zsh -c "which nmap && which netexec"

STOPSIGNAL SIGTERM

CMD ["/bin/zsh"]
