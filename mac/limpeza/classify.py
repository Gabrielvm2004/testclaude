import re, json, collections, sys
S='/tmp/claude-0/s/434283751266/scratchpad/'
def rows(fn):
    for l in open(S+fn,encoding='utf8'):
        p=l.rstrip('\n').split('\t')
        if len(p)==3 and p[0].isdigit(): yield int(p[0]),p[1],p[2]
# units: top-level of Downloads (folders aggregated), Mesa files
units=collections.OrderedDict()
for k,d,p in rows('dl.tsv'):
    a=p.split('/')
    if a[1] in ('.localized',): continue
    key='Downloads/'+a[1]
    u=units.setdefault(key,{'path':key,'kb':0,'date':d,'dir':len(a)>2,'n':0})
    u['kb']+=k; u['n']+=1; u['date']=max(u['date'],d)
for k,d,p in rows('mesa.tsv'):
    if p.endswith('.localized') or p.endswith('.txt'): continue
    units[p]={'path':p,'kb':k,'date':d,'dir':False,'n':1}

AM='Documents/2 América-PE/{cat}/'
TEAMS=[('Treze',r'treze',('0','0')),('Sete de Setembro',r'sete',('2026-10-20','2026-10-26')),
       ('Guarany',r'guaran',('2026-10-27','2026-10-29')),
       ('Ipojuca',r'ipojuca|\bipo\b',('2026-11-05','2026-11-07')),
       ('Serrano',r'serrano',('2026-11-07','2026-11-10')),
       ('Vera Cruz',r'vera',('2026-10-30','2026-11-01')),
       ('Vera Cruz',r'vera',('2026-11-12','2026-11-14')),
       ('Petrolina',r'petrol|\bpetro\b',('2026-11-15','2026-11-21')),
       ('Central',r'central',('2026-11-22','2026-11-24')),
       ('Ibis',r'ibis',('2026-11-25','2026-11-29')),
       ('Dezembro (Meião e modelo de trabalho)',r'mei[aã]o',('2026-12-05','2026-12-17')),
       ('19 de outubro (adversário a definir)',r'$^',('2026-10-19','2026-10-19')),
]
def team(n,d):
    l=n.lower(); n=n
    for t,rx,_ in TEAMS:
        if re.search(rx,l): return t
    if not re.search(r'\.(mov|mp4|pptx)$',l) and not l.startswith('gravação') and not re.search(r'an[aá]lise advers|^america \d',l): return None
    for t,_,(a,b) in TEAMS:
        if a<=d<=b: return t
    return None
def is_video(n): return re.search(r'\.(mov|mp4)$',n,re.I)
out=[]
def add(u,group,dest,keep=True,note=''):
    out.append(dict(id=len(out)+1,path=u['path'],name=u['path'].split('/',1)[1],kb=u['kb'],date=u['date'],dir=u['dir'],n=u['n'],group=group,dest=dest,keep=keep,note=note))
for u in units.values():
    n=u['path'].split('/',1)[1]; l=n.lower(); d=u['date']
    if u['path'].startswith('Desktop/'):
        t=team(n,d) or 'Dezembro (Meião e modelo de trabalho)'
        if n.startswith('TCC'): add(u,'TCC','Documents/1 TCC/Escrita/Versões/'); continue
        add(u,'AM:'+t,AM+'Adversários/'+t+'/'); continue
    # junk
    if re.match(r'(PLANO|DESFAZER)_',n) or l.endswith('.sh') or n.startswith('~$') or l.endswith('.crdownload') or l.endswith('.dmg') \
       or n.startswith('Slide deck sobre princípios') or n.startswith('testclaude-') or n in ('Duplicados (pode apagar)',) \
       or (l.endswith('.zip') and (n[:-4] in [x['path'].split('/',1)[1] for x in units.values() if x['dir']] or n[:-4]+'.pdf' in [x['path'].split('/',1)[1] for x in units.values()])) \
       or n=='Colorful Modern Project Mind Map.png.zip' or n=='TCC-Gabriel-kit-Claude-Code.zip':
        add(u,'Sobras',None,False); continue
    if re.search(r'tcc|criatividade por meio do passe|tomada de decis[aã]o criativa|resumo.?expandido|resumoexp|defesa_tcc|apresentacao_tcc|convite|ideias_discussao|guia_tese|normas resumo|reenviotcc|projeto de pesquisa|projeto_de_mestrado',l):
        add(u,'TCC','Documents/1 TCC/Escrita/Versões/'); continue
    if re.search(r'est[aá]gio|estagio|termo de compromisso|doc estagio|declara[cç]',l):
        add(u,'Faculdade','Documents/6 Faculdade/Estágio/'); continue
    if re.search(r'certificad|semana universit',l):
        add(u,'Pessoal','Documents/7 Pessoal/Certificados/'); continue
    if re.search(r'^documento [45]',l):
        add(u,'Faculdade','Documents/6 Faculdade/Estágio/'); continue
    if re.search(r'frase|numeros|capa-story|canva|trajetoria',l) or re.match(r'\d\d( \(\d\))?\.png$',l):
        add(u,'Artes e imagens (América)','Documents/2 América-PE/Clube/Artes/'); continue
    if re.search(r'curr[ií]culo|photo-|img_|assinatura|^gabriel vitor|captura de tela',l) or l.endswith('.heic') or l.endswith('.jpg'):
        add(u,'Pessoal','Documents/7 Pessoal/'); continue
    if re.search(r'harry potter|devoradores|andy-weir',l):
        add(u,'Livros','Documents/7 Pessoal/Livros/'); continue
    if l.endswith('.epub') or 'neurociências- desvendando' in l:
        add(u,'Livros','Documents/5 Estudos/Neurociência/'); continue
    if re.search(r'plano.?de.?treino|planos_de_treino|programa[cç][aã]o|cart[oõ]es|pasta_0|^export|rondos|modelo de trabalho|^\d [a-z]+.*\.mp4$',l) and not re.search(r'\.mov$',l):
        add(u,'Treinos','Documents/2 América-PE/{cat}/Relatórios e Treinos/'); continue
    t=team(n,d)
    big=u['kb']>1000000
    if t and big:
        add(u,'Jogos inteiros',AM.replace('{cat}','{cat:'+t+'}')+'Jogos e Cortes/',True,'jogo inteiro'); continue
    if re.search(r'relat[oó]rio|controle de cart|cart[oõ]es',l) and (t or 'am' in l):
        add(u,'AM:'+(t or '19 de outubro (adversário a definir)'),AM+'Relatórios e Treinos/'); continue
    if t:
        add(u,'AM:'+t,AM+'Adversários/'+t+'/'); continue
    if re.search(r'an[aá]lise advers|sem t[ií]tulo|^[0-9a-f]{8}-|compilado|videos_juntos|video prelec|^america \d|^c[oó]pia',l) or is_video(n):
        add(u,'AM:Sem adversário identificado',AM+'A definir/Jogos e Cortes/'); continue
    if l.endswith('.pdf') or l.endswith('.docx') or l.endswith('.doc') or l.endswith('.xlsx'):
        add(u,'Estudos e documentos soltos','Documents/5 Estudos/A classificar/'); continue
    add(u,'Outros','Documents/5 Estudos/A classificar/')
# Tubarões full games
for k,d,p in rows('tub.tsv'):
    r=p.replace('Documents/9 Arquivo/Tubarões/','')
    big=re.search(r'\.(mov|mp4|zip)$',p,re.I) and k>1000000
    if r.startswith('Jogos/') or big:
        u={'path':p,'kb':k,'date':d,'dir':False,'n':1}
        out.append(dict(id=len(out)+1,path=p,name=r,kb=k,date=d,dir=False,n=1,group='Tubarões — jogos inteiros',dest=None,keep=False,
                        note='' if r.startswith('Jogos/') else 'parece jogo inteiro (arquivo muito grande)'))
json.dump(out,open(S+'limp/items.json','w',encoding='utf8'),ensure_ascii=False,indent=0)
c=collections.Counter(); s=collections.Counter()
for o in out: c[o['group']]+=1; s[o['group']]+=o['kb']
for g in c: print(f"{s[g]/1048576:6.1f} GB {c[g]:4d} {g}")
print(len(out))
