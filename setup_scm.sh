#!/usr/bin/env bash

scmpath=${1:-$PWD}
machine=${2:-derecho}
compiler=${3:-intel}

module purge
module use $scmpath/scm/etc/modules
module load ${machine}_${compiler}/2.1.1

# module purge removes ncarenv; restore what qcmd/qsub tools need
export PATH=$PATH:/glade/u/apps/derecho/25.10/opt/utils/bin
export NCAR_HOST=derecho
