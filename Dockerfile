# Pull base image.
FROM ubuntu:24.04

COPY . /opt/dishtiny

SHELL ["/bin/bash", "-c"]

# Define default working directory.
WORKDIR /opt/dishtiny

# Prevent interactive time zone config.
# adapted from https://askubuntu.com/a/1013396
ENV DEBIAN_FRONTEND=noninteractive

RUN \
  echo 'Acquire::http::Timeout "60";' >> "/etc/apt/apt.conf.d/99timeout" \
    && \
  echo 'Acquire::ftp::Timeout "60";' >> "/etc/apt/apt.conf.d/99timeout" \
    && \
  echo 'Acquire::Retries "100";' >> "/etc/apt/apt.conf.d/99timeout" \
    && \
  echo "buffed apt-get resiliency"

RUN \
  apt-get update -qq \
    && \
  apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    ccache \
    clang-18 \
    cmake \
    curl \
    doxygen \
    gdb \
    git \
    gzip \
    imagemagick \
    libbenchmark-dev \
    libclang-18-dev \
    libcurl4-openssl-dev \
    libdw-dev \
    libhdf5-openmpi-dev \
    liblzma-dev \
    libmetis-dev \
    libomp-dev \
    libopenmpi-dev \
    libsfml-dev \
    llvm-18-dev \
    locales \
    nodejs \
    npm \
    openmpi-bin \
    python3 \
    python3-dev \
    python3-pip \
    python3-venv \
    rename \
    sharutils \
    tar \
    tree \
    xz-utils \
    zip \
    zlib1g-dev \
    && \
  apt-get clean \
    && \
  rm -rf /var/lib/apt/lists/* \
    && \
  echo "installed apt packages"

# put clang 18 and its llvm tools on PATH
ENV PATH="/usr/lib/llvm-18/bin:${PATH}"

# adapted from https://users.open-mpi.narkive.com/tEPxZF0B/ompi-users-how-to-get-rid-of-openmpi-warning-unable-to-find-any-relevant-network-interfaces
RUN \
  echo "btl_base_warn_component_unused = 0" >> /etc/openmpi/openmpi-mca-params.conf \
    && \
  echo "configured system-wide openmpi mca parameters"

COPY container/policy.xml /etc/ImageMagick-6/policy.xml
COPY container/ccache.conf /etc/ccache.conf
ENV CCACHE_CONFIGPATH=/etc/ccache.conf

# install Python packages into a virtual environment on PATH
# (system pip is externally managed on ubuntu 24.04)
ENV VIRTUAL_ENV=/opt/venv
ENV PATH="${VIRTUAL_ENV}/bin:${PATH}"
RUN \
  python3 -m venv "${VIRTUAL_ENV}" \
    && \
  python3 -m pip install --no-cache-dir --timeout 60 --retries 100 --upgrade pip \
    && \
  python3 -m pip install --no-cache-dir --timeout 60 --retries 100 -r /opt/dishtiny/third-party/requirements.txt \
    && \
  python3 -m pip install --no-cache-dir --timeout 60 --retries 100 -r /opt/dishtiny/docs/requirements.txt \
    && \
  python3 -m pip install --no-cache-dir --timeout 60 --retries 100 editorconfig-checker==2.3.54 \
    && \
  ln -s "${VIRTUAL_ENV}/bin/ec" "${VIRTUAL_ENV}/bin/editorconfig-checker" \
    && \
  echo "installed Python packages"

RUN \
  ./third-party/install_emsdk.sh \
    && \
  ./third-party/install_force-cover.sh \
    && \
  echo "installed third party dependencies"

# set up locale
# adapted from https://stackoverflow.com/a/55077451
RUN \
  locale-gen en_US.UTF-8 \
    && \
  echo "generated en_US.UTF-8 locale"

# python needs this
ENV LC_ALL=C.UTF-8
ENV LANG=C.UTF-8

# default to clang, which gives ~5% better performance than GCC
ENV MPICH_CXX=clang++
ENV OMPI_CXX=clang++
ENV DISH_MPICXX=mpicxx.openmpi
ENV DISH_MPIEXEC=mpiexec.openmpi

# set up unprivileged user with access to /opt/dishtiny
RUN \
  useradd --create-home --shell /bin/bash user \
    && \
  chgrp --recursive user /opt/dishtiny \
    && \
  chmod --recursive g+rwx /opt/dishtiny \
    && \
  echo "user granted permissions to /opt/dishtiny"

USER user

CMD ["bash"]
