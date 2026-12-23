FROM ubuntu:24.04
ENV LANG=C.UTF-8 LC_ALL=C.UTF-8 MAUDE_LIB=/opt/maude
WORKDIR /work
COPY scripts/install_ubuntu.sh scripts/get_alloy.sh scripts/
RUN bash scripts/install_ubuntu.sh && rm -rf /var/lib/apt/lists/* && bash scripts/get_alloy.sh
COPY model/ model/
COPY scripts/ scripts/
ENTRYPOINT ["bash", "scripts/check.sh"]
