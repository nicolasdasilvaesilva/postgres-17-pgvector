FROM postgres:17-alpine

RUN apk update && apk add --no-cache \
    build-base \
    git \
    postgresql-dev \
    clang \
    llvm \
    llvm-dev

# pg_config might expect a specific clang/llvm version (e.g. clang-21, llvm21)
# We dynamically symlink the installed clang and llvm-lto to whatever pg_config expects
RUN EXPECTED_CLANG=$(pg_config | grep '^CC ' | awk '{print $3}' | sed 's/-O.*//' | tr -d ' ') \
 && EXPECTED_LLVM_BIN=$(pg_config | grep '^LLVM_BINPATH ' | awk -F'=' '{print $2}' | tr -d ' ' | tr -d "'") \
 && ln -sf $(which clang) $(which $EXPECTED_CLANG || echo "/usr/bin/$EXPECTED_CLANG") \
 && ln -sf $(which clang++) $(which ${EXPECTED_CLANG}++ || echo "/usr/bin/${EXPECTED_CLANG}++") \
 && mkdir -p $EXPECTED_LLVM_BIN \
 && ln -sf $(which llvm-lto) $EXPECTED_LLVM_BIN/llvm-lto || true \
 && ln -sf /usr/bin/clang /usr/bin/clang-21 \
 && ln -sf /usr/bin/clang++ /usr/bin/clang++-21 \
 && mkdir -p /usr/lib/llvm21/bin \
 && ln -sf /usr/bin/llvm-lto /usr/lib/llvm21/bin/llvm-lto

ENV CC=clang

ARG TARGETARCH
RUN git clone --depth 1 https://github.com/pgvector/pgvector.git \
 && cd pgvector \
 && case "$TARGETARCH" in \
      amd64) OPTFLAGS="-march=x86-64-v3 -mtune=generic" ;; \
      arm64) OPTFLAGS="-march=armv8-a -mtune=generic" ;; \
      *)     OPTFLAGS="-mtune=generic" ;; \
    esac \
 && make OPTFLAGS="$OPTFLAGS" \
 && make install \
 && cd .. \
 && rm -rf pgvector

COPY docker-entrypoint-initdb.d/01-create-vector.sh /docker-entrypoint-initdb.d/
RUN chmod +x /docker-entrypoint-initdb.d/01-create-vector.sh
