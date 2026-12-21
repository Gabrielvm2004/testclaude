#!/bin/bash
# Organiza a pasta Downloads do iCloud Drive, conforme o que você marcou na
# página "Organizar iCloud Downloads":
#   - o que você marcou: vai para a pasta certa em Documentos
#   - o que desmarcou: vai para ~/Para revisar antes de apagar/iCloud Downloads
# Atenção: o que sai do iCloud Drive deixa de aparecer no iPhone (app Arquivos)
# e passa a ficar só no Mac (e depois no M1).
#
# - Arquivos que estão "só na nuvem" são baixados antes de mover.
# - Mostra o plano antes (abre no TextEdit) e só aplica se você confirmar.
# - Nunca apaga arquivos nem sobrescreve (se o destino já existir, ganha " (2)").
# - Cria um script para DESFAZER tudo.
#
# Como usar (no Terminal):  bash ~/Downloads/organizar_icloud_downloads.sh
# VERSAO 1

case "${LC_ALL:-${LC_CTYPE:-$LANG}}" in *UTF-8*|*utf8*) ;; *) export LC_ALL=en_US.UTF-8 ;; esac

DATA="$(date +%Y-%m-%d_%H-%M-%S)"
PLANO="$HOME/Downloads/PLANO_icloud_$DATA.txt"
DESFAZER="$HOME/Downloads/DESFAZER_icloud_$DATA.sh"
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT

livre() {   # caminho -> caminho que ainda não existe
  local p="$1" k=2 base ext
  [ -e "$p" ] || { echo "$p"; return; }
  if [ -d "$p" ] || [[ "${p##*/}" != *.* ]]; then base="$p"; ext=""; else base="${p%.*}"; ext=".${p##*.}"; fi
  while [ -e "$base ($k)$ext" ]; do k=$((k + 1)); done
  echo "$base ($k)$ext"
}

ph() { local p="$1"; echo "${p%/*}/.${p##*/}.icloud"; }   # nome do arquivo "só na nuvem"
existe() { [ -e "$1" ] || [ -e "$(ph "$1")" ]; }
na_nuvem() {   # 0 se o item (ou algo dentro da pasta) ainda não foi baixado
  [ ! -e "$1" ] && [ -e "$(ph "$1")" ] && return 0
  [ -d "$1" ] && [ -n "$(find "$1" -name '.*.icloud' -print -quit 2>/dev/null)" ] && return 0
  return 1
}

sed -n "/^: <<'__LISTA__'$/,/^__LISTA__$/p" "$0" | sed '1d;$d' > "$TMPD/lista"

OP=(); SRC=(); DST=(); faltando=0
while IFS=$'\t' read -r op src dst; do
  [ -z "$op" ] && continue
  OP+=("$op"); SRC+=("$src"); DST+=("$dst")
  if [ "$op" = mv ] && ! existe "$HOME/$src"; then faltando=$((faltando + 1)); echo "$src" >> "$TMPD/faltando"; fi
done < "$TMPD/lista"

# ---------- Plano ----------
{
  echo "PLANO — ORGANIZAR iCLOUD DOWNLOADS — $DATA"
  echo "Nada foi mudado ainda. Volte ao Terminal para confirmar."
  echo "Formato:  item   <-   de onde vem      (agrupado pela pasta nova)"
  echo
  i=0
  while [ $i -lt ${#OP[@]} ]; do
    if [ "${OP[$i]}" = mv ] && existe "$HOME/${SRC[$i]}"; then
      d="${DST[$i]%/*}"; d="${d#Documents/}"
      o="iCloud Downloads"
      printf '%s\t   %s   <-   %s\n' "$d" "${DST[$i]##*/}" "$o"
    fi
    i=$((i + 1))
  done | sort -t$'\t' -k1,1 -s | awk -F'\t' '$1!=g{g=$1; print "\n=== " g " ==="} {print $2}'
  if [ $faltando -gt 0 ]; then echo; echo "=== NÃO ENCONTRADOS (serão ignorados) ==="; cat "$TMPD/faltando"; fi
} > "$PLANO"

echo
echo "Itens a mover: $(( $(grep -c '<-' "$PLANO") - 1 ))"
[ $faltando -gt 0 ] && echo "Não encontrados (serão ignorados): $faltando"
echo "Por pasta nova (resumo):"
grep '^=== ' "$PLANO" | grep -v 'NÃO ENCONTRADOS' | sed 's/^=== //; s/ ===$//' | awk -F/ '{print $1}' | sort | uniq -c
echo "Pelas suas marcações: 79 vão para Documentos | 42 vão para revisão"
echo "Lembrete: o que sai do iCloud Drive deixa de aparecer no iPhone."
echo
echo "O plano completo está em: $PLANO"
open -e "$PLANO" 2>/dev/null
printf "Aplicar? (s = sim / n = não) "
read -r ok
if [ "$ok" != "s" ] && [ "$ok" != "S" ]; then echo "Cancelado. Nada foi alterado."; exit 0; fi

# ---------- Baixa o que está só na nuvem ----------
BAIXAR=(); i=0
while [ $i -lt ${#OP[@]} ]; do
  na_nuvem "$HOME/${SRC[$i]}" && BAIXAR+=("$HOME/${SRC[$i]}")
  i=$((i + 1))
done
if [ ${#BAIXAR[@]} -gt 0 ]; then
  echo "Baixando ${#BAIXAR[@]} item(ns) que estão só na nuvem (pode levar alguns minutos)..."
  for p in "${BAIXAR[@]}"; do brctl download "$p" >/dev/null 2>&1 || brctl download "$(ph "$p")" >/dev/null 2>&1; done
  t=0
  while [ $t -lt 300 ]; do
    falta=0; for p in "${BAIXAR[@]}"; do na_nuvem "$p" && falta=$((falta + 1)); done
    [ $falta -eq 0 ] && break
    sleep 5; t=$((t + 5))
  done
  [ $falta -gt 0 ] && echo "Atenção: $falta item(ns) não terminaram de baixar e vão ficar no iCloud (rode de novo depois)."
fi

# ---------- Aplica (o desfazer volta na ordem inversa) ----------
PASSOS="$TMPD/passos"; : > "$PASSOS"
gerar_desfazer() {
  { echo "#!/bin/bash"; echo "# Desfaz a organização do iCloud Downloads feita em $DATA"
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
  if na_nuvem "$src"; then echo "Ficou no iCloud (não baixou): ${src##*/}"; continue; fi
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
echo "O que saiu está em: ~/Para revisar antes de apagar/iCloud Downloads  (olhe com calma)"
open "$HOME/Para revisar antes de apagar/iCloud Downloads" 2>/dev/null
exit 0

: <<'__LISTA__'
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/CENTRAL PRÉ 1.pdf	Documents/2 América-PE/Profissional/Adversários/Central/CENTRAL PRÉ 1.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/PRÉ IBIS 1 (1).pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1 (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/PRÉ IBIS 1.pdf	Documents/2 América-PE/Profissional/Adversários/Ibis/PRÉ IBIS 1.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/PETROLINA PRÉ 1.mp4	Documents/2 América-PE/Profissional/Adversários/Petrolina/PETROLINA PRÉ 1.mp4
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/América x Serrano PRÉ  (1).pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/América x Serrano PRÉ  (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/América x Serrano PRÉ .pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/América x Serrano PRÉ .pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/América x Serrano PRÉ 1.pdf	Documents/2 América-PE/Profissional/Adversários/Serrano/América x Serrano PRÉ 1.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/América x Sete de setembro.pdf	Documents/2 América-PE/Profissional/Adversários/Sete de Setembro/América x Sete de setembro.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Relatório dados América x Treze.pdf	Documents/2 América-PE/Profissional/Adversários/Treze/Relatório dados América x Treze.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/VERA CRUZ PRÉ.pdf	Documents/2 América-PE/Profissional/Adversários/Vera Cruz/VERA CRUZ PRÉ.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Cópia de Cópia de Análise adversário (1).pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Cópia de Cópia de Análise adversário (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Cópia de Cópia de Análise adversário (3).pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Cópia de Cópia de Análise adversário (3).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Cópia de Cópia de Análise adversário (4).pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Cópia de Cópia de Análise adversário (4).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Elenco Profissional- América FC.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Elenco Profissional- América FC.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Pasta_01_Rondos_Forca.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_01_Rondos_Forca.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Pasta_02_Transicoes.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_02_Transicoes.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Pasta_03_Organizacao.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_03_Organizacao.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Pasta_04_Passe_Finalizacao.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Pasta_04_Passe_Finalizacao.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Plano_de_Treino_08_10.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Plano_de_Treino_08_10.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Programacao_Semanal.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Programacao_Semanal.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/PROGRAMAÇÃO SEMANA 11.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/PROGRAMAÇÃO SEMANA 11.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Relatório dados Amistoso.pdf	Documents/2 América-PE/Profissional/Relatórios e Treinos/Relatório dados Amistoso.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Anexo_II_TCC_Gabriel_Miranda.pdf	Documents/1 TCC/Documentos/Anexo_II_TCC_Gabriel_Miranda.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Copia_de_Termo_de_Aceite_de_Orientacao_Voluntaria_-_TCC_2_assinado (1) (1).docx	Documents/1 TCC/Documentos/Copia_de_Termo_de_Aceite_de_Orientacao_Voluntaria_-_TCC_2_assinado (1) (1).docx
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/resolução TCC ESEF  2014.pdf	Documents/1 TCC/Documentos/resolução TCC ESEF  2014.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Resumo_Expandido_TCC_Gabriel_Miranda.pdf	Documents/1 TCC/Documentos/Resumo_Expandido_TCC_Gabriel_Miranda.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/TCC Gabriel Vitor Magalhães de Miranda - versão final.pdf	Documents/1 TCC/Escrita/Versões/TCC Gabriel Vitor Magalhães de Miranda - versão final.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/TCC_Gabriel_Miranda_ESEF.docx	Documents/1 TCC/Escrita/Versões/TCC_Gabriel_Miranda_ESEF.docx
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Criatividade por meio do passe (1).pdf	Para revisar antes de apagar/iCloud Downloads/Criatividade por meio do passe (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Criatividade por meio do passe (2).pdf	Documents/1 TCC/Referências/Criatividade por meio do passe (2).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/SINERGIAS GRUPAIS.pdf	Documents/1 TCC/Referências/SINERGIAS GRUPAIS.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Estágio Gabriel Vitor_251201_215027.pdf	Documents/6 Faculdade/Estágio/Estágio Gabriel Vitor_251201_215027.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Gabriel_Vitor_251201_215027_RELATÃ_RIO assinado.pdf	Documents/6 Faculdade/Estágio/Gabriel_Vitor_251201_215027_RELATÃ_RIO assinado.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Gabriel_Vitor_Relatorio_de_estagio_assinado.pdf	Documents/6 Faculdade/Estágio/Gabriel_Vitor_Relatorio_de_estagio_assinado.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Modelo-Docx-Relatório-de-Estágio-não-obrigatorio.docx	Documents/6 Faculdade/Estágio/Modelo-Docx-Relatório-de-Estágio-não-obrigatorio.docx
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/TA - GABRIEL VITOR MAGALHÃES DE MIRANDA - UC - ASSOCIAÇÃO ATLÉTICA BANCO DO BRASIL pdf 2	Para revisar antes de apagar/iCloud Downloads/TA - GABRIEL VITOR MAGALHÃES DE MIRANDA - UC - ASSOCIAÇÃO ATLÉTICA BANCO DO BRASIL pdf 2
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/TA - GABRIEL VITOR MAGALHÃES DE MIRANDA - UC - ASSOCIAÇÃO ATLÉTICA BANCO DO BRASIL pdf 3	Documents/9 Arquivo/AABB/TA - GABRIEL VITOR MAGALHÃES DE MIRANDA - UC - ASSOCIAÇÃO ATLÉTICA BANCO DO BRASIL pdf 3
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/TA - GABRIEL VITOR MAGALHÃES DE MIRANDA - UC - ASSOCIAÇÃO ATLÉTICA BANCO DO BRASIL pdf	Para revisar antes de apagar/iCloud Downloads/TA - GABRIEL VITOR MAGALHÃES DE MIRANDA - UC - ASSOCIAÇÃO ATLÉTICA BANCO DO BRASIL pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/TCE - GABRIEL VITOR MAGALHAES DE MIRANDA - UC - ASSOCIACAO ATLETICA BANCO DO BRASIL  pdf	Documents/9 Arquivo/AABB/TCE - GABRIEL VITOR MAGALHAES DE MIRANDA - UC - ASSOCIACAO ATLETICA BANCO DO BRASIL  pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Currículo Abrahão 2.pdf	Documents/7 Pessoal/Currículos/Currículo Abrahão 2.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Currículo Abrahão.pdf	Para revisar antes de apagar/iCloud Downloads/Currículo Abrahão.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Currículo Gabriel Vitor.pdf	Documents/7 Pessoal/Currículos/Currículo Gabriel Vitor.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Currículo para colega.pdf	Para revisar antes de apagar/iCloud Downloads/Currículo para colega.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Gabriel Vitor  Currículo 4 (1).pdf	Documents/7 Pessoal/Currículos/Gabriel Vitor  Currículo 4 (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Gabriel Vitor  Currículo.pdf	Documents/7 Pessoal/Currículos/Gabriel Vitor  Currículo.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Apresentação Slides Corporativo Minimalista Azul.pdf	Para revisar antes de apagar/iCloud Downloads/Apresentação Slides Corporativo Minimalista Azul.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Cartões – Turno Forró.pdf	Para revisar antes de apagar/iCloud Downloads/Cartões – Turno Forró.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/D E C L A R A Ç Ã O.pdf	Para revisar antes de apagar/iCloud Downloads/D E C L A R A Ç Ã O.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/D_E_C_L_A_R_A_C_A_O_assinado.pdf	Para revisar antes de apagar/iCloud Downloads/D_E_C_L_A_R_A_C_A_O_assinado.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/IDENTIDADE .pdf	Documents/7 Pessoal/Documentos/IDENTIDADE .pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Planejamento Financeiro W1.xlsx	Documents/7 Pessoal/Documentos/Planejamento Financeiro W1.xlsx
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/QUESTIONÁRIO DE PRONTIDÃO PARA ATIVIDADE FÍSICA (PAR-Q).pdf	Para revisar antes de apagar/iCloud Downloads/QUESTIONÁRIO DE PRONTIDÃO PARA ATIVIDADE FÍSICA (PAR-Q).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/termo de responsabilidade (saude) 2.pdf	Para revisar antes de apagar/iCloud Downloads/termo de responsabilidade (saude) 2.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/termo de responsabilidade (saude).pdf	Para revisar antes de apagar/iCloud Downloads/termo de responsabilidade (saude).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/termo de responsabilidade (saude).pdf_20250330_102214_0000.pdf	Para revisar antes de apagar/iCloud Downloads/termo de responsabilidade (saude).pdf_20250330_102214_0000.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/TERMO DE RESPONSABILIDADE – TAÇA SESC DE FUTSAL.pdf	Para revisar antes de apagar/iCloud Downloads/TERMO DE RESPONSABILIDADE – TAÇA SESC DE FUTSAL.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Treinão corridinha safadinha .docx	Para revisar antes de apagar/iCloud Downloads/Treinão corridinha safadinha .docx
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Treinão corridinha safadinha .pdf	Documents/7 Pessoal/Documentos/Treinão corridinha safadinha .pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/0410.png	Para revisar antes de apagar/iCloud Downloads/0410.png
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521438.jpg	Para revisar antes de apagar/iCloud Downloads/128521438.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521456.jpg	Para revisar antes de apagar/iCloud Downloads/128521456.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521470.jpg	Para revisar antes de apagar/iCloud Downloads/128521470.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521478.jpg	Para revisar antes de apagar/iCloud Downloads/128521478.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521555.jpg	Para revisar antes de apagar/iCloud Downloads/128521555.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521616.jpg	Para revisar antes de apagar/iCloud Downloads/128521616.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521625.jpg	Para revisar antes de apagar/iCloud Downloads/128521625.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521705.jpg	Para revisar antes de apagar/iCloud Downloads/128521705.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521725.jpg	Para revisar antes de apagar/iCloud Downloads/128521725.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521738 2.jpg	Para revisar antes de apagar/iCloud Downloads/128521738 2.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/128521738.jpg	Para revisar antes de apagar/iCloud Downloads/128521738.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/bk.copanordestinhodia04-301.jpg	Para revisar antes de apagar/iCloud Downloads/bk.copanordestinhodia04-301.jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Foto 23-05-2026, 09 35 10 (1).jpg	Para revisar antes de apagar/iCloud Downloads/Foto 23-05-2026, 09 35 10 (1).jpg
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/IMG_2490.png	Para revisar antes de apagar/iCloud Downloads/IMG_2490.png
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/LID24TRE20007.JPG	Documents/7 Pessoal/Fotos e imagens/LID24TRE20007.JPG
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/LID24TRE22035.JPG	Documents/7 Pessoal/Fotos e imagens/LID24TRE22035.JPG
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/LID24TRE22053.JPG	Documents/7 Pessoal/Fotos e imagens/LID24TRE22053.JPG
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/LID24TRE22174.JPG	Documents/7 Pessoal/Fotos e imagens/LID24TRE22174.JPG
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/LID24TRE22243.JPG	Documents/7 Pessoal/Fotos e imagens/LID24TRE22243.JPG
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/LID24TRE22499.JPG	Documents/7 Pessoal/Fotos e imagens/LID24TRE22499.JPG
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Logo safadinha .pdf	Documents/7 Pessoal/Fotos e imagens/Logo safadinha .pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/wetransfer_lances-biel_2024-10-27_0440	Documents/7 Pessoal/Lances (vídeos)/wetransfer_lances-biel_2024-10-27_0440
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/01Dissertacao-CaiquedeNovaesAndrade-2023-Completo.pdf	Documents/5 Estudos/A classificar/01Dissertacao-CaiquedeNovaesAndrade-2023-Completo.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/2019Bettegaetal_Formartreinadoresejogadoresnascategoriasdebase.pdf	Documents/5 Estudos/A classificar/2019Bettegaetal_Formartreinadoresejogadoresnascategoriasdebase.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/2020_Clemente_Castillo_Arcos.pdf	Documents/5 Estudos/A classificar/2020_Clemente_Castillo_Arcos.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/2020Machadoetal_TacticalBehaviourofYouthSoccerPlayers-DifferencesDependingonTaskConstraintModificationAgeandSkillLevel (1).pdf	Documents/5 Estudos/A classificar/2020Machadoetal_TacticalBehaviourofYouthSoccerPlayers-DifferencesDependingonTaskConstraintModificationAgeandSkillLevel (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/2022-Junioretal-Comparaodacapacidadedetomadadedecisodejogadoresdefuteboldascategoriassub-11esub-13deescolasdefutebol.pdf	Documents/5 Estudos/A classificar/2022-Junioretal-Comparaodacapacidadedetomadadedecisodejogadoresdefuteboldascategoriassub-11esub-13deescolasdefutebol.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/A_Emergencia_da_Tomada_de_Decisao_no_Futebol_da_De.pdf	Documents/5 Estudos/A classificar/A_Emergencia_da_Tomada_de_Decisao_no_Futebol_da_De.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/ARTIGO O EFEITO DA PRÁTICA DO FUEBOL NAS FUNÇÕES EXECUTIVAS DE CRIANÇAS E ADOLESCENTES( REVISÃO).pdf	Documents/5 Estudos/A classificar/ARTIGO O EFEITO DA PRÁTICA DO FUEBOL NAS FUNÇÕES EXECUTIVAS DE CRIANÇAS E ADOLESCENTES( REVISÃO).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Bernardo Morais( 2013)  (1).pdf	Documents/5 Estudos/A classificar/Bernardo Morais( 2013)  (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/COGNIÇÃO RAAB E MARCOS REIS.pdf	Documents/5 Estudos/A classificar/COGNIÇÃO RAAB E MARCOS REIS.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/coppinavarro,+72-240-1-CE (1).pdf	Documents/5 Estudos/A classificar/coppinavarro,+72-240-1-CE (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/coppinavarro,+72-240-1-CE.pdf	Documents/5 Estudos/A classificar/coppinavarro,+72-240-1-CE.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/CORUNHA09.pdf	Documents/5 Estudos/A classificar/CORUNHA09.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Em_busca_de_padroes_de_jogo_da_fase_ofensiva_em_pe.pdf	Documents/5 Estudos/A classificar/Em_busca_de_padroes_de_jogo_da_fase_ofensiva_em_pe.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/evando,+Artigo+14^J+FUT^J+v.+27^J+n.+1^J+2023+-+pronto+publicação.pdf	Documents/5 Estudos/A classificar/evando,+Artigo+14^J+FUT^J+v.+27^J+n.+1^J+2023+-+pronto+publicação.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Filipa Dias (2005) Practica deliberada - Entrevista a Frade 2.pdf	Documents/5 Estudos/A classificar/Filipa Dias (2005) Practica deliberada - Entrevista a Frade 2.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Filipa Dias (2005) Practica deliberada - Entrevista a Frade.pdf	Documents/5 Estudos/A classificar/Filipa Dias (2005) Practica deliberada - Entrevista a Frade.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/francisco,+FF_720_N54V13_392-401.pdf	Documents/5 Estudos/A classificar/francisco,+FF_720_N54V13_392-401.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/HowDoestheAdjustmentofTrainingTaskDifficultyLevelInfluenceTacticalBehaviorinSoccer-1.pdf	Documents/5 Estudos/A classificar/HowDoestheAdjustmentofTrainingTaskDifficultyLevelInfluenceTacticalBehaviorinSoccer-1.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/PEDAGOGIA DO ESPORTE - TENSÃO NA CIÊNCIA (1).pdf	Documents/5 Estudos/A classificar/PEDAGOGIA DO ESPORTE - TENSÃO NA CIÊNCIA (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/PEDAGOGIA DO JOGO (1).pdf	Documents/5 Estudos/A classificar/PEDAGOGIA DO JOGO (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/RelativeAgeEffectSportsHelsenEtAl_2005.pdf	Documents/5 Estudos/A classificar/RelativeAgeEffectSportsHelsenEtAl_2005.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/scaglia jogos coletivos.pdf	Documents/5 Estudos/A classificar/scaglia jogos coletivos.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Tese - Scaglia (2003). O futebol e os jogos de brincadeiras de bola com os pés 2.pdf	Documents/5 Estudos/A classificar/Tese - Scaglia (2003). O futebol e os jogos de brincadeiras de bola com os pés 2.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Tese - Scaglia (2003). O futebol e os jogos de brincadeiras de bola com os pés.pdf	Documents/5 Estudos/A classificar/Tese - Scaglia (2003). O futebol e os jogos de brincadeiras de bola com os pés.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Travassosetal_2012_Representativedesign_JSS.pdf	Documents/5 Estudos/A classificar/Travassosetal_2012_Representativedesign_JSS.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Watrick_2016_INICIACAO E FORMACAO DE ATLETAS EM FUTSAL  DESENVOLVIMENTO TECNICO TATICO E METODOLOGIAS DE ENSINO.pdf	Documents/5 Estudos/A classificar/Watrick_2016_INICIACAO E FORMACAO DE ATLETAS EM FUTSAL  DESENVOLVIMENTO TECNICO TATICO E METODOLOGIAS DE ENSINO.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Futebol e neurociências 2	Documents/5 Estudos/Neurociência/Futebol e neurociências 2
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Futebol e neurociências	Documents/5 Estudos/Neurociência/Futebol e neurociências
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/._DSC2626.JPG	Para revisar antes de apagar/iCloud Downloads/._DSC2626.JPG
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/._DSC8760.JPG	Para revisar antes de apagar/iCloud Downloads/._DSC8760.JPG
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/chart (1).pdf	Para revisar antes de apagar/iCloud Downloads/chart (1).pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/dashboard-com-graficos.html	Para revisar antes de apagar/iCloud Downloads/dashboard-com-graficos.html
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/dashboard-simples.html	Para revisar antes de apagar/iCloud Downloads/dashboard-simples.html
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/futebol arte ou ciencia - Pesquisa Google.pdf	Para revisar antes de apagar/iCloud Downloads/futebol arte ou ciencia - Pesquisa Google.pdf
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/future-model-canvas-pdf-color.html	Para revisar antes de apagar/iCloud Downloads/future-model-canvas-pdf-color.html
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/index 4.html	Para revisar antes de apagar/iCloud Downloads/index 4.html
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/Sem Título.mov	Para revisar antes de apagar/iCloud Downloads/Sem Título.mov
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/TA - GABRIEL VITOR MAGALHÃES DE MIRANDA - UC - ASSOCIAÇÃO ATLÉTICA BANCO DO BRASIL pdf.zip	Para revisar antes de apagar/iCloud Downloads/TA - GABRIEL VITOR MAGALHÃES DE MIRANDA - UC - ASSOCIAÇÃO ATLÉTICA BANCO DO BRASIL pdf.zip
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/TCE - GABRIEL VITOR MAGALHAES DE MIRANDA - UC - ASSOCIACAO ATLETICA BANCO DO BRASIL  pdf.zip	Para revisar antes de apagar/iCloud Downloads/TCE - GABRIEL VITOR MAGALHAES DE MIRANDA - UC - ASSOCIACAO ATLETICA BANCO DO BRASIL  pdf.zip
mv	Library/Mobile Documents/com~apple~CloudDocs/Downloads/wetransfer_lances-biel_2024-10-27_0440.zip	Para revisar antes de apagar/iCloud Downloads/wetransfer_lances-biel_2024-10-27_0440.zip
__LISTA__
