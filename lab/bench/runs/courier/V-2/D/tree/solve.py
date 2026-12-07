import json,sys
m=json.load(open('manifest.json'));S=m['stops'];n=len(S)
hm=lambda t:int(t[:2])*60+int(t[3:])
O=[hm(s['open']) for s in S];C=[hm(s['close']) for s in S]
P=[(s['x'],s['y']) for s in S];cap=m['max_km']
d=lambda a,b:abs(a[0]-b[0])+abs(a[1]-b[1])
best=[None];seen=set()
sys.setrecursionlimit(10000)
def go(pos,t,km,mask,path,b=0):
    if best[0]:return
    if mask==(1<<n)-1 and b:
        if km+d(pos,(0,0))<=cap:best[0]=path[:]
        return
    if km+d(pos,(0,0))>cap:return
    k=(pos,t,mask,b)
    if k in seen:return
    seen.add(k)
    c=[]
    for i in range(n):
        if mask>>i&1:continue
        dd=d(pos,P[i]);a=max(t+dd,O[i])
        if a>C[i]:continue
        c.append((C[i],dd,i,a,dd))
    for _,_,i,a,dd in sorted(c):
        path.append(S[i]['id']);go(P[i],a+5,km+dd,mask|1<<i,path,b);path.pop()
    if not b and 720<=t<=780:
        path.append('BREAK');go(pos,t+30,km,mask,path,1);path.pop()
go((0,0),480,0,0,[])
if not best[0]:sys.exit('no feasible route')
open('route.txt','w').write('\n'.join(best[0])+'\n')
