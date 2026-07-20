#!/bin/bash
[ -n "$PROFILE_SOURCED" ] && return 0
export PROFILE_SOURCED=1

export COLORTERM="truecolor"

export GOAMD64=v3
export CGO_ENABLED=1
export GOPATH=/opt/go
export GOBIN=/opt/go/bin
export GOCACHE=/opt/go/cache
export GOFLAGS="-trimpath -ldflags=-s"
export CGO_CFLAGS="-march=native -O3 -pipe -flto -fno-plt -fno-semantic-interposition -ffunction-sections -fdata-sections -falign-functions=32 -mprefer-vector-width=256 -fomit-frame-pointer -fno-math-errno -fno-trapping-math"
export CGO_CXXFLAGS="-march=native -O3 -pipe -flto -fno-plt -fno-semantic-interposition -ffunction-sections -fdata-sections -falign-functions=32 -mprefer-vector-width=256 -fomit-frame-pointer -fno-math-errno -fno-trapping-math"
export CGO_LDFLAGS="-flto --ld-path=mold -Wl,-O3 -Wl,--gc-sections -Wl,--sort-common -Wl,--as-needed -Wl,-z,now"
export CC=/usr/bin/clang
export CXX=/usr/bin/clang++
export CFLAGS="-march=native -O3 -pipe -flto -fno-plt -fno-semantic-interposition -ffunction-sections -fdata-sections -falign-functions=32 -mprefer-vector-width=256 -fomit-frame-pointer -fno-math-errno -fno-trapping-math"
export CXXFLAGS="-march=native -O3 -pipe -flto -fno-plt -fno-semantic-interposition -ffunction-sections -fdata-sections -falign-functions=32 -mprefer-vector-width=256 -fomit-frame-pointer -fno-math-errno -fno-trapping-math"
export LDFLAGS="-flto --ld-path=mold -Wl,-O3 -Wl,--gc-sections -Wl,--sort-common -Wl,--as-needed -Wl,-z,now"

export LD_PRELOAD=/usr/lib/libmimalloc.so
export MIMALLOC_ALLOW_LARGE_OS_PAGES=1

export PYTHONOPTIMIZE=1
export PYTHONMALLOC=malloc
export RUBYOPT="--yjit --yjit-exec-mem-size=128"

export CARGO_HOME=/opt/cargo
export CARGO_INSTALL_ROOT=/usr/local
export RUSTUP_HOME=/opt/rustup

export RBENV_ROOT=/opt/rbenv
eval "$(rbenv init - 2>/dev/null)"

export SDKMAN_DIR=/opt/sdkman

export UV_TOOL_DIR=/opt/uv-tools
export UV_TOOL_BIN_DIR=/usr/local/bin
export UV_PYTHON_INSTALL_DIR=/opt/uv-python
export PIPX_HOME=/opt/pipx
export PIPX_BIN_DIR=/usr/local/bin

export PERL5LIB="$HOME/perl5/lib/perl5${PERL5LIB:+:${PERL5LIB}}"
export PATH="$HOME/perl5/bin:/usr/bin/core_perl:/usr/bin/vendor_perl:/usr/local/bin:/opt/go/bin:/opt/cargo/bin:/opt/rbenv/shims:/opt/rbenv/bin:/opt/sdkman/candidates/java/current/bin:$PATH"

export STARSHIP_CONFIG=/etc/starship.toml
