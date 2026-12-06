# LUCID capture image (recording + feature extraction of lab traffic).
#   Step 1: packet capture for training data (tcpdump).
#   Later:  live LUCID detector (tshark -> features -> numpy model).
# Ubuntu 24.04 = tshark 4.2.2, the SAME version used to build the training
# features (models/lucid/), because LUCID's features come from tshark's decoding.
# Build + load into kind:  make lucid-image
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      tcpdump tshark python3 python3-numpy procps ca-certificates \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /app
CMD ["sleep", "infinity"]
