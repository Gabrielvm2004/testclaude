import json,glob,os,re
G=json.load(open('groups.json',encoding='utf8'))
ch={os.path.basename(f)[:-5]:json.load(open(f)) for f in glob.glob('escolhas/*.json')}
OUT='Para revisar antes de apagar/iCloud Downloads'
ops=[];kin=kout=0;nin=nout=0
for g in G:
    off=set(ch[g['k']]['off']) if g['k'] in ch else {i[0] for i in g['items'] if not i[4]}
    for i in g['items']:
        src=i[6]; d,b=os.path.split(src)
        m=re.match(r'^\.(.+)\.icloud$',b)
        if m: b=m.group(1); src=d+'/'+b
        if i[0] in off: dst=OUT+'/'+b; kout+=i[2]; nout+=1
        else: dst=i[7]+'/'+b; kin+=i[2]; nin+=1
        ops.append('mv\t%s\t%s'%(src,dst))
t=open('../../limpeza_para_o_m1.sh',encoding='utf8').read()
head,_=t.split("\n: <<'__LISTA__'\n",1)
def rep(a,b):
    global head; assert head.count(a)>=1,a; head=head.replace(a,b)
rep(head[:head.index('case "${LC_ALL')], '''#!/bin/bash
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

''')
rep('PLANO_limpeza_','PLANO_icloud_'); rep('DESFAZER_limpeza_','DESFAZER_icloud_')
rep('PLANO DA LIMPEZA PARA O M1','PLANO — ORGANIZAR iCLOUD DOWNLOADS')
rep('# Desfaz a limpeza para o M1 feita em','# Desfaz a organização do iCloud Downloads feita em')
rep('o="${SRC[$i]%/*}"; o="${o#Documents/}"; [ "$o" = Desktop ] && o=Mesa','o="iCloud Downloads"')
# planejamento: aceita placeholder .nome.icloud como existente
rep('if [ "$op" = mv ] && [ ! -e "$HOME/$src" ]; then','if [ "$op" = mv ] && ! existe "$HOME/$src"; then')
rep('    if [ "${OP[$i]}" = mv ] && [ -e "$HOME/${SRC[$i]}" ]; then','    if [ "${OP[$i]}" = mv ] && existe "$HOME/${SRC[$i]}"; then')
rep('sed -n "/^: <<','''ph() { local p="$1"; echo "${p%/*}/.${p##*/}.icloud"; }   # nome do arquivo "só na nuvem"
existe() { [ -e "$1" ] || [ -e "$(ph "$1")" ]; }
na_nuvem() {   # 0 se o item (ou algo dentro da pasta) ainda não foi baixado
  [ ! -e "$1" ] && [ -e "$(ph "$1")" ] && return 0
  [ -d "$1" ] && [ -n "$(find "$1" -name '.*.icloud' -print -quit 2>/dev/null)" ] && return 0
  return 1
}

sed -n "/^: <<''')
rep('echo "Pelas suas marcações: vão para o M1 ~29,9 GB | saem para revisão ~24,3 GB"',
    'echo "Pelas suas marcações: %d vão para Documentos | %d vão para revisão"\necho "Lembrete: o que sai do iCloud Drive deixa de aparecer no iPhone."'%(nin,nout))
# download antes de aplicar
rep('# ---------- Aplica (o desfazer volta na ordem inversa) ----------','''# ---------- Baixa o que está só na nuvem ----------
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

# ---------- Aplica (o desfazer volta na ordem inversa) ----------''')
rep('  [ -e "$src" ] || continue\n','  [ -e "$src" ] || continue\n  if na_nuvem "$src"; then echo "Ficou no iCloud (não baixou): ${src##*/}"; continue; fi\n')
rep('echo "O que saiu está em: ~/Para revisar antes de apagar  (olhe com calma antes de esvaziar)"\nopen "$HOME/Para revisar antes de apagar" 2>/dev/null',
    'echo "O que saiu está em: ~/Para revisar antes de apagar/iCloud Downloads  (olhe com calma)"\nopen "$HOME/Para revisar antes de apagar/iCloud Downloads" 2>/dev/null')
open('../../organizar_icloud_downloads.sh','w',encoding='utf8').write(head+"\n: <<'__LISTA__'\n"+'\n'.join(ops)+'\n__LISTA__\n')
print(len(ops),nin,nout,kin//1024,'MB in',kout//1024,'MB out')
