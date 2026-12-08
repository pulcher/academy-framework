FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    curl wget git gh vim tmux htop tree jq unzip zip build-essential \
    python3 python3-pip python3-venv nodejs npm ripgrep fd-find less sudo \
    openssh-client net-tools iputils-ping usbutils

RUN pip3 install --break-system-packages aider-chat

RUN npm install -g @anthropic-ai/claude-code

RUN useradd -ms /bin/bash developer

RUN git config --system --add safe.directory '*'

USER developer
WORKDIR /workspace
CMD ["/bin/bash"]
