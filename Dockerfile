# syntax=docker/dockerfile:1

# Stage 1: baixar depend?ncias e compilar os plugins
FROM debian:12-slim AS build

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    libarchive-tools \
    lib32stdc++6 \
    bash \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /root/hlds/cstrike

# Metamod-R
RUN curl -fsSL "https://github.com/theAsmodai/metamod-r/releases/download/1.3.0.149/metamod-bin-1.3.0.149.zip" \
    | bsdtar -xf - --exclude='*.dll' --exclude='*.pdb' addons/

# AMX Mod X 1.9.0
RUN curl -fsSL "https://www.amxmodx.org/amxxdrop/1.9/amxmodx-1.9.0-git5294-base-linux.tar.gz" \
    | bsdtar -xf - addons/

# ReAPI
RUN curl -fsSL "https://github.com/s1lentq/reapi/releases/download/5.24.0.300/reapi-bin-5.24.0.300.zip" \
    | bsdtar -xf - --exclude='*.dll' --exclude='*.pdb' addons/

# AmxxEasyHttp
RUN curl -fsSL "https://github.com/Next21Team/AmxxEasyHttp/releases/download/1.3.0/release_linux_v1.3.0.zip" \
    | bsdtar -xf - --strip-components=1

# Arquivos do ReDeathmatch
COPY redm-source/cstrike/ ./

# Compilar os plugins
WORKDIR /root/hlds/cstrike/addons/amxmodx

RUN set -eux; \
    export LD_LIBRARY_PATH="$PWD/scripting:${LD_LIBRARY_PATH:-}"; \
    chmod +x scripting/amxxpc; \
    mkdir -p plugins; \
    scripting/amxxpc scripting/ReDeathmatch.sma \
      -iscripting \
      -iscripting/include \
      -iscripting/ReDeathmatch \
      -oplugins/ReDeathmatch.amxx; \
    scripting/amxxpc scripting/redm_spawns.sma \
      -iscripting \
      -iscripting/include \
      -iscripting/ReDeathmatch \
      -oplugins/redm_spawns.amxx; \
    test -s plugins/ReDeathmatch.amxx; \
    test -s plugins/redm_spawns.amxx

# Stage 2: servidor final
FROM hldsdocker/rehlds-cstrike:regamedll AS runtime

WORKDIR /home/hlds_user/hlds

COPY --from=build --chown=hlds_user:hlds_user \
    /root/hlds/cstrike/ ./cstrike/
COPY --chown=hlds_user:hlds_user mapcycle.txt ./cstrike/mapcycle.txt
COPY --chown=hlds_user:hlds_user reunion-temp/bin/Linux/reunion_mm_i386.so ./cstrike/addons/reunion/reunion_mm_i386.so
COPY --chown=hlds_user:hlds_user reunion-temp/reunion.cfg ./cstrike/reunion.cfg

# Ativar Metamod-R e carregar AMX Mod X + ReDeathmatch
RUN set -eux; \
    sed -i 's/gamedll_linux ".*"/gamedll_linux "addons\/metamod\/metamod_i386.so"/' cstrike/liblist.gam; \
    printf '%s\n' 'linux addons/reunion/reunion_mm_i386.so' 'linux addons/amxmodx/dlls/amxmodx_mm_i386.so' > cstrike/addons/metamod/plugins.ini; \
    test -s cstrike/addons/metamod/plugins.ini; \
    grep -vE '^[[:space:]]*(;|$)' cstrike/addons/amxmodx/configs/plugins-redm.ini >> cstrike/addons/amxmodx/configs/plugins.ini; \
    printf '\nreapi\neasy_http\n' >> cstrike/addons/amxmodx/configs/modules.ini
EXPOSE 27016/udp

