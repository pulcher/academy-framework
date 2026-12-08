FROM lscr.io/linuxserver/code-server:latest

USER root

RUN apt-get update && apt-get install -y \
    git \
    gh \
    curl \
    wget \
    vim \
    tmux \
    htop \
    tree \
    jq \
    unzip \
    zip \
    python3 \
    python3-pip \
    python3-venv \
    build-essential \
    openssh-client \
    net-tools \
    iputils-ping \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

#
# Trust mounted repositories
#
RUN git config --system --add safe.directory '*'

#
# Developer prompt
#
RUN echo 'export USER=developer' >> /etc/profile.d/developer.sh \
 && echo 'export PS1="developer@\\h:\\w\\$ "' >> /etc/profile.d/developer.sh

USER abc