#!/bin/bash
# Diagnóstico de espaço antes de migrar para o Mac novo.
# SÓ LÊ: não move, não apaga, não renomeia nada.
#
# Como usar (no Terminal):  bash ~/Downloads/diagnostico_espaco.sh
# Resultado: ~/Desktop/diagnostico_espaco.txt  (me mande esse arquivo)
# VERSAO 1

case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in *UTF-8*|*utf8*) ;; *) export LC_ALL=en_US.UTF-8 ;; esac

OUT="$HOME/Desktop/diagnostico_espaco.txt"
cd "$HOME" || exit 1

tam() {   # KB -> texto legível
  awk -v k="$1" 'BEGIN{ if(k>=1048576) printf "%.1f GB", k/1048576; else if(k>=1024) printf "%.0f MB", k/1024; else printf "%d KB", k }'
}
lista_du() {   # pastas... -> "tamanho<TAB>pasta", maiores primeiro
  for d in "$@"; do
    [ -e "$d" ] || continue
    k=$(du -sk "$d" 2>/dev/null | awk '{print $1}')
    [ -n "$k" ] && printf '%s\t%s\n' "$k" "$d"
  done | sort -rn | while IFS=$'\t' read -r k d; do printf '  %10s   %s\n' "$(tam "$k")" "$d"; done
}

echo "Lendo o disco... (pode levar alguns minutos, não feche o Terminal)"
{
  echo "DIAGNÓSTICO DE ESPAÇO — $(date '+%d/%m/%Y %H:%M')"
  echo "Mac: $(sw_vers -productName 2>/dev/null) $(sw_vers -productVersion 2>/dev/null)"
  echo
  echo "=== DISCO ==="
  df -H / | awk 'NR==2{print "  Tamanho: "$2"   Usado: "$3"   Livre: "$4}'
  echo
  echo "=== PASTAS PRINCIPAIS (sua pasta de usuário) ==="
  lista_du Desktop Documents Downloads Movies Music Pictures Library Applications "Google Drive" "My Drive" Dropbox OneDrive
  echo
  echo "=== DENTRO DE DOCUMENTOS ==="
  lista_du Documents/*
  echo
  echo "=== UM NÍVEL ABAIXO (pastas grandes de Documentos) ==="
  lista_du Documents/*/* | head -40
  echo
  echo "=== DOWNLOADS E MESA ==="
  lista_du Downloads/* Desktop/* | head -40
  echo
  echo "=== FOTOS / MÚSICA / FILMES ==="
  lista_du Pictures/* Music/* Movies/* | head -20
  echo
  echo "=== LIBRARY (dados de apps — o que for grande eu explico) ==="
  lista_du Library/* | head -15
  echo
  lista_du "Library/Application Support"/* | head -15
  echo
  echo "=== APLICATIVOS (só para você lembrar o que reinstalar no M1) ==="
  ls /Applications "$HOME/Applications" 2>/dev/null | grep '\.app$' | sed 's/\.app$//' | sort -u | sed 's/^/  /'
  echo
  echo "=== 80 MAIORES ARQUIVOS (fora de Library) ==="
  find Desktop Documents Downloads Movies Music Pictures -type f -size +50M 2>/dev/null \
    | grep -v '\.photoslibrary/' | while IFS= read -r f; do
        k=$(du -k "$f" 2>/dev/null | awk '{print $1}'); printf '%s\t%s\t%s\n' "$k" "$(stat -f '%Sm' -t '%d/%m/%Y' "$f" 2>/dev/null)" "$f"
      done | sort -rn | head -80 | while IFS=$'\t' read -r k dt f; do printf '  %10s   %s   %s\n' "$(tam "$k")" "$dt" "$f"; done
  echo
  echo "=== TOTAL POR TIPO (Mesa + Documentos + Downloads) ==="
  find Desktop Documents Downloads -type f 2>/dev/null | while IFS= read -r f; do
      e="${f##*.}"; [ "$e" = "$f" ] && e="(sem extensão)"
      printf '%s\t%s\n' "$(echo "$e" | tr 'A-Z' 'a-z')" "$(stat -f '%z' "$f" 2>/dev/null)"
    done | awk -F'\t' '{s[$1]+=$2; n[$1]++} END{for(e in s) printf "%d\t%d\t%s\n", s[e]/1024, n[e], e}' \
    | sort -rn | head -20 | while IFS=$'\t' read -r k n e; do printf '  %10s   %5d arquivos   .%s\n' "$(tam "$k")" "$n" "$e"; done
  echo
  echo "=== VÍDEOS DO AMÉRICA (tamanho, data, caminho) ==="
  find "Documents/2 América-PE" -type f \( -iname '*.mov' -o -iname '*.mp4' -o -iname '*.m4v' \) 2>/dev/null \
    | while IFS= read -r f; do
        k=$(du -k "$f" 2>/dev/null | awk '{print $1}'); printf '%s\t%s\t%s\n' "$k" "$(stat -f '%Sm' -t '%Y-%m-%d' "$f" 2>/dev/null)" "$f"
      done | sort -t$'\t' -k3,3 > /tmp/diag_videos_$$.tsv
  awk -F'\t' '{s+=$1} END{printf "  Total: %d vídeos, %.1f GB\n", NR, s/1048576}' /tmp/diag_videos_$$.tsv
  cat /tmp/diag_videos_$$.tsv | while IFS=$'\t' read -r k dt f; do printf '  %s\t%s\t%s\n' "$k" "$dt" "${f#Documents/2 América-PE/}"; done
  rm -f /tmp/diag_videos_$$.tsv
  echo
  echo "=== SOBRAS EM DOWNLOADS (instaladores, zips, planos e desfazer antigos) ==="
  find Downloads -maxdepth 2 \( -iname '*.dmg' -o -iname '*.pkg' -o -iname '*.zip' -o -name 'PLANO_*' -o -name 'DESFAZER_*' -o -name '*(pode apagar)*' \) 2>/dev/null \
    | while IFS= read -r f; do k=$(du -sk "$f" 2>/dev/null | awk '{print $1}'); printf '  %10s   %s\n' "$(tam "$k")" "$f"; done
} > "$OUT" 2>/dev/null

echo
echo "Pronto! Nada foi alterado."
echo "O resultado está na Mesa: diagnostico_espaco.txt  — me mande esse arquivo."
open -e "$OUT" 2>/dev/null
