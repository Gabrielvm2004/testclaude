#!/bin/bash
# Limpeza antes do Mac novo (M1), conforme o que você marcou na página
# "O que vai para o M1":
#   - o que vai: para a pasta certa em Documentos (América › Profissional, TCC, ...)
#   - o que sai: para ~/Para revisar antes de apagar  (NADA é apagado)
#
# - Mostra o plano antes (abre no TextEdit) e só aplica se você confirmar.
# - Nunca apaga arquivos nem sobrescreve (se o destino já existir, ganha " (2)").
# - Só remove pastas que ficaram VAZIAS depois da mudança.
# - Cria um script para DESFAZER tudo.
#
# Como usar (no Terminal):  bash ~/Downloads/limpeza_para_o_m1.sh
# VERSAO 1

case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in *UTF-8*|*utf8*) ;; *) export LC_ALL=en_US.UTF-8 ;; esac

DATA="$(date +%Y-%m-%d_%H-%M-%S)"
PLANO="$HOME/Downloads/PLANO_limpeza_$DATA.txt"
DESFAZER="$HOME/Downloads/DESFAZER_limpeza_$DATA.sh"
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT

livre() {   # caminho -> caminho que ainda não existe
  local p="$1" k=2 base ext
  [ -e "$p" ] || { echo "$p"; return; }
  if [ -d "$p" ] || [[ "${p##*/}" != *.* ]]; then base="$p"; ext=""; else base="${p%.*}"; ext=".${p##*.}"; fi
  while [ -e "$base ($k)$ext" ]; do k=$((k + 1)); done
  echo "$base ($k)$ext"
}

sed -n "/^: <<'__LISTA__'$/,/^__LISTA__$/p" "$0" | sed '1d;$d' > "$TMPD/lista"

OP=(); SRC=(); DST=(); faltando=0
while IFS=$'\t' read -r op src dst; do
  [ -z "$op" ] && continue
  OP+=("$op"); SRC+=("$src"); DST+=("$dst")
  if [ "$op" = mv ] && [ ! -e "$HOME/$src" ]; then faltando=$((faltando + 1)); echo "$src" >> "$TMPD/faltando"; fi
done < "$TMPD/lista"

# ---------- Plano ----------
{
  echo "PLANO DA LIMPEZA PARA O M1 — $DATA"
  echo "Nada foi mudado ainda. Volte ao Terminal para confirmar."
  echo "Formato:  item   <-   de onde vem      (agrupado pela pasta nova)"
  echo
  i=0
  while [ $i -lt ${#OP[@]} ]; do
    if [ "${OP[$i]}" = mv ] && [ -e "$HOME/${SRC[$i]}" ]; then
      d="${DST[$i]%/*}"; d="${d#Documents/}"
      o="${SRC[$i]%/*}"; o="${o#Documents/}"; [ "$o" = Desktop ] && o=Mesa
      printf '%s\t   %s   <-   %s\n' "$d" "${DST[$i]##*/}" "$o"
    fi
    i=$((i + 1))
  done | sort -t$'\t' -k1,1 -s | awk -F'\t' '$1!=g{g=$1; print "\n=== " g " ==="} {print $2}'
  if [ $faltando -gt 0 ]; then echo; echo "=== NÃO ENCONTRADOS (serão ignorados) ==="; cat "$TMPD/faltando"; fi
} > "$PLANO"

echo
echo "Itens a mover: $(( $(grep -c '<-' "$PLANO") ))"
[ $faltando -gt 0 ] && echo "Não encontrados (serão ignorados): $faltando"
echo "Por pasta nova (resumo):"
grep '^=== ' "$PLANO" | grep -v 'NÃO ENCONTRADOS' | sed 's/^=== //; s/ ===$//' | awk -F/ '{print $1}' | sort | uniq -c
echo "Pelas suas marcações: vão para o M1 ~29,9 GB | saem para revisão ~24,3 GB"
echo
echo "O plano completo está em: $PLANO"
open -e "$PLANO" 2>/dev/null
printf "Aplicar? (s = sim / n = não) "
read -r ok
if [ "$ok" != "s" ] && [ "$ok" != "S" ]; then echo "Cancelado. Nada foi alterado."; exit 0; fi

# ---------- Aplica (o desfazer volta na ordem inversa) ----------
PASSOS="$TMPD/passos"; : > "$PASSOS"
gerar_desfazer() {
  { echo "#!/bin/bash"; echo "# Desfaz a limpeza para o M1 feita em $DATA"
    awk '{a[NR]=$0} END{for(i=NR;i>=1;i--) print a[i]}' "$PASSOS"; } > "$DESFAZER"
}
trap 'gerar_desfazer; rm -rf "$TMPD"' EXIT

movidos=0; erros=0
i=0
while [ $i -lt ${#OP[@]} ]; do
  op="${OP[$i]}"; src="$HOME/${SRC[$i]}"; dst="$HOME/${DST[$i]}"
  i=$((i + 1))
  if [ "$op" = rmdir ]; then
    [ -d "$src" ] || continue
    rm -f "$src/.DS_Store" 2>/dev/null
    rmdir "$src" 2>/dev/null && printf 'mkdir -p %q\n' "$src" >> "$PASSOS"
    continue
  fi
  [ -e "$src" ] || continue
  mkdir -p "${dst%/*}"
  alvo="$(livre "$dst")"
  if mv "$src" "$alvo"; then
    printf 'mkdir -p %q && mv -n %q %q\n' "${src%/*}" "$alvo" "$src" >> "$PASSOS"
    movidos=$((movidos + 1))
  else
    erros=$((erros + 1))
  fi
done

echo
echo "Pronto! $movidos itens organizados."
[ $erros -gt 0 ] && echo "Atenção: $erros itens não puderam ser movidos (veja as mensagens acima)."
echo "Para desfazer:"
echo "  bash \"$DESFAZER\""
echo "O que saiu está em: ~/Para revisar antes de apagar  (olhe com calma antes de esvaziar)"
open "$HOME/Para revisar antes de apagar" 2>/dev/null
exit 0

: <<'__LISTA__'
mv	Downloads/2 as bolas 2.mov	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/2 as bolas 2.mov
mv	Downloads/2 as bolas.mov	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/2 as bolas.mov
mv	Downloads/748562D6-148A-4D55-8FA9-2BE366ADAF2C.MP4	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/748562D6-148A-4D55-8FA9-2BE366ADAF2C.MP4
mv	Downloads/América x Sete de setembro.pdf	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/América x Sete de setembro.pdf
mv	Downloads/BOLA PARADA CONTRA SETE 2.mov	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/BOLA PARADA CONTRA SETE 2.mov
mv	Downloads/BOLA PARADA CONTRA SETE.mov	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/BOLA PARADA CONTRA SETE.mov
mv	Downloads/BOLA PARADA SETE.mov	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/BOLA PARADA SETE.mov
mv	Downloads/Cópia de Cópia de Cópia de Análise adversário (1).mp4	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/Cópia de Cópia de Cópia de Análise adversário (1).mp4
mv	Downloads/Cópia de Cópia de Cópia de Análise adversário.mp4	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/Cópia de Cópia de Cópia de Análise adversário.mp4
mv	Downloads/Cópia de Cópia de Cópia de Análise adversário.pdf	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/Cópia de Cópia de Cópia de Análise adversário.pdf
mv	Downloads/D7D926DD-6646-4680-AB94-52ADAFA140EC.MP4	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/D7D926DD-6646-4680-AB94-52ADAFA140EC.MP4
mv	Downloads/EQUIPE EXPOSTA A CRUZAMENTOS.mov	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/EQUIPE EXPOSTA A CRUZAMENTOS.mov
mv	Downloads/MUDANÇA LADO DA BOLA E OCUP. ENTRELINHAS.mov	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/MUDANÇA LADO DA BOLA E OCUP. ENTRELINHAS.mov
mv	Downloads/Pre Jogo America x Sete de Setembro - Atualizados 2	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/Pre Jogo America x Sete de Setembro - Atualizados 2
mv	Downloads/Pre Jogo America x Sete de Setembro - Atualizados	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/Pre Jogo America x Sete de Setembro - Atualizados
mv	Downloads/Pre Jogo America x Sete de Setembro - PNG	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/Pre Jogo America x Sete de Setembro - PNG
mv	Downloads/Relatorio_America x sete setembro.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Relatorio_America x sete setembro.pdf
mv	Downloads/Sem Título 2.mov	Para revisar antes de apagar/Downloads/Sem Título 2.mov
mv	Downloads/Sem Título.mov	Para revisar antes de apagar/Downloads/Sem Título.mov
mv	Downloads/SeteDeSetembroECPE.png	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/SeteDeSetembroECPE.png
mv	Downloads/bola parada sete 3.mov	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/bola parada sete 3.mov
mv	Downloads/fechar por dentro.mov	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/fechar por dentro.mov
mv	Downloads/América x Guarany pré.mp4	Documents/2 América-PE/Profissional/Adversários/Guarany/América x Guarany pré.mp4
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Análise adversário (1).pdf	Documents/2 América-PE/Profissional/Adversários/Guarany/Cópia de Cópia de Cópia de Cópia de Análise adversário (1).pdf
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Análise adversário (2).pdf	Documents/2 América-PE/Profissional/Adversários/Guarany/Cópia de Cópia de Cópia de Cópia de Análise adversário (2).pdf
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Análise adversário (3).pdf	Documents/2 América-PE/Profissional/Adversários/Guarany/Cópia de Cópia de Cópia de Cópia de Análise adversário (3).pdf
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Análise adversário.mp4	Documents/2 América-PE/Profissional/Adversários/Guarany/Cópia de Cópia de Cópia de Cópia de Análise adversário.mp4
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Análise adversário.pdf	Documents/2 América-PE/Profissional/Adversários/Guarany/Cópia de Cópia de Cópia de Cópia de Análise adversário.pdf
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Análise adversário (1).mp4	Documents/2 América-PE/Profissional/Adversários/Guarany/Cópia de Cópia de Cópia de Cópia de Análise adversário (1).mp4
mv	Downloads/EXPOSIÇÃO ÀS DOBRAS.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/EXPOSIÇÃO ÀS DOBRAS.mov
mv	Downloads/Pre Jogo America x Guarany - PNG	Documents/2 América-PE/Profissional/Adversários/Guarany/Pre Jogo America x Guarany - PNG
mv	Downloads/Relatorio america x Guarani.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Relatorio america x Guarani.pdf
mv	Downloads/Sem Título 3.mov	Para revisar antes de apagar/Downloads/Sem Título 3.mov
mv	Downloads/Sem Título 4.mov	Para revisar antes de apagar/Downloads/Sem Título 4.mov
mv	Downloads/Sem Título 5.mov	Para revisar antes de apagar/Downloads/Sem Título 5.mov
mv	Downloads/Sem Título 6.mov	Para revisar antes de apagar/Downloads/Sem Título 6.mov
mv	Downloads/Sem Título 7.MOV	Para revisar antes de apagar/Downloads/Sem Título 7.MOV
mv	Downloads/Sem Título 8.mov	Para revisar antes de apagar/Downloads/Sem Título 8.mov
mv	Downloads/bola parada contra guarany.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/bola parada contra guarany.mov
mv	Downloads/fluxo de jogo pelos pontas.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/fluxo de jogo pelos pontas.mov
mv	Downloads/meio espaço a pouco preench. area.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/meio espaço a pouco preench. area.mov
mv	Downloads/pataque s costas 2.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/pataque s costas 2.mov
mv	Downloads/pataque s costas.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/pataque s costas.mov
mv	Downloads/saida a 3.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/saida a 3.mov
mv	Downloads/saida de bola.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/saida de bola.mov
mv	Downloads/sandoval progressao.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/sandoval progressao.mov
mv	Downloads/slide guarany 2.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/slide guarany 2.mov
mv	Downloads/slide guarany.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/slide guarany.mov
mv	Downloads/vantagem p cruzamentos.mov	Documents/2 América-PE/Profissional/Adversários/Guarany/vantagem p cruzamentos.mov
mv	Downloads/2 bola proxima.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/2 bola proxima.mov
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.mp4	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.mp4
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.pdf	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.pdf
mv	Downloads/Pre Jogo America x Vera Cruz - PNG	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/Pre Jogo America x Vera Cruz - PNG
mv	Downloads/Pre Jogo America x Vera Cruz Quartas - PNG	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/Pre Jogo America x Vera Cruz Quartas - PNG
mv	Downloads/Relatorio America x Vera cruz.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Relatorio America x Vera cruz.pdf
mv	Downloads/Relatorio_GPS_America_PE_America_x_Vera_Cruz_Quartas.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Relatorio_GPS_America_PE_America_x_Vera_Cruz_Quartas.pdf
mv	Downloads/Sem Título 10.mov	Para revisar antes de apagar/Downloads/Sem Título 10.mov
mv	Downloads/Sem Título 11.mov	Para revisar antes de apagar/Downloads/Sem Título 11.mov
mv	Downloads/Sem Título 12.mov	Para revisar antes de apagar/Downloads/Sem Título 12.mov
mv	Downloads/Sem Título 16.mov	Para revisar antes de apagar/Downloads/Sem Título 16.mov
mv	Downloads/Sem Título 17.mov	Para revisar antes de apagar/Downloads/Sem Título 17.mov
mv	Downloads/Sem Título 18.mov	Para revisar antes de apagar/Downloads/Sem Título 18.mov
mv	Downloads/Sem Título 19.mov	Para revisar antes de apagar/Downloads/Sem Título 19.mov
mv	Downloads/Sem Título 20.mov	Para revisar antes de apagar/Downloads/Sem Título 20.mov
mv	Downloads/Sem Título 21.mov	Para revisar antes de apagar/Downloads/Sem Título 21.mov
mv	Downloads/Sem Título 22.mov	Para revisar antes de apagar/Downloads/Sem Título 22.mov
mv	Downloads/Sem Título 23.mov	Para revisar antes de apagar/Downloads/Sem Título 23.mov
mv	Downloads/Sem Título 9.mov	Para revisar antes de apagar/Downloads/Sem Título 9.mov
mv	Downloads/VERA CRUZ PRÉ (1).mp4	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/VERA CRUZ PRÉ (1).mp4
mv	Downloads/VERA CRUZ PRÉ (1).pptx	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/VERA CRUZ PRÉ (1).pptx
mv	Downloads/VERA CRUZ PRÉ (2).mp4	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/VERA CRUZ PRÉ (2).mp4
mv	Downloads/VERA CRUZ PRÉ.mp4	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/VERA CRUZ PRÉ.mp4
mv	Downloads/VERA CRUZ PRÉ.pdf	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/VERA CRUZ PRÉ.pdf
mv	Downloads/VERA CRUZ PRÉ.pptx	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/VERA CRUZ PRÉ.pptx
mv	Downloads/america 1.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/america 1.mov
mv	Downloads/america 2.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/america 2.mov
mv	Downloads/america 3.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/america 3.mov
mv	Downloads/america 4.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/america 4.mov
mv	Downloads/america 5.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/america 5.mov
mv	Downloads/america 6.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/america 6.mov
mv	Downloads/b p.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/b p.mov
mv	Downloads/bola parada 1.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada 1.mov
mv	Downloads/bola parada 2.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada 2.mov
mv	Downloads/bola parada 4.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada 4.mov
mv	Downloads/bola parada 6.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada 6.mov
mv	Downloads/bola parada a favor vera.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada a favor vera.mov
mv	Downloads/bola parada aberta.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada aberta.mov
mv	Downloads/bola parada contra a gente.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada contra a gente.mov
mv	Downloads/bola parada contra vera.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada contra vera.mov
mv	Downloads/bola parada contra.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada contra.mov
mv	Downloads/bola parada contraaa.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/bola parada contraaa.mov
mv	Downloads/costas.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/costas.mov
mv	Downloads/danilo e murillo.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/danilo e murillo.mov
mv	Downloads/entrelinhas 19.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/entrelinhas 19.mov
mv	Downloads/entrelinhas!!!.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/entrelinhas!!!.mov
mv	Downloads/esp as costas laterais 2.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/esp as costas laterais 2.mov
mv	Downloads/esp. as costas dos laterais 3.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/esp. as costas dos laterais 3.mov
mv	Downloads/esp. as costas lateral.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/esp. as costas lateral.mov
mv	Downloads/espaçar defesa.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/espaçar defesa.mov
mv	Downloads/espaçar.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/espaçar.mov
mv	Downloads/espaço para os laterais.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/espaço para os laterais.mov
mv	Downloads/explorar costas dos vol.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/explorar costas dos vol.mov
mv	Downloads/explorar costas dos volantes.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/explorar costas dos volantes.mov
mv	Downloads/gol nosso.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/gol nosso.mov
mv	Downloads/jhon jhon 2.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/jhon jhon 2.mov
mv	Downloads/jhon jhon.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/jhon jhon.mov
mv	Downloads/jogo de cruz 4.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/jogo de cruz 4.mov
mv	Downloads/jogo de cruz 6.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/jogo de cruz 6.mov
mv	Downloads/jogo de cruz 9.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/jogo de cruz 9.mov
mv	Downloads/jogo de cruz. 3.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/jogo de cruz. 3.mov
mv	Downloads/jogo de cruz.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/jogo de cruz.mov
mv	Downloads/saida vera cruz.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/saida vera cruz.mov
mv	Downloads/transição def 2.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/transição def 2.mov
mv	Downloads/transição defensiva.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/transição defensiva.mov
mv	Downloads/veraaaa.mov	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/veraaaa.mov
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.mp4	Documents/2 América-PE/Profissional/Adversários/Ipojuca/Cópia de Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.mp4
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.pdf	Documents/2 América-PE/Profissional/Adversários/Ipojuca/Cópia de Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.pdf
mv	Downloads/Pre Jogo America x Ipojuca - PNG 2	Documents/2 América-PE/Profissional/Adversários/Ipojuca/Pre Jogo America x Ipojuca - PNG 2
mv	Downloads/Pre Jogo America x Ipojuca - PNG	Documents/2 América-PE/Profissional/Adversários/Ipojuca/Pre Jogo America x Ipojuca - PNG
mv	Downloads/Relatorio_America_PE_Ipojuca_07-11-2026.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Relatorio_America_PE_Ipojuca_07-11-2026.pdf
mv	Downloads/Sem Título 13.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/Sem Título 13.mov
mv	Downloads/Sem Título 14.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/Sem Título 14.mov
mv	Downloads/Sem Título 15.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/Sem Título 15.mov
mv	Downloads/bola parada 1 ipo.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/bola parada 1 ipo.mov
mv	Downloads/bola parada 2 ipo.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/bola parada 2 ipo.mov
mv	Downloads/bolas paradas 7.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/bolas paradas 7.mov
mv	Downloads/bolas paradas 9.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/bolas paradas 9.mov
mv	Downloads/bolas paradas.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/bolas paradas.mov
mv	Downloads/bolas parads 8.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/bolas parads 8.mov
mv	Downloads/circulaçao contra ipojuca.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/circulaçao contra ipojuca.mov
mv	Downloads/espaços 2.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/espaços 2.mov
mv	Downloads/espaços 3.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/espaços 3.mov
mv	Downloads/espaços.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/espaços.mov
mv	Downloads/fora dentro 2.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/fora dentro 2.mov
mv	Downloads/fora dentro 4.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/fora dentro 4.mov
mv	Downloads/fora dentro 5.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/fora dentro 5.mov
mv	Downloads/fora dentro.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/fora dentro.mov
mv	Downloads/pressao 10.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/pressao 10.mov
mv	Downloads/pressao 4.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/pressao 4.mov
mv	Downloads/pressao 8.mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/pressao 8.mov
mv	Downloads/pressao n .mov	Documents/2 América-PE/Profissional/Adversários/Ipojuca/pressao n .mov
mv	Downloads/América x Serrano PRÉ  (1).mp4	Documents/2 América-PE/Profissional/Adversários/Serrano/América x Serrano PRÉ  (1).mp4
mv	Downloads/América x Serrano PRÉ  (1).pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/América x Serrano PRÉ  (1).pdf
mv	Downloads/América x Serrano PRÉ .mp4	Documents/2 América-PE/Profissional/Adversários/Serrano/América x Serrano PRÉ .mp4
mv	Downloads/América x Serrano PRÉ .pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/América x Serrano PRÉ .pdf
mv	Downloads/América x Serrano PRÉ 1.mp4	Documents/2 América-PE/Profissional/Adversários/Serrano/América x Serrano PRÉ 1.mp4
mv	Downloads/América x Serrano PRÉ 1.pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/América x Serrano PRÉ 1.pdf
mv	Downloads/Cópia de Cópia de Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/Cópia de Cópia de Cópia de Cópia de Cópia de Cópia de Cópia de Análise adversário.pdf
mv	Downloads/Pre Jogo America x Serrano - PNG 2	Documents/2 América-PE/Profissional/Adversários/Serrano/Pre Jogo America x Serrano - PNG 2
mv	Downloads/Pre Jogo America x Serrano - PNG	Documents/2 América-PE/Profissional/Adversários/Serrano/Pre Jogo America x Serrano - PNG
mv	Downloads/Relatorio_America_PE_Serrano_10-11-2026.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Relatorio_America_PE_Serrano_10-11-2026.pdf
mv	Downloads/encaixe pressão.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/encaixe pressão.mov
mv	Downloads/entrelinhas.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/entrelinhas.mov
mv	Downloads/lado oposto!!.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/lado oposto!!.mov
mv	Downloads/não permitir sup. deles.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/não permitir sup. deles.mov
mv	Downloads/ocup. entrelinhas e lateral profundidade.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/ocup. entrelinhas e lateral profundidade.mov
mv	Downloads/paciencia p circular.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/paciencia p circular.mov
mv	Downloads/paciencia.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/paciencia.mov
mv	Downloads/pressão andar junto.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/pressão andar junto.mov
mv	Downloads/serrano 1.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/serrano 1.mov
mv	Downloads/serrano 2.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/serrano 2.mov
mv	Downloads/serrano 3.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/serrano 3.mov
mv	Downloads/serrano esc 2.pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/serrano esc 2.pdf
mv	Downloads/serrano esc 3.pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/serrano esc 3.pdf
mv	Downloads/serrano esc 4.pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/serrano esc 4.pdf
mv	Downloads/serrano esc 5.pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/serrano esc 5.pdf
mv	Downloads/serrano esc.pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/serrano esc.pdf
mv	Downloads/ze paulo.mov	Documents/2 América-PE/Profissional/Adversários/Serrano/ze paulo.mov
mv	Downloads/1 pressão petrolina 2.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/1 pressão petrolina 2.mov
mv	Downloads/1 pressão petrolina.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/1 pressão petrolina.mov
mv	Downloads/BOLAS PARADAS PETROLINA.mp4	Documents/2 América-PE/Profissional/Adversários/Petrolina/BOLAS PARADAS PETROLINA.mp4
mv	Downloads/BP PETROLINA 4.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/BP PETROLINA 4.mov
mv	Downloads/BP PETROLINA 6.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/BP PETROLINA 6.mov
mv	Downloads/BP PETROLINA 8.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/BP PETROLINA 8.mov
mv	Downloads/BP PETROLINA 9.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/BP PETROLINA 9.mov
mv	Downloads/PETROLINA 1.mp4	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA 1.mp4
mv	Downloads/PETROLINA PRÉ (1).pptx	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA PRÉ (1).pptx
mv	Downloads/PETROLINA PRÉ (2).pptx	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA PRÉ (2).pptx
mv	Downloads/PETROLINA PRÉ (3).pptx	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA PRÉ (3).pptx
mv	Downloads/PETROLINA PRÉ (4).pptx	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA PRÉ (4).pptx
mv	Downloads/PETROLINA PRÉ.pptx	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA PRÉ.pptx
mv	Downloads/PETROLINA PRÉ 1.mp4	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA PRÉ 1.mp4
mv	Downloads/PETROLINA SUMULA 1.pdf	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA SUMULA 1.pdf
mv	Downloads/PETROLINA SUMULA 2.pdf	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA SUMULA 2.pdf
mv	Downloads/PETROLINA SUMULA 3.pdf	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA SUMULA 3.pdf
mv	Downloads/PETROLINA SUMULA 4.pdf	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA SUMULA 4.pdf
mv	Downloads/PETROLINA SUMULA 5.pdf	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA SUMULA 5.pdf
mv	Downloads/PETROLINA SUMULA 6.pdf	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA SUMULA 6.pdf
mv	Downloads/PETROLINA SUMULA 7.pdf	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA SUMULA 7.pdf
mv	Downloads/Pre Jogo America x Petrolina - PNG 2	Documents/2 América-PE/Profissional/Adversários/Petrolina/Pre Jogo America x Petrolina - PNG 2
mv	Downloads/Pre Jogo America x Petrolina - PNG	Documents/2 América-PE/Profissional/Adversários/Petrolina/Pre Jogo America x Petrolina - PNG
mv	Downloads/Relatório  América FC x Petrolina.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Relatório  América FC x Petrolina.pdf
mv	Downloads/VIDEO PRELECAO.mp4	Documents/2 América-PE/Profissional/Adversários/Petrolina/VIDEO PRELECAO.mp4
mv	Downloads/ausencia de pressão nos volantes.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/ausencia de pressão nos volantes.mov
mv	Downloads/bola parada petro 2.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/bola parada petro 2.mov
mv	Downloads/bola parada petrolina.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/bola parada petrolina.mov
mv	Downloads/bolas_paradas_compilado_v2_sem_som.mp4	Documents/2 América-PE/Profissional/Adversários/Petrolina/bolas_paradas_compilado_v2_sem_som.mp4
mv	Downloads/bp PETROLINA 3.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/bp PETROLINA 3.mov
mv	Downloads/construção petrolina.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/construção petrolina.mov
mv	Downloads/deixam de fazer pressão.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/deixam de fazer pressão.mov
mv	Downloads/desajuste petrolina 2.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/desajuste petrolina 2.mov
mv	Downloads/desajuste petrolina 3.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/desajuste petrolina 3.mov
mv	Downloads/desajuste petrolina 5.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/desajuste petrolina 5.mov
mv	Downloads/desajuste petrolina.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/desajuste petrolina.mov
mv	Downloads/desajustes_compilado_sem_som.mp4	Documents/2 América-PE/Profissional/Adversários/Petrolina/desajustes_compilado_sem_som.mp4
mv	Downloads/entrelinhas extremos.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/entrelinhas extremos.mov
mv	Downloads/entrelinhas petrolina 7.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/entrelinhas petrolina 7.mov
mv	Downloads/entrelinhas petrolina 9.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/entrelinhas petrolina 9.mov
mv	Downloads/entrelinhas petrolina.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/entrelinhas petrolina.mov
mv	Downloads/entrelinhas_compilado_v3.mp4	Documents/2 América-PE/Profissional/Adversários/Petrolina/entrelinhas_compilado_v3.mp4
mv	Downloads/entrlinhas petrolina 6.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/entrlinhas petrolina 6.mov
mv	Downloads/extremos.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/extremos.mov
mv	Downloads/pressionam forte por dentro.mov	Documents/2 América-PE/Profissional/Adversários/Petrolina/pressionam forte por dentro.mov
mv	Downloads/2 as bolas e mob. ofensiva.mov	Documents/2 América-PE/Profissional/Adversários/Central/2 as bolas e mob. ofensiva.mov
mv	Downloads/CENTRAL PRÉ 1.mp4	Documents/2 América-PE/Profissional/Adversários/Central/CENTRAL PRÉ 1.mp4
mv	Downloads/CENTRAL PRÉ 1.pdf	Documents/2 América-PE/Profissional/Adversários/Central/CENTRAL PRÉ 1.pdf
mv	Downloads/Cópia CENTRAL 1.mp4	Documents/2 América-PE/Profissional/Adversários/Central/Cópia CENTRAL 1.mp4
mv	Downloads/Pre Jogo America x Central - PNG 2	Documents/2 América-PE/Profissional/Adversários/Central/Pre Jogo America x Central - PNG 2
mv	Downloads/Pre Jogo America x Central - PNG	Documents/2 América-PE/Profissional/Adversários/Central/Pre Jogo America x Central - PNG
mv	Downloads/Pré CENTRAL.pptx	Documents/2 América-PE/Profissional/Adversários/Central/Pré CENTRAL.pptx
mv	Downloads/Relatorio_GPS_America_PE_America_x_Central.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Relatorio_GPS_America_PE_America_x_Central.pdf
mv	Downloads/atrair p cprredor central.mov	Documents/2 América-PE/Profissional/Adversários/Central/atrair p cprredor central.mov
mv	Downloads/bp centraaaal.mov	Documents/2 América-PE/Profissional/Adversários/Central/bp centraaaal.mov
mv	Downloads/bp central 2.mov	Documents/2 América-PE/Profissional/Adversários/Central/bp central 2.mov
mv	Downloads/bp central 3.mov	Documents/2 América-PE/Profissional/Adversários/Central/bp central 3.mov
mv	Downloads/bp central.mov	Documents/2 América-PE/Profissional/Adversários/Central/bp central.mov
mv	Downloads/bp centralll.mov	Documents/2 América-PE/Profissional/Adversários/Central/bp centralll.mov
mv	Downloads/bp contra 2.mov	Documents/2 América-PE/Profissional/Adversários/Central/bp contra 2.mov
mv	Downloads/bp contra central.mov	Documents/2 América-PE/Profissional/Adversários/Central/bp contra central.mov
mv	Downloads/bp_central_contra_compilado_v2_sem_som.mp4	Documents/2 América-PE/Profissional/Adversários/Central/bp_central_contra_compilado_v2_sem_som.mp4
mv	Downloads/encaixe de pressão central.mov	Documents/2 América-PE/Profissional/Adversários/Central/encaixe de pressão central.mov
mv	Downloads/encaixe pressao 7.mov	Documents/2 América-PE/Profissional/Adversários/Central/encaixe pressao 7.mov
mv	Downloads/encaixe pressao.mov	Documents/2 América-PE/Profissional/Adversários/Central/encaixe pressao.mov
mv	Downloads/fuga de pressão central.mov	Documents/2 América-PE/Profissional/Adversários/Central/fuga de pressão central.mov
mv	Downloads/impeto defensivo dos extremos.mov	Documents/2 América-PE/Profissional/Adversários/Central/impeto defensivo dos extremos.mov
mv	Downloads/letaral baixo dando mobilidade.mov	Documents/2 América-PE/Profissional/Adversários/Central/letaral baixo dando mobilidade.mov
mv	Downloads/mob ofensiva 2.mov	Documents/2 América-PE/Profissional/Adversários/Central/mob ofensiva 2.mov
mv	Downloads/mob ofensiva 3.mov	Documents/2 América-PE/Profissional/Adversários/Central/mob ofensiva 3.mov
mv	Downloads/mob. ofensiva.mov	Documents/2 América-PE/Profissional/Adversários/Central/mob. ofensiva.mov
mv	Downloads/mobilidade_ofensiva_compilado_v2_sem_som (1).mp4	Documents/2 América-PE/Profissional/Adversários/Central/mobilidade_ofensiva_compilado_v2_sem_som (1).mp4
mv	Downloads/mobilidade_ofensiva_compilado_v2_sem_som.mp4	Documents/2 América-PE/Profissional/Adversários/Central/mobilidade_ofensiva_compilado_v2_sem_som.mp4
mv	Downloads/mobilidades!!.mov	Documents/2 América-PE/Profissional/Adversários/Central/mobilidades!!.mov
mv	Downloads/nao costumam acompanhar mov. dos nossos atacantes.mov	Documents/2 América-PE/Profissional/Adversários/Central/nao costumam acompanhar mov. dos nossos atacantes.mov
mv	Downloads/pressao contra 2.mov	Documents/2 América-PE/Profissional/Adversários/Central/pressao contra 2.mov
mv	Downloads/pressao_compilado_v3_sem_som.mp4	Documents/2 América-PE/Profissional/Adversários/Central/pressao_compilado_v3_sem_som.mp4
mv	Downloads/pressao_contra_compilado_sem_som.mp4	Documents/2 América-PE/Profissional/Adversários/Central/pressao_contra_compilado_sem_som.mp4
mv	Downloads/pressão contra 3 !!.mov	Documents/2 América-PE/Profissional/Adversários/Central/pressão contra 3 !!.mov
mv	Downloads/pressão contra 4.mov	Documents/2 América-PE/Profissional/Adversários/Central/pressão contra 4.mov
mv	Downloads/pressão contra.mov	Documents/2 América-PE/Profissional/Adversários/Central/pressão contra.mov
mv	Downloads/pressão deixando homem livre.mov	Documents/2 América-PE/Profissional/Adversários/Central/pressão deixando homem livre.mov
mv	Downloads/ter pressão proxima dos extremos.mov	Documents/2 América-PE/Profissional/Adversários/Central/ter pressão proxima dos extremos.mov
mv	Downloads/teremos homem livre para circular.mov	Documents/2 América-PE/Profissional/Adversários/Central/teremos homem livre para circular.mov
mv	Downloads/zag pelo lado direito....mov	Documents/2 América-PE/Profissional/Adversários/Central/zag pelo lado direito....mov
mv	Downloads/PRÉ IBIS 1 (1).mp4	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1 (1).mp4
mv	Downloads/PRÉ IBIS 1 (1).pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1 (1).pdf
mv	Downloads/PRÉ IBIS 1 (1).pptx	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1 (1).pptx
mv	Downloads/PRÉ IBIS 1 (2).pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1 (2).pdf
mv	Downloads/PRÉ IBIS 1 (2).pptx	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1 (2).pptx
mv	Downloads/PRÉ IBIS 1 (3).pptx	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1 (3).pptx
mv	Downloads/PRÉ IBIS 1.mp4	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1.mp4
mv	Downloads/PRÉ IBIS 1.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1.pdf
mv	Downloads/PRÉ IBIS 1.pptx	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1.pptx
mv	Downloads/Pre Jogo America x Ibis - PNG 2	Documents/2 América-PE/Profissional/Adversários/Ibis/Pre Jogo America x Ibis - PNG 2
mv	Downloads/Pre Jogo America x Ibis - PNG	Documents/2 América-PE/Profissional/Adversários/Ibis/Pre Jogo America x Ibis - PNG
mv	Downloads/Pre Jogo America x Ibis Final - 10 a 19	Documents/2 América-PE/Profissional/Adversários/Ibis/Pre Jogo America x Ibis Final - 10 a 19
mv	Downloads/Pre Jogo America x Ibis Final - PNG 2	Documents/2 América-PE/Profissional/Adversários/Ibis/Pre Jogo America x Ibis Final - PNG 2
mv	Downloads/Pre Jogo America x Ibis Final - PNG	Documents/2 América-PE/Profissional/Adversários/Ibis/Pre Jogo America x Ibis Final - PNG
mv	Downloads/Pre Jogo America x Ibis Final - reenvio	Documents/2 América-PE/Profissional/Adversários/Ibis/Pre Jogo America x Ibis Final - reenvio
mv	Downloads/america 1.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/america 1.pdf
mv	Downloads/america 2.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/america 2.pdf
mv	Downloads/america 3.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/america 3.pdf
mv	Downloads/america 4.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/america 4.pdf
mv	Downloads/amerixa x ibis este.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/amerixa x ibis este.pdf
mv	Downloads/bp contra ibis.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/bp contra ibis.mov
mv	Downloads/bp cpntra ibis.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/bp cpntra ibis.mov
mv	Downloads/bp ibis 1.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/bp ibis 1.mov
mv	Downloads/bp ibis 5.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/bp ibis 5.mov
mv	Downloads/bp ibis.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/bp ibis.mov
mv	Downloads/bp_ibis_compilado_v2_sem_som.mp4	Documents/2 América-PE/Profissional/Adversários/Ibis/bp_ibis_compilado_v2_sem_som.mp4
mv	Downloads/c98137f1-935f-40ad-8856-9b79c7935efb.MP4	Documents/2 América-PE/Profissional/Adversários/Ibis/c98137f1-935f-40ad-8856-9b79c7935efb.MP4
mv	Downloads/comb dentro.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/comb dentro.mov
mv	Downloads/combbbb dentro.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/combbbb dentro.mov
mv	Downloads/construção ibis.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/construção ibis.mov
mv	Downloads/d17c630e-87da-4f26-8fa9-fcc853a3c43b.MP4	Documents/2 América-PE/Profissional/Adversários/Ibis/d17c630e-87da-4f26-8fa9-fcc853a3c43b.MP4
mv	Downloads/defender área.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/defender área.mov
mv	Downloads/dentro.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/dentro.mov
mv	Downloads/dentrooo2 .mov	Documents/2 América-PE/Profissional/Adversários/Ibis/dentrooo2 .mov
mv	Downloads/dif em lado oposto.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/dif em lado oposto.mov
mv	Downloads/dificuldades em defender.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/dificuldades em defender.mov
mv	Downloads/ibis bp.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/ibis bp.mov
mv	Downloads/jogo combinado.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/jogo combinado.mov
mv	Downloads/jogo por dentro.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/jogo por dentro.mov
mv	Downloads/jogo por dentrooo.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/jogo por dentrooo.mov
mv	Downloads/jogo_por_dentro_compilado_sem_som.mp4	Documents/2 América-PE/Profissional/Adversários/Ibis/jogo_por_dentro_compilado_sem_som.mp4
mv	Downloads/pressionados.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/pressionados.mov
mv	Downloads/sumula 1 ibis.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/sumula 1 ibis.pdf
mv	Downloads/sumula 2 ibis.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/sumula 2 ibis.pdf
mv	Downloads/sumula 3 ibis.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/sumula 3 ibis.pdf
mv	Downloads/sumula 4 ibis.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/sumula 4 ibis.pdf
mv	Downloads/tentam construir demais.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/tentam construir demais.mov
mv	Downloads/tentam sempre combinar por dentro.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/tentam sempre combinar por dentro.mov
mv	Downloads/tentam sempre jogar.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/tentam sempre jogar.mov
mv	Downloads/tentam sempre jogarrr.mov	Documents/2 América-PE/Profissional/Adversários/Ibis/tentam sempre jogarrr.mov
mv	Downloads/tentam_jogar_e_dificuldades_defensivas_sem_som.mp4	Documents/2 América-PE/Profissional/Adversários/Ibis/tentam_jogar_e_dificuldades_defensivas_sem_som.mp4
mv	Downloads/videos_juntos_16x9_com_som.mp4	Documents/2 América-PE/Profissional/Adversários/Ibis/videos_juntos_16x9_com_som.mp4
mv	Downloads/videos_juntos_invertido_com_som.mp4	Documents/2 América-PE/Profissional/Adversários/Ibis/videos_juntos_invertido_com_som.mp4
mv	Downloads/ATAQUE A ESPAÇO 1.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/ATAQUE A ESPAÇO 1.mov
mv	Downloads/ATAQUE A ESPAÇO 2.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/ATAQUE A ESPAÇO 2.mov
mv	Downloads/ATAQUE A ESPAÇO 3.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/ATAQUE A ESPAÇO 3.mov
mv	Downloads/BOLA PARADA MEIAO.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/BOLA PARADA MEIAO.mov
mv	Downloads/BOLA PARADA MEIÃO 2.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/BOLA PARADA MEIÃO 2.mov
mv	Downloads/BOLA PARADA MEIÃO.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/BOLA PARADA MEIÃO.mov
mv	Downloads/BOLA PARADA.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/BOLA PARADA.mov
mv	Downloads/COMBINAÇÕES.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/COMBINAÇÕES.mov
mv	Downloads/DINAMICA DE TERCEIRO.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/DINAMICA DE TERCEIRO.mov
mv	Downloads/JOGO DE APROXIMAÇÕES.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/JOGO DE APROXIMAÇÕES.mov
mv	Downloads/ORG. DEFENSIVA.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/ORG. DEFENSIVA.mov
mv	Downloads/ORG. EXPLORANDO ALAS 2.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/ORG. EXPLORANDO ALAS 2.mov
mv	Downloads/ORGANIZAÇÃO EXPLORANDO ALAS.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/ORGANIZAÇÃO EXPLORANDO ALAS.mov
mv	Downloads/PRESSÃO 1.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/PRESSÃO 1.mov
mv	Downloads/PRESSÃO 10.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/PRESSÃO 10.mov
mv	Downloads/PRESSÃO 2.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/PRESSÃO 2.mov
mv	Downloads/PRESSÃO 3.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/PRESSÃO 3.mov
mv	Downloads/PRESSÃO 4.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/PRESSÃO 4.mov
mv	Downloads/PRESSÃO VIDEO.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/PRESSÃO VIDEO.mov
mv	Downloads/ataque_ao_espaco_3_lances.mp4	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/ataque_ao_espaco_3_lances.mp4
mv	Downloads/ataque_ao_espaco_final_v2.mp4	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/ataque_ao_espaco_final_v2.mp4
mv	Downloads/bola parada meiãoo 2.mov	Documents/2 América-PE/Profissional/Adversários/Dezembro (Meião e modelo de trabalho)/bola parada meiãoo 2.mov
mv	Desktop/Gravação de Tela 2026-12-05 às 10.16.33.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-05 às 10.16.33.mov
mv	Desktop/Gravação de Tela 2026-12-05 às 10.18.37.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-05 às 10.18.37.mov
mv	Desktop/Gravação de Tela 2026-12-05 às 10.21.58.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-05 às 10.21.58.mov
mv	Desktop/Gravação de Tela 2026-12-05 às 10.30.05.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-05 às 10.30.05.mov
mv	Desktop/Gravação de Tela 2026-12-05 às 10.41.38.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-05 às 10.41.38.mov
mv	Desktop/Gravação de Tela 2026-12-05 às 10.45.43.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-05 às 10.45.43.mov
mv	Desktop/Gravação de Tela 2026-12-05 às 16.31.09.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-05 às 16.31.09.mov
mv	Desktop/Gravação de Tela 2026-12-05 às 16.43.36.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-05 às 16.43.36.mov
mv	Desktop/Gravação de Tela 2026-12-05 às 16.44.43.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-05 às 16.44.43.mov
mv	Desktop/Gravação de Tela 2026-12-13 às 18.06.44.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-13 às 18.06.44.mov
mv	Desktop/Gravação de Tela 2026-12-13 às 18.13.47.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-13 às 18.13.47.mov
mv	Desktop/Gravação de Tela 2026-12-13 às 18.17.03.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-13 às 18.17.03.mov
mv	Desktop/Gravação de Tela 2026-12-13 às 18.20.13.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-13 às 18.20.13.mov
mv	Desktop/Gravação de Tela 2026-12-13 às 18.20.40.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-13 às 18.20.40.mov
mv	Desktop/Gravação de Tela 2026-12-13 às 20.02.47.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-13 às 20.02.47.mov
mv	Desktop/Gravação de Tela 2026-12-17 às 08.31.51.mov	Para revisar antes de apagar/Mesa/Gravação de Tela 2026-12-17 às 08.31.51.mov
mv	Downloads/Cópia de Cópia de Análise adversário (1).mp4	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Cópia de Cópia de Análise adversário (1).mp4
mv	Downloads/Cópia de Cópia de Análise adversário (1).pdf	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Cópia de Cópia de Análise adversário (1).pdf
mv	Downloads/Cópia de Cópia de Análise adversário (2).pdf	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Cópia de Cópia de Análise adversário (2).pdf
mv	Downloads/Cópia de Cópia de Análise adversário (3).pdf	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Cópia de Cópia de Análise adversário (3).pdf
mv	Downloads/Cópia de Cópia de Análise adversário (4).pdf	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Cópia de Cópia de Análise adversário (4).pdf
mv	Downloads/Cópia de Cópia de Análise adversário.mp4	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Cópia de Cópia de Análise adversário.mp4
mv	Downloads/Cópia de Cópia de Análise adversário.pdf	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Cópia de Cópia de Análise adversário.pdf
mv	Downloads/Gravação de Tela 2026-10-19 às 14.32.10 2.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Gravação de Tela 2026-10-19 às 14.32.10 2.mov
mv	Downloads/Gravação de Tela 2026-10-19 às 14.32.10.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Gravação de Tela 2026-10-19 às 14.32.10.mov
mv	Downloads/Gravação de Tela 2026-10-19 às 14.37.19 2.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Gravação de Tela 2026-10-19 às 14.37.19 2.mov
mv	Downloads/Gravação de Tela 2026-10-19 às 14.37.19.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Gravação de Tela 2026-10-19 às 14.37.19.mov
mv	Downloads/Gravação de Tela 2026-10-19 às 18.20.03 2.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Gravação de Tela 2026-10-19 às 18.20.03 2.mov
mv	Downloads/Gravação de Tela 2026-10-19 às 18.20.03.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Gravação de Tela 2026-10-19 às 18.20.03.mov
mv	Downloads/Gravação de Tela 2026-10-19 às 18.41.54 2.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Gravação de Tela 2026-10-19 às 18.41.54 2.mov
mv	Downloads/Gravação de Tela 2026-10-19 às 18.41.54.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/Gravação de Tela 2026-10-19 às 18.41.54.mov
mv	Downloads/ataque aos espaços.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/ataque aos espaços.mov
mv	Downloads/organizações.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/organizações.mov
mv	Downloads/pressão.mov	Documents/2 América-PE/A definir/Adversários/Adversário a definir (19-10)/pressão.mov
mv	Downloads/Relatório dados América x Treze 2.pdf	Documents/2 América-PE/Profissional/Adversários/Treze/Relatório dados América x Treze 2.pdf
mv	Downloads/Relatório dados América x Treze.pdf	Documents/2 América-PE/Profissional/Adversários/Treze/Relatório dados América x Treze.pdf
mv	Downloads/1 TEMPO CENTRAL.mov	Documents/2 América-PE/Profissional/Jogos e Cortes/1 TEMPO CENTRAL.mov
mv	Downloads/1 TEMPO VERA CRUZ.mov	Documents/2 América-PE/Profissional/Jogos e Cortes/1 TEMPO VERA CRUZ.mov
mv	Downloads/2 TEMPO CENTRAL.mov	Documents/2 América-PE/Profissional/Jogos e Cortes/2 TEMPO CENTRAL.mov
mv	Downloads/2 TEMPO VERA CRUZ.mov	Documents/2 América-PE/Profissional/Jogos e Cortes/2 TEMPO VERA CRUZ.mov
mv	Downloads/america x petrolina 2 tempo.mov	Documents/2 América-PE/Profissional/Jogos e Cortes/america x petrolina 2 tempo.mov
mv	Downloads/america x petrolina.mov	Documents/2 América-PE/Profissional/Jogos e Cortes/america x petrolina.mov
mv	Downloads/1 Ataque ao espaco.mp4	Documents/2 América-PE/Profissional/Relatórios e Treinos/1 Ataque ao espaco.mp4
mv	Downloads/2 Entrelinhas.mp4	Documents/2 América-PE/Profissional/Relatórios e Treinos/2 Entrelinhas.mp4
mv	Downloads/3 Pressao alta.mp4	Documents/2 América-PE/Profissional/Relatórios e Treinos/3 Pressao alta.mp4
mv	Downloads/4 Bolas paradas.mp4	Documents/2 América-PE/Profissional/Relatórios e Treinos/4 Bolas paradas.mp4
mv	Downloads/Cartões – Turno Forró.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Cartões – Turno Forró.pdf
mv	Downloads/Controle de cartões.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Controle de cartões.pdf
mv	Downloads/MODELO DE TRABALHO.mp4	Documents/2 América-PE/Profissional/Relatórios e Treinos/MODELO DE TRABALHO.mp4
mv	Downloads/Pasta_01_Rondos_Forca.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_01_Rondos_Forca.pdf
mv	Downloads/Pasta_01_Rondos_Forca	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_01_Rondos_Forca
mv	Downloads/Pasta_02_Transicoes.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_02_Transicoes.pdf
mv	Downloads/Pasta_02_Transicoes	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_02_Transicoes
mv	Downloads/Pasta_03_Organizacao.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_03_Organizacao.pdf
mv	Downloads/Pasta_03_Organizacao	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_03_Organizacao
mv	Downloads/Pasta_04_Passe_Finalizacao.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_04_Passe_Finalizacao.pdf
mv	Downloads/Plano de Treino 15-10.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Plano de Treino 15-10.pdf
mv	Downloads/Plano de Treino( 17-09).pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Plano de Treino( 17-09).pdf
mv	Downloads/Plano_de_Treino_03_11.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Plano_de_Treino_03_11.pdf
mv	Downloads/Plano_de_Treino_1006 (1).pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Plano_de_Treino_1006 (1).pdf
mv	Downloads/Plano_de_Treino_1006 (2).pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Plano_de_Treino_1006 (2).pdf
mv	Downloads/Plano_de_Treino_1006 (3).pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Plano_de_Treino_1006 (3).pdf
mv	Downloads/Plano_de_Treino_1006.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Plano_de_Treino_1006.pdf
mv	Downloads/Planos_de_Treino_America_FC_06-10_a_28-11.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Planos_de_Treino_America_FC_06-10_a_28-11.pdf
mv	Downloads/Programacao_Semanal.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Programacao_Semanal.pdf
mv	Downloads/export 2	Documents/2 América-PE/Profissional/Relatórios e Treinos/export 2
mv	Downloads/export 3	Documents/2 América-PE/Profissional/Relatórios e Treinos/export 3
mv	Downloads/export 4	Documents/2 América-PE/Profissional/Relatórios e Treinos/export 4
mv	Downloads/export	Documents/2 América-PE/Profissional/Relatórios e Treinos/export
mv	Downloads/01-capa-story.png	Documents/2 América-PE/Clube/Artes/01-capa-story.png
mv	Downloads/01.png	Documents/2 América-PE/Clube/Artes/01.png
mv	Downloads/02 (1).png	Documents/2 América-PE/Clube/Artes/02 (1).png
mv	Downloads/02 (2).png	Documents/2 América-PE/Clube/Artes/02 (2).png
mv	Downloads/02 (3).png	Documents/2 América-PE/Clube/Artes/02 (3).png
mv	Downloads/02 (4).png	Documents/2 América-PE/Clube/Artes/02 (4).png
mv	Downloads/02.png	Documents/2 América-PE/Clube/Artes/02.png
mv	Downloads/03.png	Documents/2 América-PE/Clube/Artes/03.png
mv	Downloads/04 (1).png	Documents/2 América-PE/Clube/Artes/04 (1).png
mv	Downloads/04.png	Documents/2 América-PE/Clube/Artes/04.png
mv	Downloads/09 (1).png	Documents/2 América-PE/Clube/Artes/09 (1).png
mv	Downloads/09.png	Documents/2 América-PE/Clube/Artes/09.png
mv	Downloads/10-canva.jpg	Documents/2 América-PE/Clube/Artes/10-canva.jpg
mv	Downloads/10.png	Documents/2 América-PE/Clube/Artes/10.png
mv	Downloads/15.png	Documents/2 América-PE/Clube/Artes/15.png
mv	Downloads/18.png	Documents/2 América-PE/Clube/Artes/18.png
mv	Downloads/America_Trajetoria_e_Frase (1).pdf	Documents/2 América-PE/Clube/Artes/America_Trajetoria_e_Frase (1).pdf
mv	Downloads/America_Trajetoria_e_Frase (2).pdf	Documents/2 América-PE/Clube/Artes/America_Trajetoria_e_Frase (2).pdf
mv	Downloads/America_Trajetoria_e_Frase.pdf	Documents/2 América-PE/Clube/Artes/America_Trajetoria_e_Frase.pdf
mv	Downloads/Frase (1).png	Documents/2 América-PE/Clube/Artes/Frase (1).png
mv	Downloads/Frase.png	Documents/2 América-PE/Clube/Artes/Frase.png
mv	Downloads/Numeros (1).png	Documents/2 América-PE/Clube/Artes/Numeros (1).png
mv	Downloads/Numeros (2).png	Documents/2 América-PE/Clube/Artes/Numeros (2).png
mv	Downloads/Numeros.png	Documents/2 América-PE/Clube/Artes/Numeros.png
mv	Downloads/Apresentacao_TCC_Gabriel_Miranda (1).pptx	Documents/1 TCC/Escrita/Versões/Apresentacao_TCC_Gabriel_Miranda (1).pptx
mv	Downloads/Apresentacao_TCC_Gabriel_Miranda.pptx	Documents/1 TCC/Escrita/Versões/Apresentacao_TCC_Gabriel_Miranda.pptx
mv	Downloads/Convite (stories 1080 × 1920) (1).png	Documents/1 TCC/Escrita/Versões/Convite (stories 1080 × 1920) (1).png
mv	Downloads/Convite (stories 1080 × 1920).png	Documents/1 TCC/Escrita/Versões/Convite (stories 1080 × 1920).png
mv	Downloads/Convite – Apresentação do TCC.pdf	Documents/1 TCC/Escrita/Versões/Convite – Apresentação do TCC.pdf
mv	Downloads/Criatividade por meio do passe (1).pdf	Documents/1 TCC/Escrita/Versões/Criatividade por meio do passe (1).pdf
mv	Downloads/Criatividade por meio do passe (2).pdf	Documents/1 TCC/Escrita/Versões/Criatividade por meio do passe (2).pdf
mv	Downloads/Criatividade por meio do passe.pdf	Documents/1 TCC/Escrita/Versões/Criatividade por meio do passe.pdf
mv	Downloads/Defesa_TCC_vinho_final.pptx.pdf	Documents/1 TCC/Escrita/Versões/Defesa_TCC_vinho_final.pptx.pdf
mv	Downloads/Guia_Tese_Reis_x_TCC.pdf	Documents/1 TCC/Escrita/Versões/Guia_Tese_Reis_x_TCC.pdf
mv	Downloads/Ideias_Discussao_TCC.pdf	Documents/1 TCC/Escrita/Versões/Ideias_Discussao_TCC.pdf
mv	Downloads/Normas Resumo Expandido - TCC ESEF UPE.pdf	Documents/1 TCC/Escrita/Versões/Normas Resumo Expandido - TCC ESEF UPE.pdf
mv	Downloads/Projeto_de_Mestrado.docx	Documents/1 TCC/Escrita/Versões/Projeto_de_Mestrado.docx
mv	Downloads/RESUMO EXPANDIDO 2026.2 - Gabriel Vitor Magalhães de Miranda. CRIATIVIDADE POR MEIO DO PASSE - A RELAÇÃO ENTRE A META DA TAREFA E O COMPORTAMENTO CRIATIVO DE ATLETAS DE FUTEBOL SUB-20 (Marcos Antônio Mattos dos Reis).pdf	Documents/1 TCC/Escrita/Versões/RESUMO EXPANDIDO 2026.2 - Gabriel Vitor Magalhães de Miranda. CRIATIVIDADE POR MEIO DO PASSE - A RELAÇÃO ENTRE A META DA TAREFA E O COMPORTAMENTO CRIATIVO DE ATLETAS DE FUTEBOL SUB-20 (Marcos Antônio Mattos dos Reis).pdf
mv	Downloads/ResumoExp.-TCC-Bruno.docx	Documents/1 TCC/Escrita/Versões/ResumoExp.-TCC-Bruno.docx
mv	Downloads/Resumo_Expandido_TCC_Gabriel_Miranda.docx	Documents/1 TCC/Escrita/Versões/Resumo_Expandido_TCC_Gabriel_Miranda.docx
mv	Downloads/Resumo_Expandido_TCC_Gabriel_Miranda.pdf	Documents/1 TCC/Escrita/Versões/Resumo_Expandido_TCC_Gabriel_Miranda.pdf
mv	Downloads/TCC 2 SLIDES.pdf	Documents/1 TCC/Escrita/Versões/TCC 2 SLIDES.pdf
mv	Downloads/TCC Gabriel Vitor Magalhães de Miranda - versão final.pdf	Documents/1 TCC/Escrita/Versões/TCC Gabriel Vitor Magalhães de Miranda - versão final.pdf
mv	Downloads/TCC Gabriel Vitor Magalhães de Miranda.docx	Documents/1 TCC/Escrita/Versões/TCC Gabriel Vitor Magalhães de Miranda.docx
mv	Downloads/TCC Gabriel Vitor Magalhães de Miranda.pdf	Documents/1 TCC/Escrita/Versões/TCC Gabriel Vitor Magalhães de Miranda.pdf
mv	Downloads/TCC Gabriel.pptx	Documents/1 TCC/Escrita/Versões/TCC Gabriel.pptx
mv	Downloads/TCC-Gabriel	Documents/1 TCC/Escrita/Versões/TCC-Gabriel
mv	Downloads/TCC_Gabriel_Miranda_ESEF (1).docx	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (1).docx
mv	Downloads/TCC_Gabriel_Miranda_ESEF (1).pdf	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (1).pdf
mv	Downloads/TCC_Gabriel_Miranda_ESEF (2).docx	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (2).docx
mv	Downloads/TCC_Gabriel_Miranda_ESEF (2).pdf	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (2).pdf
mv	Downloads/TCC_Gabriel_Miranda_ESEF (3) (1).pdf	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (3) (1).pdf
mv	Downloads/TCC_Gabriel_Miranda_ESEF (3) (2).pdf	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (3) (2).pdf
mv	Downloads/TCC_Gabriel_Miranda_ESEF (3).docx	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (3).docx
mv	Downloads/TCC_Gabriel_Miranda_ESEF (3).pdf	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (3).pdf
mv	Downloads/TCC_Gabriel_Miranda_ESEF (4).docx	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (4).docx
mv	Downloads/TCC_Gabriel_Miranda_ESEF (4).pdf	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF (4).pdf
mv	Downloads/TCC_Gabriel_Miranda_ESEF.docx	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF.docx
mv	Downloads/TCC_Gabriel_Miranda_ESEF.pdf	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF.pdf
mv	Downloads/Tomada de decisão criativa por meio do passe (1).pdf	Documents/1 TCC/Escrita/Versões/Tomada de decisão criativa por meio do passe (1).pdf
mv	Downloads/Tomada de decisão criativa por meio do passe (2).pdf	Documents/1 TCC/Escrita/Versões/Tomada de decisão criativa por meio do passe (2).pdf
mv	Downloads/Tomada de decisão criativa por meio do passe (3).pdf	Documents/1 TCC/Escrita/Versões/Tomada de decisão criativa por meio do passe (3).pdf
mv	Downloads/Tomada de decisão criativa por meio do passe( 11_11).pdf	Documents/1 TCC/Escrita/Versões/Tomada de decisão criativa por meio do passe( 11_11).pdf
mv	Downloads/Tomada de decisão criativa por meio do passe.pdf	Documents/1 TCC/Escrita/Versões/Tomada de decisão criativa por meio do passe.pdf
mv	Downloads/VERSÃO FINAL TCC 2026.2 - Gabriel Vitor Magalhães de Miranda. CRIATIVIDADE POR MEIO DO PASSE - A RELAÇÃO ENTRE A META DA TAREFA E O COMPORTAMENTO CRIATIVO DE ATLETAS DE FUTEBOL SUB-20 (Marcos Antônio Mattos dos Reis).pdf	Documents/1 TCC/Escrita/Versões/VERSÃO FINAL TCC 2026.2 - Gabriel Vitor Magalhães de Miranda. CRIATIVIDADE POR MEIO DO PASSE - A RELAÇÃO ENTRE A META DA TAREFA E O COMPORTAMENTO CRIATIVO DE ATLETAS DE FUTEBOL SUB-20 (Marcos Antônio Mattos dos Reis).pdf
mv	Downloads/_PROJETO DE PESQUISA GABRIEL.docx (1).pdf	Documents/1 TCC/Escrita/Versões/_PROJETO DE PESQUISA GABRIEL.docx (1).pdf
mv	Downloads/reenviotccparabancaexaminadora	Documents/1 TCC/Escrita/Versões/reenviotccparabancaexaminadora
mv	Desktop/TCC Gabriel Vitor Magalhães de Miranda (1).pdf	Documents/1 TCC/Escrita/Versões/TCC Gabriel Vitor Magalhães de Miranda (1).pdf
mv	Downloads/DECLARAÇÃO DE HORAS DE ESTÁGIO - GABRIEL VITOR MAGALHÃES.pdf	Documents/6 Faculdade/Estágio/DECLARAÇÃO DE HORAS DE ESTÁGIO - GABRIEL VITOR MAGALHÃES.pdf
mv	Downloads/DOC ESTAGIO.pdf	Documents/6 Faculdade/Estágio/DOC ESTAGIO.pdf
mv	Downloads/Declaracao GABRIEL  2024.doc	Documents/6 Faculdade/Estágio/Declaracao GABRIEL  2024.doc
mv	Downloads/Documento 4 - FICHA DE FREQUÊNCIA DE ESTÁGIO OBRIGATÓRIO.pdf	Documents/6 Faculdade/Estágio/Documento 4 - FICHA DE FREQUÊNCIA DE ESTÁGIO OBRIGATÓRIO.pdf
mv	Downloads/Documento 5 - FICHA DE AVALIAÇÃO DO SUPERVISOR DO ESTÁGIO OBRIGATÓRIO Atualizado.pdf	Documents/6 Faculdade/Estágio/Documento 5 - FICHA DE AVALIAÇÃO DO SUPERVISOR DO ESTÁGIO OBRIGATÓRIO Atualizado.pdf
mv	Downloads/Ficha_Frequencia_Estagio_IV_Gabriel_Vitor.pdf	Documents/6 Faculdade/Estágio/Ficha_Frequencia_Estagio_IV_Gabriel_Vitor.pdf
mv	Downloads/MODELO_RELATÓRIO DE ESTÁGIO.docx	Documents/6 Faculdade/Estágio/MODELO_RELATÓRIO DE ESTÁGIO.docx
mv	Downloads/Relatório Final Estágio IV Gabriel Vitor.pdf	Documents/6 Faculdade/Estágio/Relatório Final Estágio IV Gabriel Vitor.pdf
mv	Downloads/Relatorio_Final_Estagio_IV_Gabriel_Vitor_com_Anexos.pdf	Documents/6 Faculdade/Estágio/Relatorio_Final_Estagio_IV_Gabriel_Vitor_com_Anexos.pdf
mv	Downloads/Termo de Compromisso .pdf	Documents/6 Faculdade/Estágio/Termo de Compromisso .pdf
mv	Downloads/Assinatura cursiva elegante em preto (1).png	Documents/7 Pessoal/Assinatura cursiva elegante em preto (1).png
mv	Downloads/Assinatura cursiva elegante em preto.png	Documents/7 Pessoal/Assinatura cursiva elegante em preto.png
mv	Downloads/CERTIFICADO APROF JOGO.pdf	Documents/7 Pessoal/Certificados/CERTIFICADO APROF JOGO.pdf
mv	Downloads/CERTIFICADO NEURO.pdf	Documents/7 Pessoal/Certificados/CERTIFICADO NEURO.pdf
mv	Downloads/CERTIFICADO SEM UNIVERSITÁRIA.pdf	Documents/7 Pessoal/Certificados/CERTIFICADO SEM UNIVERSITÁRIA.pdf
mv	Downloads/Captura de Tela 2026-12-04 à(s) 10.38.55.png	Documents/7 Pessoal/Captura de Tela 2026-12-04 à(s) 10.38.55.png
mv	Downloads/Certificados Copa União de Futsal.pdf	Documents/7 Pessoal/Certificados/Certificados Copa União de Futsal.pdf
mv	Downloads/Gabriel Vitor Magalhães de Miranda.pdf	Documents/7 Pessoal/Gabriel Vitor Magalhães de Miranda.pdf
mv	Downloads/IMG_6507.PNG	Documents/7 Pessoal/IMG_6507.PNG
mv	Downloads/IMG_6588.PNG	Documents/7 Pessoal/IMG_6588.PNG
mv	Downloads/IMG_6944.heic	Documents/7 Pessoal/IMG_6944.heic
mv	Downloads/IMG_6970.HEIC	Documents/7 Pessoal/IMG_6970.HEIC
mv	Downloads/IMG_6971.HEIC	Documents/7 Pessoal/IMG_6971.HEIC
mv	Downloads/PHOTO-2026-08-29-21-50-48.jpg	Documents/7 Pessoal/PHOTO-2026-08-29-21-50-48.jpg
mv	Downloads/PHOTO-2026-10-26-19-37-21.jpg	Documents/7 Pessoal/PHOTO-2026-10-26-19-37-21.jpg
mv	Downloads/PHOTO-2026-11-28-19-10-35.jpg	Documents/7 Pessoal/PHOTO-2026-11-28-19-10-35.jpg
mv	Downloads/PHOTO-2026-12-01-11-37-10.jpg	Documents/7 Pessoal/PHOTO-2026-12-01-11-37-10.jpg
mv	Downloads/SEMANA UNIVERSITÁRIA 2.pdf	Documents/7 Pessoal/Certificados/SEMANA UNIVERSITÁRIA 2.pdf
mv	Downloads/SEMANA UNIVERSITÁRIA 3.pdf	Documents/7 Pessoal/Certificados/SEMANA UNIVERSITÁRIA 3.pdf
mv	Downloads/SEMANA UNIVERSITÁRIA 4.pdf	Documents/7 Pessoal/Certificados/SEMANA UNIVERSITÁRIA 4.pdf
mv	Downloads/certificado-16-06-2025_18-06-48.pdf	Documents/7 Pessoal/Certificados/certificado-16-06-2025_18-06-48.pdf
mv	Downloads/Devoradores de estrelas (Andy Weir) (Z-Library) (1).pdf	Para revisar antes de apagar/Downloads/Devoradores de estrelas (Andy Weir) (Z-Library) (1).pdf
mv	Downloads/Devoradores-de-estrelas-_Andy-Weir_-_Z-Library_-_1_.epub	Para revisar antes de apagar/Downloads/Devoradores-de-estrelas-_Andy-Weir_-_Z-Library_-_1_.epub
mv	Downloads/Harry Potter e a Pedra Filosofal -- Rowling J. K. -- ( WeLib.org ).epub	Para revisar antes de apagar/Downloads/Harry Potter e a Pedra Filosofal -- Rowling J. K. -- ( WeLib.org ).epub
mv	Downloads/Harry Potter e as Relíquias da Morte -- J.K. Rowling Traduzido do inglês por Lia Wyler -- ( WeLib.gl ).epub	Para revisar antes de apagar/Downloads/Harry Potter e as Relíquias da Morte -- J.K. Rowling Traduzido do inglês por Lia Wyler -- ( WeLib.gl ).epub
mv	Downloads/Neurociências- desvendando o sistema nervoso -- Mark F. Bear Barry W. Connors Michael A. Paradiso -- ( WeLib.org ).pdf	Documents/5 Estudos/Neurociência/Neurociências- desvendando o sistema nervoso -- Mark F. Bear Barry W. Connors Michael A. Paradiso -- ( WeLib.org ).pdf
mv	Downloads/Neurociências-desvendando-o-sistema-nervoso-Mark-F.-Bear-Barry-W.-Connors-Michael-A.epub	Documents/5 Estudos/Neurociência/Neurociências-desvendando-o-sistema-nervoso-Mark-F.-Bear-Barry-W.-Connors-Michael-A.epub
mv	Downloads/Os Dragões do Éden -- Carl Sagan -- ( WeLib.gl ).epub	Para revisar antes de apagar/Downloads/Os Dragões do Éden -- Carl Sagan -- ( WeLib.gl ).epub
mv	Downloads/Por que nós dormimos- A nova ciência do sono e do sonho -- Matthew Walker -- ( WeLib.org ).epub	Para revisar antes de apagar/Downloads/Por que nós dormimos- A nova ciência do sono e do sonho -- Matthew Walker -- ( WeLib.org ).epub
mv	Downloads/devoradores-de-estrelas-andy-weir.epub	Para revisar antes de apagar/Downloads/devoradores-de-estrelas-andy-weir.epub
mv	Downloads/12 - Zahno e van der Kamp (2022) - Tradução completa (estudo).pdf	Documents/5 Estudos/A classificar/12 - Zahno e van der Kamp (2022) - Tradução completa (estudo).pdf
mv	Downloads/13 - Santos et al. (2016) - Tradução completa (estudo).pdf	Documents/5 Estudos/A classificar/13 - Santos et al. (2016) - Tradução completa (estudo).pdf
mv	Downloads/14 - Araújo, Davids e Hristovski (2006) - Resumo guiado (estudo).pdf	Documents/5 Estudos/A classificar/14 - Araújo, Davids e Hristovski (2006) - Resumo guiado (estudo).pdf
mv	Downloads/176554930548.pdf	Documents/5 Estudos/A classificar/176554930548.pdf
mv	Downloads/179400979780.pdf	Documents/5 Estudos/A classificar/179400979780.pdf
mv	Downloads/59274.pdf	Documents/5 Estudos/A classificar/59274.pdf
mv	Downloads/59287.pdf	Documents/5 Estudos/A classificar/59287.pdf
mv	Downloads/59298.pdf	Documents/5 Estudos/A classificar/59298.pdf
mv	Downloads/59310.pdf	Documents/5 Estudos/A classificar/59310.pdf
mv	Downloads/6b107fd182380.pdf	Documents/5 Estudos/A classificar/6b107fd182380.pdf
mv	Downloads/Adriano-graf.xlsx	Documents/5 Estudos/A classificar/Adriano-graf.xlsx
mv	Downloads/Araújo et al. (2025) – página 1.pdf	Documents/5 Estudos/A classificar/Araújo et al. (2025) – página 1.pdf
mv	Downloads/BS_Art_50094-10.pdf	Documents/5 Estudos/A classificar/BS_Art_50094-10.pdf
mv	Downloads/Carlos Eduardo · Botafogo FSA.pdf	Documents/5 Estudos/A classificar/Carlos Eduardo · Botafogo FSA.pdf
mv	Downloads/Currículo Abrahão 2.pdf	Documents/5 Estudos/A classificar/Currículo Abrahão 2.pdf
mv	Downloads/Currículo Gabriel Vitor.pdf	Documents/5 Estudos/A classificar/Currículo Gabriel Vitor.pdf
mv	Downloads/DAVIDS  2025.pdf	Documents/5 Estudos/A classificar/DAVIDS  2025.pdf
mv	Downloads/Davids-HowManipulatingTaskConstraintsInSmall-Sided(AM).pdf	Documents/5 Estudos/A classificar/Davids-HowManipulatingTaskConstraintsInSmall-Sided(AM).pdf
mv	Downloads/Decision_making_in_sports__Influence_of_complexity_on_implicit_and_explicit_learning.PDF	Documents/5 Estudos/A classificar/Decision_making_in_sports__Influence_of_complexity_on_implicit_and_explicit_learning.PDF
mv	Downloads/Dissertação - Pedro Henrique.pdf	Documents/5 Estudos/A classificar/Dissertação - Pedro Henrique.pdf
mv	Downloads/EcologicalDynamics (1).pdf	Documents/5 Estudos/A classificar/EcologicalDynamics (1).pdf
mv	Downloads/EcologicalDynamics.pdf	Documents/5 Estudos/A classificar/EcologicalDynamics.pdf
mv	Downloads/Estrutura futebol - SCFC.pdf	Documents/5 Estudos/A classificar/Estrutura futebol - SCFC.pdf
mv	Downloads/MODALIDADE FUTSAL.pdf	Documents/5 Estudos/A classificar/MODALIDADE FUTSAL.pdf
mv	Downloads/Ometto et al. (2018) - Constrangimentos da tarefa em jogos reduzidos e condicionados no futebol - Revisao sistematica (PT-BR).pdf	Documents/5 Estudos/A classificar/Ometto et al. (2018) - Constrangimentos da tarefa em jogos reduzidos e condicionados no futebol - Revisao sistematica (PT-BR).pdf
mv	Downloads/PROGRAMAÇÃO SEMANA 11.pdf	Documents/5 Estudos/A classificar/PROGRAMAÇÃO SEMANA 11.pdf
mv	Downloads/RESUMO DAVIDS 2025 ILUSTRADO.pdf	Documents/5 Estudos/A classificar/RESUMO DAVIDS 2025 ILUSTRADO.pdf
mv	Downloads/RESUMO MEMMERT (2010) ILUSTRADO.pdf	Documents/5 Estudos/A classificar/RESUMO MEMMERT (2010) ILUSTRADO.pdf
mv	Downloads/Relatório de treinador - Thiago Carpini.pdf	Documents/5 Estudos/A classificar/Relatório de treinador - Thiago Carpini.pdf
mv	Downloads/Tomada de decisão criativa por meio do passe ( 11:11)pdf.pdf	Documents/5 Estudos/A classificar/Tomada de decisão criativa por meio do passe ( 11:11)pdf.pdf
mv	Downloads/Zé Hugo 99' (EXT) - Relatório Interno - NIM BFSA.pdf	Documents/5 Estudos/A classificar/Zé Hugo 99' (EXT) - Relatório Interno - NIM BFSA.pdf
mv	Downloads/artigo indicação prof.pdf	Documents/5 Estudos/A classificar/artigo indicação prof.pdf
mv	Downloads/asman,+AR+8649755+e019001+-+template+OJS3 (1).pdf	Documents/5 Estudos/A classificar/asman,+AR+8649755+e019001+-+template+OJS3 (1).pdf
mv	Downloads/asman,+AR+8649755+e019001+-+template+OJS3.pdf	Documents/5 Estudos/A classificar/asman,+AR+8649755+e019001+-+template+OJS3.pdf
mv	Downloads/bolas paradas.pdf	Documents/5 Estudos/A classificar/bolas paradas.pdf
mv	Downloads/fpsyg-07-01282.pdf	Documents/5 Estudos/A classificar/fpsyg-07-01282.pdf
mv	Downloads/fpsyg-13-959599.pdf	Documents/5 Estudos/A classificar/fpsyg-13-959599.pdf
mv	Downloads/Colorful Modern Project Mind Map.png	Documents/5 Estudos/A classificar/Colorful Modern Project Mind Map.png
mv	Downloads/Mapa mental escola ecologia meio ambiente moderno verde	Documents/5 Estudos/A classificar/Mapa mental escola ecologia meio ambiente moderno verde
mv	Downloads/ilovepdf_extracted-pages	Para revisar antes de apagar/Downloads/ilovepdf_extracted-pages
mv	Downloads/Colorful Modern Project Mind Map.png.zip	Para revisar antes de apagar/Downloads/Colorful Modern Project Mind Map.png.zip
mv	Downloads/DESFAZER_artigos_2026-10-12_19-31-44.sh	Para revisar antes de apagar/Downloads/DESFAZER_artigos_2026-10-12_19-31-44.sh
mv	Downloads/DESFAZER_documentos_2026-10-12_20-57-44.sh	Para revisar antes de apagar/Downloads/DESFAZER_documentos_2026-10-12_20-57-44.sh
mv	Downloads/DESFAZER_nomes_artigos_2026-10-14_10-44-35.sh	Para revisar antes de apagar/Downloads/DESFAZER_nomes_artigos_2026-10-14_10-44-35.sh
mv	Downloads/DESFAZER_organizacao_2026-10-12_11-41-43.sh	Para revisar antes de apagar/Downloads/DESFAZER_organizacao_2026-10-12_11-41-43.sh
mv	Downloads/DESFAZER_organizacao_2026-10-12_12-11-45.sh	Para revisar antes de apagar/Downloads/DESFAZER_organizacao_2026-10-12_12-11-45.sh
mv	Downloads/DESFAZER_organizacao_2026-10-12_12-41-23.sh	Para revisar antes de apagar/Downloads/DESFAZER_organizacao_2026-10-12_12-41-23.sh
mv	Downloads/Duplicados (pode apagar)	Para revisar antes de apagar/Downloads/Duplicados (pode apagar)
mv	Downloads/Grammarly.o1.c94yCaa2cpglb8utmugh0102.loc-pt-BR.dmg	Para revisar antes de apagar/Downloads/Grammarly.o1.c94yCaa2cpglb8utmugh0102.loc-pt-BR.dmg
mv	Downloads/Mapa mental escola ecologia meio ambiente moderno verde.zip	Para revisar antes de apagar/Downloads/Mapa mental escola ecologia meio ambiente moderno verde.zip
mv	Downloads/Não confirmado 199051.crdownload	Para revisar antes de apagar/Downloads/Não confirmado 199051.crdownload
mv	Downloads/PLANO_artigos_2026-10-12_19-11-29.txt	Para revisar antes de apagar/Downloads/PLANO_artigos_2026-10-12_19-11-29.txt
mv	Downloads/PLANO_artigos_2026-10-12_19-31-44.txt	Para revisar antes de apagar/Downloads/PLANO_artigos_2026-10-12_19-31-44.txt
mv	Downloads/PLANO_documentos_2026-10-12_20-57-44.txt	Para revisar antes de apagar/Downloads/PLANO_documentos_2026-10-12_20-57-44.txt
mv	Downloads/PLANO_nomes_artigos_2026-10-14_10-44-35.txt	Para revisar antes de apagar/Downloads/PLANO_nomes_artigos_2026-10-14_10-44-35.txt
mv	Downloads/PLANO_organizacao_2026-10-12_11-19-44.txt	Para revisar antes de apagar/Downloads/PLANO_organizacao_2026-10-12_11-19-44.txt
mv	Downloads/PLANO_organizacao_2026-10-12_11-41-43.txt	Para revisar antes de apagar/Downloads/PLANO_organizacao_2026-10-12_11-41-43.txt
mv	Downloads/PLANO_organizacao_2026-10-12_11-52-40.txt	Para revisar antes de apagar/Downloads/PLANO_organizacao_2026-10-12_11-52-40.txt
mv	Downloads/PLANO_organizacao_2026-10-12_12-02-56.txt	Para revisar antes de apagar/Downloads/PLANO_organizacao_2026-10-12_12-02-56.txt
mv	Downloads/PLANO_organizacao_2026-10-12_12-11-45.txt	Para revisar antes de apagar/Downloads/PLANO_organizacao_2026-10-12_12-11-45.txt
mv	Downloads/PLANO_organizacao_2026-10-12_12-37-31.txt	Para revisar antes de apagar/Downloads/PLANO_organizacao_2026-10-12_12-37-31.txt
mv	Downloads/PLANO_organizacao_2026-10-12_12-41-23.txt	Para revisar antes de apagar/Downloads/PLANO_organizacao_2026-10-12_12-41-23.txt
mv	Downloads/Pasta_01_Rondos_Forca.zip	Para revisar antes de apagar/Downloads/Pasta_01_Rondos_Forca.zip
mv	Downloads/Pasta_02_Transicoes.zip	Para revisar antes de apagar/Downloads/Pasta_02_Transicoes.zip
mv	Downloads/Pasta_03_Organizacao.zip	Para revisar antes de apagar/Downloads/Pasta_03_Organizacao.zip
mv	Downloads/Slide deck sobre princípios (1).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (1).zip
mv	Downloads/Slide deck sobre princípios (10).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (10).zip
mv	Downloads/Slide deck sobre princípios (11).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (11).zip
mv	Downloads/Slide deck sobre princípios (12).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (12).zip
mv	Downloads/Slide deck sobre princípios (13).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (13).zip
mv	Downloads/Slide deck sobre princípios (14).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (14).zip
mv	Downloads/Slide deck sobre princípios (15).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (15).zip
mv	Downloads/Slide deck sobre princípios (16).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (16).zip
mv	Downloads/Slide deck sobre princípios (17).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (17).zip
mv	Downloads/Slide deck sobre princípios (18).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (18).zip
mv	Downloads/Slide deck sobre princípios (19).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (19).zip
mv	Downloads/Slide deck sobre princípios (2).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (2).zip
mv	Downloads/Slide deck sobre princípios (20).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (20).zip
mv	Downloads/Slide deck sobre princípios (3).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (3).zip
mv	Downloads/Slide deck sobre princípios (4).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (4).zip
mv	Downloads/Slide deck sobre princípios (5).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (5).zip
mv	Downloads/Slide deck sobre princípios (6).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (6).zip
mv	Downloads/Slide deck sobre princípios (7).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (7).zip
mv	Downloads/Slide deck sobre princípios (8).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (8).zip
mv	Downloads/Slide deck sobre princípios (9).zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios (9).zip
mv	Downloads/Slide deck sobre princípios.zip	Para revisar antes de apagar/Downloads/Slide deck sobre princípios.zip
mv	Downloads/TCC-Gabriel-kit-Claude-Code.zip	Para revisar antes de apagar/Downloads/TCC-Gabriel-kit-Claude-Code.zip
mv	Downloads/diagnostico_espaco.sh	Para revisar antes de apagar/Downloads/diagnostico_espaco.sh
mv	Downloads/extrair_artigos.sh	Para revisar antes de apagar/Downloads/extrair_artigos.sh
mv	Downloads/listar_para_limpeza.sh	Para revisar antes de apagar/Downloads/listar_para_limpeza.sh
mv	Downloads/organizar_e_renomear.sh	Para revisar antes de apagar/Downloads/organizar_e_renomear.sh
mv	Downloads/reenviotccparabancaexaminadora.zip	Para revisar antes de apagar/Downloads/reenviotccparabancaexaminadora.zip
mv	Downloads/renomear_artigos.sh	Para revisar antes de apagar/Downloads/renomear_artigos.sh
mv	Downloads/renomear_artigos_pt.sh	Para revisar antes de apagar/Downloads/renomear_artigos_pt.sh
mv	Downloads/reorganizar_documentos.sh	Para revisar antes de apagar/Downloads/reorganizar_documentos.sh
mv	Downloads/testclaude-claude-vibrant-archimedes-2l7l6r (1).zip	Para revisar antes de apagar/Downloads/testclaude-claude-vibrant-archimedes-2l7l6r (1).zip
mv	Downloads/testclaude-claude-vibrant-archimedes-2l7l6r (2).zip	Para revisar antes de apagar/Downloads/testclaude-claude-vibrant-archimedes-2l7l6r (2).zip
mv	Downloads/testclaude-claude-vibrant-archimedes-2l7l6r 2	Para revisar antes de apagar/Downloads/testclaude-claude-vibrant-archimedes-2l7l6r 2
mv	Downloads/testclaude-claude-vibrant-archimedes-2l7l6r.zip	Para revisar antes de apagar/Downloads/testclaude-claude-vibrant-archimedes-2l7l6r.zip
mv	Downloads/testclaude-claude-vibrant-archimedes-2l7l6r	Para revisar antes de apagar/Downloads/testclaude-claude-vibrant-archimedes-2l7l6r
mv	Downloads/~$C_Gabriel_Miranda_ESEF.docx	Para revisar antes de apagar/Downloads/~$C_Gabriel_Miranda_ESEF.docx
mv	Downloads/~$delo plano de atividades  2025.1.docx	Para revisar antes de apagar/Downloads/~$delo plano de atividades  2025.1.docx
mv	Documents/9 Arquivo/Tubarões/Adversários/Retrô/Tub x Retrô SUB 13.zip	Para revisar antes de apagar/Tubarões (jogos inteiros)/Adversários/Retrô/Tub x Retrô SUB 13.zip
mv	Documents/9 Arquivo/Tubarões/Cortes de Vídeo/IMG 4690 3.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Cortes de Vídeo/IMG 4690 3.mov
mv	Documents/9 Arquivo/Tubarões/Cortes de Vídeo/IMG 4829.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Cortes de Vídeo/IMG 4829.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/1 TEMPO TUBAROES X RETRO SUB13 COPA PERN.mp4	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/1 TEMPO TUBAROES X RETRO SUB13 COPA PERN.mp4
mv	Documents/9 Arquivo/Tubarões/Jogos/1 tempo 1.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/1 tempo 1.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/1 tempo 2.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/1 tempo 2.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/1 tempo 3.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/1 tempo 3.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/1 tempo.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/1 tempo.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/2 TEMPO SUB 1.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/2 TEMPO SUB 1.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/2 TEMPO.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/2 TEMPO.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/COPA PERNAMBUCANA SUB 15 MAITA FC X TUBA.mp4	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/COPA PERNAMBUCANA SUB 15 MAITA FC X TUBA.mp4
mv	Documents/9 Arquivo/Tubarões/Jogos/SEGUNDO TEMPO 1.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/SEGUNDO TEMPO 1.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/Sport x Tubarões sub 13.mp4	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/Sport x Tubarões sub 13.mp4
mv	Documents/9 Arquivo/Tubarões/Jogos/TUBARÕES X BARÃO U-16.mp4	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/TUBARÕES X BARÃO U-16.mp4
mv	Documents/9 Arquivo/Tubarões/Jogos/TUBARÕES X CT BARAO.mp4	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/TUBARÕES X CT BARAO.mp4
mv	Documents/9 Arquivo/Tubarões/Jogos/TUBARÕES X CT LÚCIO SUB 14 2 TEMPO.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/TUBARÕES X CT LÚCIO SUB 14 2 TEMPO.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/segundo tempo 2.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/segundo tempo 2.mov
mv	Documents/9 Arquivo/Tubarões/Jogos/segundo tempo.mov	Para revisar antes de apagar/Tubarões (jogos inteiros)/Jogos/segundo tempo.mov
rmdir	Documents/9 Arquivo/Tubarões/Jogos	
__LISTA__
