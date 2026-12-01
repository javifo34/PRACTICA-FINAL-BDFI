#!/usr/bin/env bash
# Instala (sin sudo) Java 17, Spark 4.1.1, Kafka 2.13-4.2.0, sbt y el venv de Python en ~/bdfi-tools.
# Si algo ya está instalado, lo salta. Se ejecuta UNA vez (la víspera), con internet.
set -euo pipefail
cd "$(dirname "$0")/.."
BDFI_TOOLS="${BDFI_TOOLS:-$HOME/bdfi-tools}"
mkdir -p "$BDFI_TOOLS"
cd "$BDFI_TOOLS"

descarga() {  # url fichero
  [ -s "$2" ] || { echo ">> Descargando $2 ..."; curl -fL --retry 3 -o "$2.part" "$1" && mv "$2.part" "$2"; }
}

# --- Java 17 -----------------------------------------------------------------
if java -version 2>&1 | grep -q 'version "17'; then
  echo "OK  Java 17 ya instalado en el sistema"
elif [ ! -d jdk-17 ]; then
  descarga "https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.13%2B11/OpenJDK17U-jdk_x64_linux_hotspot_17.0.13_11.tar.gz" jdk17.tgz
  mkdir -p jdk-17 && tar xzf jdk17.tgz -C jdk-17 --strip-components=1
  echo "OK  Java 17 -> $BDFI_TOOLS/jdk-17"
else
  echo "OK  Java 17 ya instalado en $BDFI_TOOLS/jdk-17"
fi

# --- Spark 4.1.1 -------------------------------------------------------------
if [ ! -d spark-4.1.1-bin-hadoop3 ]; then
  descarga "https://archive.apache.org/dist/spark/spark-4.1.1/spark-4.1.1-bin-hadoop3.tgz" spark-4.1.1.tgz
  tar xzf spark-4.1.1.tgz
fi
echo "OK  Spark 4.1.1"

# --- Kafka 2.13-4.2.0 --------------------------------------------------------
if [ ! -d kafka_2.13-4.2.0 ]; then
  descarga "https://archive.apache.org/dist/kafka/4.2.0/kafka_2.13-4.2.0.tgz" kafka_2.13-4.2.0.tgz
  tar xzf kafka_2.13-4.2.0.tgz
fi
echo "OK  Kafka 2.13-4.2.0"

# --- sbt ---------------------------------------------------------------------
if [ ! -d sbt ]; then
  descarga "https://github.com/sbt/sbt/releases/download/v1.10.11/sbt-1.10.11.tgz" sbt.tgz
  tar xzf sbt.tgz
fi
echo "OK  sbt 1.10.11"

# --- Python venv (Python 3.10, 3.11 o 3.12; con 3.13 falla pyelasticsearch) ---
PY=""
for c in python3.12 python3.11 python3.10 python3; do
  if command -v "$c" >/dev/null 2>&1; then
    v=$("$c" -c 'import sys; print("%d%02d" % sys.version_info[:2])')
    if [ "$v" -ge 310 ] && [ "$v" -le 312 ]; then PY="$c"; break; fi
  fi
done
REQ="$OLDPWD/requirements.txt"
if [ -n "$PY" ] && [ ! -x venv/bin/python ]; then
  "$PY" -m venv venv || { echo "AVISO: no se pudo crear el venv con $PY (falta python3-venv); pruebo con uv"; rm -rf venv; PY=""; }
fi
if [ -z "$PY" ] && [ ! -x venv/bin/python ]; then
  # Tu sistema solo tiene Python 3.13+ (o < 3.10): descargamos un Python 3.12 aparte con uv, sin sudo.
  echo ">> No hay Python 3.10-3.12 utilizable: instalo Python 3.12 con uv (sin sudo)"
  export PATH="$HOME/.local/bin:$PATH"
  command -v uv >/dev/null 2>&1 || curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
  uv venv --seed --python 3.12 venv
fi
v=$(venv/bin/python -c 'import sys; print("%d%02d" % sys.version_info[:2])')
if [ "$v" -lt 310 ] || [ "$v" -gt 312 ]; then
  echo "ERROR: $BDFI_TOOLS/venv usa Python $v (hace falta 3.10-3.12). Bórralo (rm -rf $BDFI_TOOLS/venv) y repite."
  exit 1
fi
venv/bin/python -m pip install -q --upgrade pip
venv/bin/python -m pip install -q -r "$REQ"
echo "OK  venv $(venv/bin/python --version) -> $BDFI_TOOLS/venv"

# --- MongoDB -----------------------------------------------------------------
if command -v mongod >/dev/null 2>&1; then
  echo "OK  mongod encontrado: $(mongod --version | head -1)"
  command -v mongoimport >/dev/null || echo "AVISO: falta mongoimport (paquete mongodb-database-tools)"
  command -v mongosh >/dev/null || echo "AVISO: falta mongosh"
elif command -v docker >/dev/null 2>&1; then
  echo "OK  No hay mongod, pero hay docker: arrancar.sh usará el contenedor mongo:7.0.17"
else
  echo "AVISO: no hay MongoDB. En tu Ubuntu ejecuta: bash despliegue/00b_instalar_mongo_ubuntu.sh (pide sudo)"
fi

echo
echo "Instalación terminada. Siguiente paso:  bash despliegue/01_preparar.sh"
