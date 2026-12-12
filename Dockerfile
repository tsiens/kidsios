FROM ubuntu:22.04

ARG HTTP_PROXY
ARG HTTPS_PROXY
ARG GITHUB_HTTP_PROXY
ARG GITHUB_HTTPS_PROXY

ENV DEBIAN_FRONTEND=noninteractive
ENV THEOS=/opt/theos
ENV PATH=/opt/theos/bin:/opt/theos/toolchain/linux/iphone/bin:${PATH}

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bash build-essential ca-certificates clang curl file fakeroot git libxml2 \
        libplist-utils libtinfo6 make perl rsync unzip xz-utils zip \
    && rm -rf /var/lib/apt/lists/*

RUN http_proxy="${GITHUB_HTTP_PROXY:-$HTTP_PROXY}" \
    https_proxy="${GITHUB_HTTPS_PROXY:-$HTTPS_PROXY}" \
    git clone --recursive --depth 1 https://github.com/theos/theos.git "$THEOS"

RUN mkdir -p "$THEOS/toolchain/linux" "$THEOS/sdks" /opt/kidsios-cache \
    && http_proxy="${GITHUB_HTTP_PROXY:-$HTTP_PROXY}" \
       https_proxy="${GITHUB_HTTPS_PROXY:-$HTTPS_PROXY}" \
       curl --fail --location --retry 5 --retry-all-errors \
        --connect-timeout 20 --speed-time 60 --speed-limit 1024 \
        --output /opt/kidsios-cache/iOSToolchain-x86_64.tar.xz \
        https://github.com/L1ghtmann/llvm-project/releases/download/test-210562a/iOSToolchain-x86_64.tar.xz \
    && http_proxy="${GITHUB_HTTP_PROXY:-$HTTP_PROXY}" \
       https_proxy="${GITHUB_HTTPS_PROXY:-$HTTPS_PROXY}" \
       curl --fail --location --retry 5 --retry-all-errors \
        --connect-timeout 20 --speed-time 60 --speed-limit 1024 \
        --output /opt/kidsios-cache/iPhoneOS10.3.sdk.tar.xz \
        https://github.com/theos/sdks/releases/download/master-146e41f/iPhoneOS10.3.sdk.tar.xz \
    && tar -xJf /opt/kidsios-cache/iOSToolchain-x86_64.tar.xz -C "$THEOS/toolchain" \
    && tar -xJf /opt/kidsios-cache/iPhoneOS10.3.sdk.tar.xz -C "$THEOS/sdks"

WORKDIR /project
CMD ["bash", "-lc", "umask 022 && chmod -R a+rX /project/control && make ipa"]
