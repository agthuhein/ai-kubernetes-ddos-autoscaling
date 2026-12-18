FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends tshark git ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*
COPY --from=ghcr.io/astral-sh/uv:0.11.32 /uv /usr/local/bin/uv
ENV UV_PYTHON_INSTALL_DIR=/opt/python
RUN uv python install 3.9 && uv venv -p 3.9 /opt/venv
COPY requirements.txt /tmp/requirements.txt
RUN uv pip install -p /opt/venv/bin/python -r /tmp/requirements.txt
RUN git clone https://github.com/doriguzzi/lucid-ddos.git /opt/lucid \
 && git -C /opt/lucid checkout 960ef782efae9f0535e4eef0c6d83edd311cda23
ENV PATH=/opt/venv/bin:$PATH
WORKDIR /work
