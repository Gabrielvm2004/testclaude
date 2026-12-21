import json,re,sys,unicodedata
G=json.load(open(sys.argv[1],encoding='utf8'))
items=[i for g in G for i in g['items']]
AM='Documents/2 América-PE/Profissional/'
def n(s): return unicodedata.normalize('NFC',s)
def rule(name):
    l=n(name).lower()
    if name.startswith('._') or l.endswith('.zip') or l.endswith('.html') or l.startswith('chart') or 'pesquisa google' in l or l=='sem título.mov':
        return 'Sobras',None
    if 'serrano' in l: return 'América',AM+'Adversários/Serrano'
    if 'central' in l: return 'América',AM+'Adversários/Central'
    if 'petrolina' in l: return 'América',AM+'Adversários/Petrolina'
    if 'ibis' in l: return 'América',AM+'Adversários/Ibis'
    if 'vera cruz' in l: return 'América',AM+'Adversários/Vera Cruz'
    if 'sete de setembro' in l: return 'América',AM+'Adversários/Sete de Setembro'
    if 'treze' in l: return 'América',AM+'Adversários/Treze'
    if l.startswith('elenco profissional') or 'programa' in l and 'semana' in l or l.startswith('pasta_0') or 'plano_de_treino' in l or 'análise adversário' in l or 'relatório dados amistoso' in l:
        return 'América',AM+'Relatórios e Treinos'
    if 'tcc' in l and ('versão final' in l or l.endswith('esef.docx')): return 'TCC','Documents/1 TCC/Escrita/Versões'
    if 'tcc' in l or 'resolução tcc' in l: return 'TCC','Documents/1 TCC/Documentos'
    if 'criatividade por meio do passe' in l or 'sinergias grupais' in l: return 'TCC','Documents/1 TCC/Referências'
    if 'relat' in l and 'est' in l or 'estágio' in l or '251201' in l: return 'Faculdade','Documents/6 Faculdade/Estágio'
    if 'associa' in l and 'banco do brasil' in l: return 'AABB (termos)','Documents/9 Arquivo/AABB'
    if 'currículo' in l: return 'Pessoal','Documents/7 Pessoal/Currículos'
    if 'neurociências' in l and '.' not in name[-5:]: return 'Artigos e estudos','Documents/5 Estudos/Neurociência'
    if 'wetransfer_lances' in l: return 'Pessoal','Documents/7 Pessoal/Lances (vídeos)'
    if re.search(r'\.(jpe?g|png)$',l) or l.startswith('logo'): return 'Pessoal','Documents/7 Pessoal/Fotos e imagens'
    if l.replace(' ','').replace('_','').startswith('declara') or any(k in l for k in ['declara','identidade','termo de resp','par-q','planejamento financeiro','cartões','treinão','slides corporativo']):
        return 'Pessoal','Documents/7 Pessoal/Documentos'
    return 'Artigos e estudos','Documents/5 Estudos/A classificar'
order=['América','TCC','Faculdade','AABB (termos)','Pessoal','Artigos e estudos','Sobras']
out=[]
for k,t in enumerate(order):
    its=[]
    for i in items:
        g,d=rule(i[1])
        if g!=t: continue
        it=list(i[:7]); it[4]=0 if t=='Sobras' else 1
        it.append(d or '')
        its.append(it)
    its.sort(key=lambda x:(x[7],x[1].lower()))
    out.append({'k':'h%d'%k,'t':t,'am':False,'dest':'' if t=='Sobras' else 'per-item','items':its})
json.dump(out,open(sys.argv[2],'w',encoding='utf8'),ensure_ascii=False)
for g in out:
    print('==',g['t'],len(g['items']))
    for i in g['items']: print('  ',i[1][:60],'→',i[7].replace('Documents/',''),i[5])
