#!/bin/bash
# Lista detalhada para escolher o que sai antes do Mac novo.
# SÓ LÊ: não move, não apaga, não renomeia nada.
#
# Como usar (no Terminal):  bash ~/Downloads/listar_para_limpeza.sh
# Resultado: ~/Desktop/lista_limpeza.txt  (me mande esse arquivo)
# VERSAO 1

case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in *UTF-8*|*utf8*) ;; *) export LC_ALL=en_US.UTF-8 ;; esac

OUT="$HOME/Desktop/lista_limpeza.txt"
cd "$HOME" || exit 1

linhas() {   # pastas... -> "KB<TAB>data<TAB>caminho" de cada arquivo
  find "$@" -type f ! -name '.DS_Store' 2>/dev/null | while IFS= read -r f; do
    printf '%s\t%s\t%s\n' "$(du -k "$f" 2>/dev/null | awk '{print $1}')" \
      "$(stat -f '%Sm' -t '%Y-%m-%d' "$f" 2>/dev/null)" "$f"
  done | sort -t$'\t' -k3,3
}

echo "Listando... (pode levar alguns minutos)"
{
  echo "LISTA PARA LIMPEZA — $(date '+%d/%m/%Y %H:%M')"
  echo "Formato: KB <TAB> data <TAB> caminho"
  echo
  echo "=== DOWNLOADS ==="
  linhas Downloads
  echo
  echo "=== MESA ==="
  linhas Desktop
  echo
  echo "=== TUBARÕES ==="
  linhas "Documents/9 Arquivo/Tubarões"
  echo
  echo "=== ANTES DE 2026 E AABB ==="
  linhas "Documents/9 Arquivo/Antes de 2026" "Documents/9 Arquivo/AABB"
  echo
  echo "=== FILMES (CapCut etc.) ==="
  find Movies -maxdepth 3 -mindepth 1 2>/dev/null | while IFS= read -r d; do
    printf '%s\t%s\n' "$(du -sk "$d" 2>/dev/null | awk '{print $1}')" "$d"; done | sort -rn | head -20
  echo
  echo "=== iCLOUD DRIVE (pastas) ==="
  find "Library/Mobile Documents" -maxdepth 2 -mindepth 1 2>/dev/null | while IFS= read -r d; do
    printf '%s\t%s\n' "$(du -sk "$d" 2>/dev/null | awk '{print $1}')" "$d"; done | sort -rn | head -25
  echo
  echo "=== FOTOS DO iCLOUD ==="
  defaults read com.apple.photolibraryd 2>/dev/null | grep -i -E 'cloud|optimi' | head -5
  defaults read com.apple.Photos 2>/dev/null | grep -i -E 'cloud|optimi' | head -5
  echo "(fim)"
} > "$OUT" 2>/dev/null

echo
echo "Pronto! Nada foi alterado."
echo "O resultado está na Mesa: lista_limpeza.txt — me mande esse arquivo."
open -e "$OUT" 2>/dev/null
