#!/bin/bash
# Manda para o Lixo os 9 vídeos de jogo da pasta Downloads do iCloud Drive:
#   - 6 repetidos (Vera Cruz, Petrolina, Central): só vão para o Lixo se a cópia
#     nos Documentos existir e tiver a MESMA duração (diferença de até 2 s).
#   - 3 que você liberou para apagar (IMG_6622, IMG_6712, IMG_6713).
# Vai para o Lixo (dá para recuperar com "Pôr de Volta" até esvaziar o Lixo).
# Atenção: apagar do iCloud Drive também tira do iPhone.
#
# Como usar (no Terminal):  bash ~/Downloads/icloud_jogos_para_o_lixo.sh
# VERSAO 1

case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in *UTF-8*|*utf8*) ;; *) export LC_ALL=en_US.UTF-8 ;; esac

IC="$HOME/Library/Mobile Documents/com~apple~CloudDocs/Downloads"
J="$HOME/Documents/2 América-PE/Profissional/Jogos e Cortes"

# vídeo do iCloud | cópia nos Documentos (vazio = sem cópia, liberado para apagar)
LISTA="IMG_6773.mov|1 TEMPO VERA CRUZ.mov
IMG_6774.mov|2 TEMPO VERA CRUZ.mov
IMG_6814.mov|america x petrolina.mov
IMG_6815.mov|america x petrolina 2 tempo.mov
IMG_6843.mov|1 TEMPO CENTRAL.mov
IMG_6844.mov|2 TEMPO CENTRAL.mov
IMG_6622.mov|
IMG_6712.mov|
IMG_6713.mov|"

dur() { mdls -raw -name kMDItemDurationSeconds "$1" 2>/dev/null | awk '{printf "%d", $1}'; }
gb() { du -k "$1" 2>/dev/null | awk '{printf "%.1f GB", $1/1048576}'; }

VAI=(); echo
echo "Conferindo..."
while IFS='|' read -r v c; do
  f="$IC/$v"
  if [ ! -e "$f" ]; then echo "  -  $v: não está no iCloud (já saiu?)"; continue; fi
  if [ -z "$c" ]; then echo "  OK $v ($(gb "$f")): liberado por você"; VAI+=("$f"); continue; fi
  if [ ! -e "$J/$c" ]; then echo "  NÃO $v: a cópia \"$c\" não está em Jogos e Cortes — fica no iCloud"; continue; fi
  a=$(dur "$f"); b=$(dur "$J/$c")
  if [ -z "$a" ] || [ -z "$b" ] || [ "$a" = 0 ]; then
    echo "  NÃO $v: não consegui ler a duração — fica no iCloud"; continue; fi
  d=$((a - b)); [ $d -lt 0 ] && d=$((-d))
  if [ $d -le 2 ]; then echo "  OK $v ($(gb "$f")): mesma duração de \"$c\" ($((a/60)) min)"; VAI+=("$f")
  else echo "  NÃO $v: duração diferente de \"$c\" ($((a/60)) x $((b/60)) min) — fica no iCloud"; fi
done <<< "$LISTA"

echo
[ ${#VAI[@]} -eq 0 ] && { echo "Nada para mandar ao Lixo."; exit 0; }
echo "${#VAI[@]} vídeo(s) vão para o Lixo (e saem do iCloud/iPhone)."
printf "Continuar? (s = sim / n = não) "
read -r ok
if [ "$ok" != "s" ] && [ "$ok" != "S" ]; then echo "Cancelado. Nada foi alterado."; exit 0; fi

n=0
for f in "${VAI[@]}"; do
  osascript -e "tell application \"Finder\" to delete POSIX file \"$f\"" >/dev/null 2>&1 && n=$((n + 1)) || echo "Não consegui mover: ${f##*/}"
done
echo
echo "Pronto! $n vídeo(s) no Lixo. Para liberar o espaço, esvazie o Lixo."
echo "Mudou de ideia? Abra o Lixo, clique com o botão direito no vídeo > Pôr de Volta."
