#!/bin/bash
# uso: ./run.sh nome "args..."  -> roda os 3 mapas em paralelo e junta a saída em /tmp/r_nome.txt
nome=$1; shift
for m in brasil eua europa; do /tmp/luau /tmp/sim_bundle.luau -a $m 30 ativo "$@" > /tmp/r_${nome}_$m.txt 2>&1 & done
wait
cat /tmp/r_${nome}_brasil.txt /tmp/r_${nome}_eua.txt /tmp/r_${nome}_europa.txt > /tmp/r_$nome.txt
