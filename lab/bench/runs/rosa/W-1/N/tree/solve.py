import json,sys
sys.setrecursionlimit(10000)
m=json.load(open('manifest.json'));S=m['stops'];n=len(S)
hm=lambda t:int(t[:2])*60+int(t[3:]);t10=lambda v:round(v*10)
X=[t10(s['x_km']) for s in S];Y=[t10(s['y_km']) for s in S]
op=[hm(s['open']) for s in S];cl=[hm(s['close']) for s in S]
cap=t10(m['max_km']);D=lambda i,j:abs(X[i]-X[j])+abs(Y[i]-Y[j])
X.append(0);Y.append(0);O=n
seen=set();best=[None];cnt=[0]
def go(p,t,km,vis,path,b=0):
    if best[0]:return
    if not b and t>780:return
    if not b and 720<=t<=780:go(p,t+30,km,vis,path+[-1],1)
    if best[0]:return
    if vis==(1<<n)-1:
        if b and km+D(p,O)<=cap:best[0]=path
        return
    key=(p,vis,t//5,km//10,b)
    if key in seen:return
    seen.add(key)
    c=[]
    for i in range(n):
        if vis>>i&1:continue
        l=D(p,i);a=max(t+(l*4+5)//10,op[i])
        if a>cl[i] or km+l+D(i,O)>cap:continue
        c.append((cl[i],i,l,a))
    # any unvisited stop already unreachable -> prune
    for i in range(n):
        if not vis>>i&1 and max(t+(D(p,i)*4+5)//10,op[i])>cl[i]:return
    c.sort()
    for _,i,l,a in c:go(i,a+5,km+l,vis|1<<i,path+[i],b)
go(O,480,0,0,[])
if best[0]:open('route.txt','w').write('\n'.join((S[i]['id'] if i>=0 else 'BREAK') for i in best[0])+'\n')
else:print('none')
