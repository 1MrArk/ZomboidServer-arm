#use ubuntu image as the script is using apt
FROM ubuntu:jammy

#init env
ENV INSTALL_DIR="/zomboid-server"
ENV CACHEDIR="/Zomboid"
ENV BACKUPS="/pz_backups"
ENV DD_DIR="/depotdownloader"
ARG DEBIAN_FRONTEND=noninteractive

#create a non-root user
RUN useradd server -d /server -s /bin/bash -m

#make directories and change ownership
RUN mkdir -p "$INSTALL_DIR" && chown server "$INSTALL_DIR"
RUN mkdir -p "$CACHEDIR" && chown server "$CACHEDIR"
RUN mkdir -p "$BACKUPS" && chown server "$BACKUPS"

#install deps
RUN apt-get update -y && apt-get install -y -qq ciopfs fuse3 wget curl unzip jq gnupg ca-certificates python3 >/dev/null && rm -rf /var/lib/apt/lists/*

#add box64 apt repo and install it
RUN curl -fsSL https://ryanfortner.github.io/box64-debs/box64.list -o /etc/apt/sources.list.d/box64.list
RUN curl -fsSL https://ryanfortner.github.io/box64-debs/KEY.gpg | gpg --dearmor -o /etc/apt/trusted.gpg.d/box64-debs-archive-keyring.gpg
RUN apt-get update -qq && apt-get install -y -qq box64 && rm -rf /var/lib/apt/lists/*

#install depotdownloader
RUN curl -fsSL "$(curl -fsSL https://api.github.com/repos/SteamRE/DepotDownloader/releases/latest | jq -r '.assets[].browser_download_url' | grep -iE 'linux-arm64' | head -1)" -o /tmp/dd.zip && unzip -oq /tmp/dd.zip -d "$DD_DIR" && rm /tmp/dd.zip
RUN chmod +x "$DD_DIR/DepotDownloader" 

#init work directory and copy over the files
WORKDIR /server/
COPY . .

#run init script
RUN chmod +x "/server/init.sh"
ENTRYPOINT [ "/server/init.sh" ]

#switch to non-root user
USER server