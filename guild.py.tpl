import discord, json, datetime, asyncio
from pathlib import Path
ID=__LOCAL_0__
KINGS=['🔥 지국천왕','💧 다문천왕','🌪️ 광목천왕','⚡ 증장천왕']
GROUPS={'주력 사천왕':KINGS,
        '플레이 스타일':['⚔️ 본캐사냥','🏹 반자사','⛏️ 장인기술','📦 자급자족','💰 장사','🐉 보스사냥','📈 육성중'],
        '접속 시간':['🌅 오전반','☀️ 오후반','🌙 야간반','🌃 새벽반','📅 주말반'],
        '알림':['📢 공지알림','⚔️ 파티모집','🎁 이벤트알림','💰 거래알림','📰 업데이트알림']}
SELF=sum(GROUPS.values(),[])
OFFICERS=['🏯 도방','📜 대행수','🪭 행수']
TRAINEE='🌱 수습상단원'
STAFF=['👑 대방','🛡️ 운영진',*OFFICERS,'💎 정예상단원','⚔️ 상단원',TRAINEE,'💤 휴면상단원']
COLORS=dict(zip(SELF+STAFF,[0xeb5757,0x539aff,0x36bd89,0xf5cc42]+[0]*(len(SELF)-len(KINGS))+[0xf5c842,0xe95464,0xff914d,0xd687ef,0x32c5be,0x965bde,0x439df4,0x42c873,0x939aa2]))
CHANNEL='🎭ㆍ역할선택'
def allowed(g,d,n):
    r=g.get_role(d.get(n,0))
    return bool(n in SELF and r and r.name==n and g.me.guild_permissions.manage_roles and safe(g,r))
def similar(g,n):
    import re
    norm=lambda v:re.sub('[^가-힣A-Za-z0-9]','',v).lower()
    return any(norm(r.name)==norm(n) for r in g.roles)
def channels(g):
    return [c for c in g.text_channels if c.name.replace(' ','').endswith('역할선택')]
def summary(g,d):
    rows=[]
    for names in GROUPS.values():
        ok=sum(allowed(g,d,n) for n in names)
        problems=sum(not allowed(g,d,n) and similar(g,n) for n in names)
        rows.append(f'{ok} / {len(names)} 준비'+(f'   ·   확인 필요 {problems}' if problems else ''))
    return rows
RENAME={'INFORMATION ┃ 상단 안내':'📌 INFORMATION ┃ 상단 안내','🤝ㆍ거래':'🤝ㆍ거래및나눔','📸ㆍ스크린샷':'📸ㆍ득템및인증'}
NEW=[('VOICE','☕ㆍ사랑방','voice'),('MANAGEMENT','🔒ㆍ면담실','voice')]
state=Path('__LOCAL_4__.json')
def read():
    return json.loads(state.read_text('utf8')) if state.exists() else {}
def save(d):
    tmp=state.with_suffix('.tmp')
    tmp.write_text(json.dumps(d,ensure_ascii=False,indent=2),'utf8')
    tmp.replace(state)
def safe(g,r):
    return r and not r.permissions.value and not r.managed and not r.is_default() and r<g.me.top_role and not any(c.overwrites_for(r).pair()[0].value for c in g.channels)
def plan(g,mode):
    if g.id!=ID: raise ValueError('서버 불일치')
    d=read()
    ops=[]
    if mode=='picker':
        bad=[n for n in SELF if not allowed(g,d,n)]
        if bad: raise ValueError('먼저 자율 역할 생성 또는 권한 확인 • '+', '.join(bad))
        cs=channels(g)
        if len(cs)>1: raise ValueError('역할선택 채널이 여러 개입니다. 이름을 구분하세요.')
        if not cs:
            cats=[c for c in g.categories if 'INFORMATION' in c.name or '상단 안내' in c.name]
            if len(cats)!=1: raise ValueError('상단 안내 카테고리를 확인하세요.')
            if not cats[0].permissions_for(g.me).manage_channels: raise ValueError('상단 안내 채널 관리 권한이 필요합니다.')
            ops.append(('make',cats[0].id,CHANNEL))
        elif not cs[0].permissions_for(g.me).send_messages or not cs[0].permissions_for(g.me).view_channel:
            raise ValueError('역할선택 채널에서 봇 보기와 메시지 보내기를 허용하세요.')
        if not cs or cs[0].id!=d.get('pickChannel') or not d.get('pickMessage'):
            ops.append(('publish',cs[0].id if cs else 0,'사천왕 버튼 4개 및 선택 메뉴 3개'))
    if mode in ('staff','officers'):
        if not g.me.guild_permissions.manage_roles: raise ValueError('역할 관리 권한이 필요합니다.')
        for n in (OFFICERS if mode=='officers' else STAFF):
            if not similar(g,n): ops.append(('role',0,n))
    if mode=='roles':
        if not g.me.guild_permissions.manage_roles: raise ValueError('봇의 역할 관리 권한이 필요합니다.')
        for name in SELF:
            r=g.get_role(d.get(name,0))
            if r:
                if not safe(g,r) or r.name!=name: raise ValueError(name+' 권한과 역할 순서를 확인하세요.')
            elif similar(g,name):
                raise ValueError(name+' 유사 역할이 이미 있어 자동 등록을 중단했습니다. 기존 역할 이름을 확인하세요.')
            else: ops.append(('role',0,name))
    if mode=='channels':
        names=[c.name for c in g.channels]
        for c in g.channels:
            if c.name in RENAME and RENAME[c.name] not in names and names.count(c.name)==1:
                ops.append(('rename',c.id,RENAME[c.name]))
        for key,name,kind in NEW:
            cats=[c for c in g.categories if key in c.name]
            if name in names or len(cats)!=1: continue
            cat=cats[0]
            if key=='MANAGEMENT' and cat.overwrites_for(g.default_role).view_channel is not False: continue
            if kind=='forum' and 'COMMUNITY' not in g.features: kind='text'
            ops.append((kind,cat.id,name))
    if mode=='post':
        if not all(safe(g,g.get_role(d.get(n,0))) and g.get_role(d[n]).name==n for n in KINGS):
            raise ValueError('먼저 사천왕 역할을 적용하세요. 역할에 별도 권한을 주지 마세요.')
        cs=[c for c in g.text_channels if c.name=='👋ㆍ가입인사']
        if len(cs)!=1: raise ValueError('가입인사 채널을 확인하세요.')
        if not d.get('message'): ops.append(('post',cs[0].id,'사천왕 선택 버튼 4개 게시'))
    return ops
def preview(g,ops):
    if all(k=='role' for k,i,n in ops):
        return '표시용 역할 추가 • 별도 권한 없음\n'+'\n'.join('   '.join(n for _,_,n in ops[j:j+3]) for j in range(0,len(ops),3))
    if ops[-1][0]=='publish':
        dest=g.get_channel(ops[0][1]).name
        return (dest+' 아래 '+CHANNEL+' 생성 (카테고리 권한 상속)' if ops[0][0]=='make' else dest+'에 게시')+'\n\n'+TEXT+'\n\n'+ops[-1][2]
    labels={'role':'역할 추가','rename':'이름 변경','voice':'음성','forum':'포럼','text':'텍스트','post':'메시지 게시'}
    return '\n'.join(labels[k]+'   '+(g.get_channel(i).name+' → ' if i else '')+n for k,i,n in ops)
class Picker(discord.ui.View):
    def __init__(self):
        super().__init__(timeout=None)
        self.lock=asyncio.Lock()
        for i,n in enumerate(KINGS):
            b=discord.ui.Button(label=n,custom_id=f'__LOCAL_4__:king:{i}')
            async def click(it,name=n):
                await it.response.defer(ephemeral=True,thinking=True)
                try:
                    async with self.lock:
                        g=it.guild
                        d=read()
                        if it.guild_id!=ID or it.message.id!=d.get('message'): raise ValueError()
                        r=g.get_role(d[name])
                        m=await g.fetch_member(it.user.id)
                        if not safe(g,r) or r.name!=name: raise ValueError()
                        remove=r in m.roles
                        await (m.remove_roles if remove else m.add_roles)(r,reason='본인 사천왕 선택')
                        msg=name+(' 해제 완료' if remove else ' 추가 완료')
                except Exception:
                    msg='변경 실패 • 운영진에게 역할 순서와 권한 확인을 요청하세요.'
                await it.followup.send(msg,ephemeral=True)
            b.callback=click
            self.add_item(b)
class Unified(discord.ui.View):
    def __init__(self,lock):
        super().__init__(timeout=None)
        self.lock=lock
        for i,n in enumerate(KINGS):
            b=discord.ui.Button(label=n,row=0,custom_id=f'__LOCAL_4__:pick:k:{i}')
            async def king(it,name=n):
                await self.toggle(it,[name])
            b.callback=king
            self.add_item(b)
        for row,(title,names) in enumerate(list(GROUPS.items())[1:],1):
            menu=discord.ui.Select(row=row,custom_id=f'__LOCAL_4__:pick:g:{row}',placeholder=title+'  ·  추가 또는 해제할 항목 선택',min_values=1,max_values=len(names),options=[discord.SelectOption(label=n,value=n) for n in names])
            async def pick(it,choices=tuple(names)):
                vals=set(it.data.get('values',[]))
                await self.toggle(it,[n for n in choices if n in vals])
            menu.callback=pick
            self.add_item(menu)
    async def toggle(self,it,names):
        await it.response.defer(ephemeral=True,thinking=True)
        result=[]
        try:
            async with self.lock:
                d=read()
                g=it.guild
                if not names or it.guild_id!=ID or it.channel_id!=d.get('pickChannel') or it.message.id!=d.get('pickMessage'): raise ValueError()
                m=await g.fetch_member(it.user.id)
                for n in names:
                    if not allowed(g,d,n): raise ValueError()
                    r=g.get_role(d[n])
                    remove=r in m.roles
                    await (m.remove_roles if remove else m.add_roles)(r,reason='상단원 본인 선택')
                    result.append(('해제  ' if remove else '추가  ')+n)
        except Exception:
            result.append('일부 또는 전체 변경 실패 • 운영진에게 역할 권한 및 순서 확인을 요청하세요.')
        await it.followup.send('\n'.join(result),ephemeral=True)
async def apply(g,mode,ops,view,log):
    if plan(g,mode)!=ops: raise ValueError('구성이 바뀌었습니다. 다시 확인하세요.')
    stamp=datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')
    Path('before-'+stamp+'.json').write_text(json.dumps(dict(channels=[(c.id,c.name,str(c.type),c.category_id,c.position) for c in g.channels],roles=[(r.id,r.name,r.permissions.value) for r in g.roles],changes=ops),ensure_ascii=False,indent=2),'utf8')
    d=read()
    for k,i,n in ops:
        c=g.get_channel(i)
        if k=='role':
            r=await g.create_role(name=n,permissions=discord.Permissions.none(),colour=discord.Colour(COLORS[n]),reason='상단 표시용 역할')
            d[n]=r.id
            save(d)
        elif k=='make':
            destination=await g.create_text_channel(n,category=c)
        elif k=='publish':
            dest=c if i else destination
            posted=await dest.send(TEXT,view=view,allowed_mentions=discord.AllowedMentions.none())
            d.update(pickChannel=dest.id,pickMessage=posted.id)
            save(d)
        elif k=='rename': await c.edit(name=n)
        elif k=='post':
            msg=await c.send('**주력 사천왕을 선택해 주세요**\n여러 개를 선택할 수 있어요. 다시 누르면 해당 역할이 해제됩니다.',view=view)
            d['message']=msg.id
            save(d)
        else:
            fn={'voice':g.create_voice_channel,'text':g.create_text_channel,'forum':g.create_forum}[k]
            await fn(n,category=c,**({'user_limit':3} if '면담실' in n else {}))
        log('완료 • '+n)

AUTO=Path('probation.enabled')
HISTORY=Path('staff-history.jsonl')
def record(label,uid,old,new):
    line=dict(time=datetime.datetime.now().isoformat(timespec='seconds'),action=label,id=str(uid),before=old,after=new)
    with HISTORY.open('a',encoding='utf8') as f: f.write(json.dumps(line,ensure_ascii=False)+'\n')
def known(g,name):
    if name not in STAFF+SELF: raise ValueError('지원하지 않는 역할')
    matches=[r for r in g.roles if r.name==name]
    if len(matches)!=1 or matches[0].managed: raise ValueError(name+' • 역할 관리 탭에서 생성하거나 중복 이름을 확인하세요.')
    r=matches[0]
    if read().get(name,r.id)!=r.id: raise ValueError(name+' • 저장된 역할 ID를 확인하세요.')
    return r
def manageable(g,r):
    if not g.me.guild_permissions.manage_roles or not r.is_assignable():
        raise ValueError(r.name+' • 봇보다 위에 있거나 관리 불가합니다. 상위 직책은 Discord에서 지정하세요.')
def titles(m):
    return [r for r in m.roles if r.name in STAFF]
def roster(g):
    return [(str(m.id),m.display_name,m.name,' · '.join(r.name for r in titles(m)) or '—',
        ', '.join(r.name for r in m.roles if not r.is_default()) or '없음',m.bot)
        for m in sorted(g.members,key=lambda m:(m.bot,m.display_name.casefold()))]
def changes(g,m,name,automatic=False):
    if g.id!=ID or m.bot or m.id==g.owner_id or m.top_role>=g.me.top_role:
        raise ValueError('서버 소유자·봇·동급 이상 멤버는 Discord에서 직접 관리하세요.')
    current=titles(m)
    target=known(g,name) if name else None
    if automatic and json.loads(AUTO.read_text('utf8'))!=json.loads(json.dumps(rolekey(g,target))):
        raise ValueError('수습 역할 권한이 바뀌었습니다. 자동 지정을 다시 설정하세요.')
    if target and target.permissions.administrator: raise ValueError('관리자 권한 역할은 직접 지정하세요.')
    if target and name==STAFF[0]: raise ValueError('대방 지정은 서버 소유자가 Discord에서 직접 진행하세요.')
    if automatic and (current or name!=TRAINEE or not safe(g,target) or read().get(name)!=target.id):
        raise ValueError('자동 지정은 앱에서 생성한 무권한 수습 역할과 직책 없는 멤버만 가능합니다.')
    for r in current:
        if known(g,r.name)!=r or r.permissions.administrator or r.name==STAFF[0]:
            raise ValueError('기존 상위 직책은 Discord에서 직접 변경하세요.')
        manageable(g,r)
    if target: manageable(g,target)
    return current,target
def rolekey(g,r):
    return (r.id,r.name,r.permissions.value,[(c.id,c.overwrites_for(r).pair()[0].value,c.overwrites_for(r).pair()[1].value) for c in g.channels if r in c.overwrites])
def signature(g,old,new):
    return [rolekey(g,r) for r in old],rolekey(g,new) if new else None
async def assign(g,uid,name,confirm,auto=False):
    m=await g.fetch_member(uid)
    if auto and (m.bot or titles(m) or not AUTO.exists()): return
    old,new=changes(g,m,name,auto)
    if old==([new] if new else []): raise ValueError('이미 해당 직책입니다.')
    prev=', '.join(r.name for r in old) or '없음'
    after=name or '없음'
    sig=signature(g,old,new)
    if not auto:
        note='이 직책의 서버 권한과 채널 접근권도 적용됩니다.' if new else '기존 직책의 접근권도 사라집니다.'
        if not await confirm(f'{m.display_name} (@{m.name})  ·  {uid}\n{prev} → {after}\n{note}\n사천왕 등 다른 역할은 유지됩니다.'): return
    m=await g.fetch_member(uid)
    old,new=changes(g,m,name,auto)
    if signature(g,old,new)!=sig: raise ValueError('직책 또는 권한이 바뀌었습니다. 새로고침하세요.')
    if auto and not AUTO.exists(): return
    why='신규 가입 수습 지정' if auto else '상단 직책 변경'
    record(why+' 요청',uid,prev,after)
    try:
        for r in old:
            if r!=new: await m.remove_roles(r,reason=why)
        if new and new not in old: await m.add_roles(new,reason=why)
    except Exception:
        record(why+' 중단 · 실제 역할 확인 필요',uid,prev,after)
        raise
    record(why+' 완료',uid,prev,after)
def private_plan(g):
    if g.id!=ID or not g.me.guild_permissions.manage_roles: raise ValueError('역할 관리 권한이 필요합니다.')
    cats=[x for x in g.categories if 'MANAGEMENT' in x.name and '운영진' in x.name]
    if len(cats)!=1: raise ValueError('운영진 전용 MANAGEMENT 카테고리를 확인하세요.')
    cat=cats[0]
    trusted=[known(g,n) for n in STAFF[:2]]
    ops=[]
    for c in [cat]+list(cat.channels):
        if not c.permissions_for(g.me).manage_roles or not c.permissions_for(g.me).manage_channels:
            raise ValueError(c.name+' 관리 권한이 필요합니다.')
        ov=c.overwrites
        # Uncached member overwrites must not be silently lost.
        if any(not isinstance(t,(discord.Role,discord.Member)) for t in ov):
            raise ValueError(c.name+' • 확인되지 않은 권한 대상이 있어 중단했습니다.')
        def key(): return sorted((k.id,*[p.value for p in v.pair()]) for k,v in ov.items())
        before=key()
        conflicts=[]
        for t,o in ov.items():
            if t not in [g.default_role,g.me,*trusted] and o.view_channel is True:
                conflicts.append(str(t.id))
        if conflicts: raise ValueError(c.name+' • 별도 보기 허용이 있습니다. Discord에서 검토하세요. 대상 ID '+', '.join(conflicts))
        ov.setdefault(g.default_role,discord.PermissionOverwrite()).view_channel=False
        for t in trusted+[g.me]:
            o=ov.setdefault(t,discord.PermissionOverwrite())
            o.view_channel=True
            o.send_messages=True
            o.read_message_history=True
        if isinstance(c,discord.TextChannel) and norm398(c.name)=='서버로그':
            for t,o in list(ov.items()):
                for flag in WRITE398:
                    if t==g.default_role: setattr(o,flag,False)
                    elif t==g.me: setattr(o,flag,flag=='send_messages')
                    elif getattr(o,flag) is True: setattr(o,flag,None)
                if o.is_empty(): del ov[t]
        if key()!=before: ops.append((c,ov,before,key()))
    return ops
async def private(g,confirm):
    ops=private_plan(g)
    if not ops: raise ValueError('이미 적용되어 있습니다.')
    msg='운영진 전용 카테고리 및 하위 채널\n'+', '.join(c.name for c,_,_,_ in ops)+'\n@everyone 보기 거부\n대방·운영진·현재 봇 보기, 쓰기, 기록 읽기 허용 (서버로그는 현재 봇만 작성)\n서버 소유자·관리자는 항상 접근 가능합니다.'
    if not await confirm(msg): return
    fresh=private_plan(g)
    snapshot=lambda rows:[(c.id,b,a) for c,_,b,a in rows]
    if snapshot(ops)!=snapshot(fresh): raise ValueError('권한 구성이 변경되었습니다.')
    Path('permissions-'+datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')+'.json').write_text(json.dumps(snapshot(fresh)),'utf8')
    for c,ov,b,a in fresh:
        if norm398(c.name)!="서버로그" and c!=fresh[0][0] and c.permissions_synced and isinstance(fresh[0][0],discord.CategoryChannel): continue
        await c.edit(overwrites=ov,reason='운영진 전용 접근 설정')
        record('운영진 채널 설정',c.id,b,a)

def display_roles(g):
    if g.id!=ID: raise ValueError('서버 불일치')
    result=[]
    for r in reversed(g.roles):
        if r.is_default(): continue
        reason=('연동 관리' if r.managed else '권한 없음' if not g.me.guild_permissions.manage_roles
                else '상위 역할' if not r.is_assignable() else '')
        result.append((r.id,r.name,r.position,r.hoist,r.colour.value,reason))
    return result

def display_members(g):
    return sorted([(m.display_name,m.bot,{r.id for r in m.roles}) for m in g.members],key=lambda row:row[0].casefold())

def plan39(rows,mode):
    priority=STAFF+SELF
    names=[r[1] for r in rows]
    slots=[r[2] for r in rows]
    saved=read()
    result=list(rows)
    block=[]
    def flush():
        ordered=sorted((result[j] for j in block),key=lambda r:priority.index(r[1]))
        for j,r in zip(block,ordered):
            result[j]=(*r[:2],slots[j],*r[3:])
        block.clear()
    for j,(i,n,p,h,c,lock) in enumerate(rows):
        if lock or n not in priority or names.count(n)!=1 or saved.get(n,i)!=i:
            flush()
            continue
        if mode in ('preset','clear') and n in SELF and n not in KINGS:
            c=0
        if mode=='preset' and n in STAFF and not c:
            c=COLORS[n]
        result[j]=(i,n,p,h,c,lock)
        if mode=='clear' or p<=0 or slots.count(p)!=1:
            flush()
        else:
            block.append(j)
    flush()
    return result

def restore39(rows,backup):
    if not isinstance(backup,list) or not rows or len(rows)!=len(backup):
        raise ValueError('역할 수가 달라 복원할 수 없습니다.')
    live={r[0]:r for r in rows}
    result=[]
    for j,row in enumerate(backup):
        if not isinstance(row,list) or len(row)!=6: raise ValueError('역할 백업 형식 오류')
        i,n,p,h,c,lock=row
        r=live.get(i)
        if not r or r[1]!=n or type(h)!=bool or type(c)!=int or p!=rows[j][2]:
            raise ValueError('역할 ID, 이름 또는 순위가 달라 복원을 중단했습니다.')
        if r[5] or lock:
            if rows[j][0]!=i: raise ValueError('잠긴 역할 위치가 다릅니다.')
            result.append(r)
        else: result.append((i,n,p,h,c,r[5]))
    display_delta(rows,result)
    return result

def retry39(old,wanted,live):
    if not old or len(old)!=len(live): return False
    before={r[0]:r for r in old}
    target={r[0]:r for r in wanted}
    if set(before)!=set(target): return False
    for row in live:
        i=row[0]
        if i not in before or any(v not in (before[i][j],target[i][j]) for j,v in enumerate(row)):
            return False
    display_delta(live,wanted)
    return True

def issues39(rows):
    ranks=[j for j,r in enumerate(rows) if r[1] in STAFF]
    return [r[1] for j,r in enumerate(rows) if
            (r[1] in SELF and r[4] and ranks and j<max(ranks)) or
            (r[1] in STAFF and not r[4])]

def groups_for(rows,people):
    buckets={i:[] for i,_,_,h,_,_ in rows if h}
    buckets[None]=[]
    for name,bot,ids in people:
        title=next((i for i in buckets if i in ids),None)
        source=next((r for r in rows if r[0] in ids and r[4]),None)
        rank=next((r for r in rows if r[0] in ids and r[1] in STAFF),None)
        conflict=rank and (not source or rank[0]!=source[0])
        label=('⚠ ' if conflict else '')+name+(' [봇]' if bot else '')
        buckets[title].append((label+'  ·  '+(source[1] if source else '기본색'),source[4] if source else 0))
    return buckets

def display_delta(old,new):
    before={r[0]:r for r in old}
    if len(new)!=len(old) or {r[0] for r in new}!=set(before): raise ValueError('역할 목록이 다릅니다.')
    pos=[r[2] for r in old]
    edits=[]; preview=[]; moves={}
    for j,row in enumerate(new):
        i,n,p,h,c,lock=row
        original=before[i]
        if p!=pos[j] or (i,n,lock)!=(original[0],original[1],original[5]) or not 0<=c<=0xffffff:
            raise ValueError('역할 정보가 올바르지 않습니다.')
        if row==original and old[j][0]==i: continue
        if lock: raise ValueError(n+' · '+lock)
        changes=[]
        if original[2]!=p or old[j][0]!=i:
            if original[2]==p or pos.count(p)!=1 or pos.count(original[2])!=1 or p<=0: raise ValueError('동일 순위 역할은 Discord에서 정렬하세요.')
            lo,hi=sorted((pos.index(original[2]),j))
            if any(r[5] for r in old[lo:hi+1]): raise ValueError('잠긴 역할을 건너뛸 수 없습니다.')
            moves[i]=p
            changes.append(f'순위 {original[2]} → {p}')
        opts={}
        if original[3]!=h:
            opts['hoist']=h
            changes.append('분리 표시 '+('켜기' if h else '끄기'))
        if original[4]!=c:
            opts['colour']=discord.Colour(c)
            changes.append(f'#{original[4]:06X} → #{c:06X}')
        if opts: edits.append((i,opts))
        preview.append(n+'   '+', '.join(changes))
    return moves,edits,preview

async def set_display(g,old,new,confirm,log):
    if display_roles(g)!=old: raise ValueError('역할이 바뀌었습니다. 새로고침 후 다시 설정하세요.')
    moves,edits,preview=display_delta(old,new)
    if not preview: raise ValueError('변경할 항목이 없습니다.')
    note='\n역할 순서는 관리 범위와 닉네임 색상에도 영향을 줍니다.' if moves else ''
    if not await confirm('\n'.join(preview)+note): return
    if display_roles(g)!=old: raise ValueError('승인 중 역할이 변경되었습니다. 다시 확인하세요.')
    before={r[0]:r for r in old}
    path=Path('display-'+datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')+'.json')
    path.write_text(json.dumps(old,ensure_ascii=False),'utf8')
    log('변경 전 백업 • '+path.name)
    done=0
    stage='역할 순서'
    try:
        if moves:
            await g.edit_role_positions({g.get_role(i):p for i,p in moves.items()},reason='상단 역할 순서 변경')
            done+=1
            for i,p in moves.items(): record('역할 순서 '+before[i][1],i,str(before[i][2]),str(p))
        for i,opts in edits:
            stage=before[i][1]
            role=g.get_role(i)
            if role is None or role.name!=stage or (role.hoist,role.colour.value)!=before[i][3:5]:
                raise ValueError('역할 변경 감지')
            manageable(g,role)
            updated=await role.edit(reason='상단 멤버 표시 설정',**opts)
            done+=1
            record('분리 표시·색상 '+role.name,i,f'{role.hoist} {role.colour}',f'{updated.hoist} {updated.colour}')
        stage='서버 결과 조회'
        actual={r.id:(r.name,r.position,r.hoist,r.colour.value) for r in await g.fetch_roles()}
    except Exception as e:
        reason=str(e) if isinstance(e,ValueError) else type(e).__name__
        raise ValueError(f'{stage} 처리 중단 • {reason} • 성공 요청 {done}건. 남은 변경 재시도 또는 역할 복원 • {path.name}') from e
    missed=[r[1] for r in new if r!=before[r[0]] and actual.get(r[0])!=r[1:5]]
    if missed:
        raise ValueError('적용 결과 불일치 • '+', '.join(missed)+' • 새로고침 후 확인 • '+path.name)
    log(f'표시 설정 적용 완료 • 역할 {len(preview)}개')
    return True

PICK='역할선택'
TEMPLATES={
PICK: """# 🎭 __LOCAL_4__ 개인 역할 선택 안내
함께 사냥할 상단원을 찾거나 관심 있는 소식을 받아볼 수 있도록 내 역할을 골라 주세요.

**⚔️ 주력 사천왕** · 아래 버튼으로 선택
🔥 지국천왕  💧 다문천왕  🌪️ 광목천왕  ⚡ 증장천왕

**🎮 플레이 스타일** · 본캐사냥, 반자사, 장인기술, 자급자족, 장사, 보스사냥, 육성중
**🕐 접속 시간** · 오전반, 오후반, 야간반, 새벽반, 주말반
**🔔 알림** · 공지, 파티 모집, 이벤트, 거래, 업데이트

> 여러 개를 함께 선택할 수 있어요. 이미 가진 역할을 다시 선택하면 해제되고, 선택하지 않은 역할은 그대로 유지됩니다.
> 알림은 해당 역할이 멘션될 때 사용됩니다. 직책 변경은 운영진에게 문의해 주세요.

👇 사천왕은 버튼으로, 나머지는 아래 세 메뉴에서 선택해 주세요.""",
'공지사항':"""# 🌙 __LOCAL_4__ 상단에 오신 것을 환영합니다
안녕하세요. 대방 **카리나**입니다.
우리 상단은 각자의 속도로 거상을 즐기며 사냥터와 육성 정보를 나누는 소규모 모임입니다. 접속 시간과 음성채팅 참여는 자유예요.

## 처음 오셨다면
1. 📜 상단규칙을 읽어 주세요.
2. 서버 닉네임을 게임 본캐릭터 이름으로 바꿔 주세요.
3. 👋 가입인사에 현재 육성 목표를 남겨 주세요.
4. 🎭 역할선택에서 사천왕과 플레이 스타일을 골라 주세요.

불편한 점은 운영진에게 개인 메시지로, 상단에 바라는 점은 건의및투표에 남겨 주세요.""",
'상단규칙':"""# 📜 __LOCAL_4__ 상단 운영규칙
**01 · 서로 존중하기**
상대방의 동의 없는 반말과 지나친 장난은 삼가 주세요. 욕설, 비방, 혐오 발언, 이간질을 금지합니다. 과금액이나 육성 속도로 다른 상단원을 평가하지 않습니다.

**02 · 자유로운 참여**
현실 생활을 우선합니다. 접속 시간, 음성채팅, 공동 사냥 참여는 자율입니다. 새 상단원도 대화에 함께할 수 있도록 배려해 주세요.

**03 · 거래와 나눔**
아이템 지원이나 할인을 강요하지 않습니다. 현금과 게임 재화 대여를 금지합니다. 거래 전 품목과 수량, 금액을 함께 확인해 주세요.

**04 · 게임 내 매너**
거상 운영정책을 준수하고 불법 프로그램, 매크로, 고의적인 사냥 방해를 금지합니다. 분쟁이 생기면 운영진에게 중재를 요청해 주세요.

**05 · 디스코드 이용**
도배와 불필요한 전체 멘션을 삼가 주세요. 동의 없는 녹음, 녹화, 개인정보 및 내부 대화 공유를 금지합니다.

**06 · 휴식과 복귀**
오래 쉬실 때는 잠시쉬어갑니다 채널이나 운영진에게 알려 주세요. 사전 연락이 없으면 14일에 활동 여부 확인, 30일에 휴면 전환, 60일에 상단 정리를 검토합니다.

**07 · 운영 조치**
경미한 위반은 안내와 경고를 우선하며 반복 위반은 운영진이 논의합니다. 사기 등 심각한 위반은 즉시 추방될 수 있습니다. 규칙 변경은 공지사항에서 안내합니다.""",
'가입인사':"""# 👋 가입을 환영합니다
함께 사냥하고 싶은 분을 찾을 수 있도록 간단히 소개해 주세요. 부담스러운 항목은 비워 두셔도 됩니다.
```
게임 닉네임 :
주력 사천왕 :
현재 육성 목표 :
플레이 스타일 :
주요 접속 시간 :
음성채팅 참여 여부 :
한마디 :
```
작성 후 🎭 역할선택에서 원하는 역할을 골라 주세요.""",
'상단원명부':"""# 📋 __LOCAL_4__ 상단 직책 안내
👑 **대방** · 상단 운영 총괄
🛡️ **운영진** · 신규 가입 안내, 의견 수렴, 분쟁 중재
🏯 **도방** · 대방 보좌 및 상단 운영 조율
📜 **대행수** · 행수 간 협력과 활동 일정 조율
🪭 **행수** · 상단원 안내와 활동 지원
💎 **정예상단원** · 장기 활동과 정보 공유
⚔️ **상단원** · 정식 상단 활동
🌱 **수습상단원** · 가입 후 적응 기간
💤 **휴면상단원** · 휴식 중인 상단원

가입 2주 후 정식 전환을 검토합니다. 3개월 이상 함께한 분은 기여도와 신뢰를 고려해 정예상단원으로 선정합니다. 스펙이나 과금액은 평가하지 않습니다.""",
'건의및투표':"""# 🗳️ 상단에 바라는 점을 들려주세요
채널 개선, 행사 아이디어, 운영에 관한 의견을 남겨 주세요.
```
제목 :
현재 불편한 점 :
제안하는 방법 :
```
투표 참여는 자유입니다. 개인 갈등이나 공개하기 어려운 내용은 운영진에게 개인 메시지로 전달해 주세요.""",
'잠시쉬어갑니다':"""# 🌙 잠시 쉬어가셔도 괜찮습니다
오래 자리를 비울 때 아래 내용을 남겨 주세요. 구체적인 사유는 적지 않으셔도 됩니다.
```
게임 닉네임 :
휴식 예정 기간 :
복귀 예정일 (미정 가능) :
전달사항 :
```
편히 쉬시고 돌아오시면 운영진에게 알려 주세요."""
}
TEXT=TEMPLATES[PICK]
def post_target(g,key):
    if g.id!=ID or key not in TEMPLATES: raise ValueError('채널 설정을 확인하세요.')
    d=read()
    cs=[c for c in g.text_channels if c.name.replace(' ','').endswith(key)]
    if len(cs)!=1: raise ValueError('대상 채널이 없거나 중복됩니다 • '+key)
    c=cs[0]
    cid,mid=('pickChannel','pickMessage') if key==PICK else ('channel:'+key,'message:'+key)
    if d.get(mid) and d.get(cid)!=c.id: raise ValueError('저장된 채널과 다릅니다. 기존 게시 위치를 확인하세요.')
    return c,cid,mid,d.get(mid)
async def getpost(c,mid,g):
    if not mid: return None
    try: m=await c.fetch_message(mid)
    except discord.NotFound as e:
        if e.code==10008: return None
        raise
    if m.author.id!=g.me.id or m.channel.id!=c.id: raise ValueError('이 봇이 작성한 게시글만 관리할 수 있습니다.')
    return m
def size36(s): return len(s.encode('utf-16-le'))//2
async def post36(g,key,text,mode,pin,view,confirm,emit):
    c,cid,mid,stored=post_target(g,key)
    old=await getpost(c,stored,g)
    if mode=='load':
        if not old: raise ValueError('등록된 봇 글이 없습니다. 기본안을 검토한 후 게시하세요.')
        emit('loaded36',(key,old.content))
        return
    if mode not in ('save','again','pin'): raise ValueError('작업 확인 필요')
    if mode=='pin':
        if not old: raise ValueError('먼저 봇 글을 게시하세요.')
        text=old.content
        pin=True
    elif not text.strip() or size36(text)>2000: raise ValueError('본문은 1~2,000자까지 입력하세요.')
    if key==PICK and mode!='pin':
        if not all(allowed(g,read(),n) for n in SELF): raise ValueError('역할 관리 탭에서 자율 역할 및 봇 권한을 확인하세요.')
        if not old and not stored: raise ValueError('역할 관리 → ② 채널 및 안내 게시로 처음 등록하세요.')
    if mode=='again' and (key!=PICK or not old): raise ValueError('기존 역할 안내가 있어야 재게시할 수 있습니다.')
    label='기존 글 고정' if mode=='pin' else '맨 아래 재게시 · 기존 버튼 제거 및 이동 안내로 교체' if mode=='again' else '기존 위치에서 수정' if old else '새 메시지 게시'
    if mode=='again' and old.pinned: pin=True
    note='\n사천왕 버튼 4개와 선택 메뉴 3개가 본문 아래에 표시됩니다.' if key==PICK and mode!='pin' else ''
    if pin: note+='\n채널 고정 목록에 추가합니다.'
    if not await confirm(f'#{c.name}  ·  {label}{note}\n\n{text}'): return
    if post_target(g,key)[3]!=stored: raise ValueError('게시 기록 변경 • 다시 확인하세요.')
    if old:
        check=await getpost(c,stored,g)
        if not check or (check.content,check.edited_at,check.pinned)!=(old.content,old.edited_at,old.pinned): raise ValueError('게시글 변경 • 다시 불러오세요.')
    stamp=datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')
    backup=Path('posts');backup.mkdir(exist_ok=True)
    (backup/(stamp+'.json')).write_text(json.dumps(dict(channel=c.id,key=key,previous=stored,before=old.content if old else None,after=text,action=label),ensure_ascii=False),'utf8')
    opts={'allowed_mentions':discord.AllowedMentions.none()}
    if key==PICK: opts['view']=view
    if mode=='pin': msg=old
    elif old and mode=='save': msg=await old.edit(content=text,**opts)
    else:
        msg=await c.send(text,**opts)
        d=read();d[cid]=c.id;d[mid]=msg.id
        save(d)
    emit('log',f'#{c.name} • {label} 완료' if mode!='pin' else '고정 상태 확인 중')
    if mode=='again':
        try: await old.edit(content='최신 역할 선택 안내로 이동 → '+msg.jump_url,view=None,allowed_mentions=discord.AllowedMentions.none())
        except discord.HTTPException: emit('log','새 글 게시 완료 • 이전 버튼은 작동하지 않습니다. 이전 메시지를 확인하세요.')
    if pin:
        try:
            if not msg.pinned: await msg.pin(reason='상단 안내 고정')
            if mode=='again' and old.pinned: await old.unpin(reason='새 역할 안내로 고정 이전')
            emit('log','고정 완료 • '+key)
        except discord.HTTPException: emit('log','글은 유지됩니다. 메시지 고정 권한과 고정 목록을 확인하세요.')

PERSONAL='🔒 PERSONAL ┃ 개인공간'
ROOMS={'diary':('📖','육성일지','날짜 · 육성 목표 · 사냥터와 경험치 · 획득 재료 · 오늘의 성과 · 다음 목표'),
       'memo':('📝','개인메모','장수 조합 · 제작 재료 및 보유량 · 구매 계획 · 개인 목표와 참고 링크')}
def personal_name(m,k):
    import re
    slug=re.sub('[^가-힣a-z0-9_-]+','-',m.display_name.lower()).strip('-_')[:36] or 'member'
    icon,label,_=ROOMS[k]
    return f'{icon}ㆍ{slug}-{label}'
def room_key(uid,k): return f'personal:{uid}:{k}'
def private_acl(g,m=None):
    access=discord.PermissionOverwrite
    ov={g.default_role:access(view_channel=False),g.me:access(view_channel=True,send_messages=True,read_message_history=True)}
    if m: ov[m]=access(view_channel=True,send_messages=True,read_message_history=True)
    return ov
def protected(c,g,m=None):
    ov=c.overwrites
    if c.overwrites_for(g.default_role).view_channel is not False: return False
    if any(o.view_channel is True and t.id not in {g.me.id,getattr(m,'id',None)} for t,o in ov.items()): return False
    return m is None or c.overwrites_for(m).view_channel is True
def personal_plan(g,ids):
    if g.id!=ID or not ids: raise ValueError('멤버를 선택하세요.')
    perms=g.me.guild_permissions
    if not (perms.manage_roles and perms.manage_channels and perms.view_channel and perms.send_messages and perms.read_message_history):
        raise ValueError('봇의 채널 관리, 역할 관리, 채널 보기, 메시지 보내기 및 기록 읽기 권한을 확인하세요.')
    d=read()
    cats=[c for c in g.categories if c.name==PERSONAL or c.id==d.get('personalCategory')]
    if len(cats)>1: raise ValueError('개인공간 카테고리가 중복되었습니다.')
    cat=cats[0] if cats else None
    if cat and (cat.name!=PERSONAL or not protected(cat,g)): raise ValueError('개인공간 카테고리 이름 또는 비공개 권한을 확인하세요.')
    if not cat and d.get('personalCategory'): raise ValueError('등록된 개인공간 카테고리를 찾지 못했습니다. 권한을 확인하세요.')
    taken={c.name for c in cat.channels} if cat else set()
    ops=[]
    for uid in dict.fromkeys(ids):
        m=g.get_member(uid)
        if not m or m.bot: raise ValueError('멤버 목록을 새로고침하세요.')
        for k in ROOMS:
            cid=d.get(room_key(uid,k))
            c=g.get_channel(cid) if cid else None
            if cid:
                if not c or not cat or c.category_id!=cat.id or not protected(c,g,m):
                    raise ValueError(m.display_name+' • 기존 개인 채널 위치 또는 접근권을 확인하세요.')
                continue
            name=personal_name(m,k)
            if name in taken:
                name+='-'+str(uid)
                if name in taken: raise ValueError('같은 이름의 채널이 있습니다. '+name)
            taken.add(name)
            ops.append((uid,k,name,m.display_name,m.name))
    if len(ops)+(len(cat.channels) if cat else 0)>50: raise ValueError('카테고리의 남은 공간이 부족합니다. 인원을 줄이세요.')
    return cat,ops
async def make_personal(g,ids,confirm,log):
    cat,ops=personal_plan(g,ids)
    if not ops:
        log('선택한 멤버의 개인공간이 이미 있습니다.')
        return
    prompt=('새 카테고리 생성  ' if not cat else '채널 추가  ')+PERSONAL+'\n'
    prompt+='본인과 봇에게만 보기 허용 · 서버 소유자와 관리자는 접근 가능\n기존 공용 글은 이동하거나 삭제하지 않습니다.\n'
    prompt+=''.join(f'\n{display} (@{user})  →  {name}' for uid,k,name,display,user in ops)
    if not await confirm(prompt): return
    if personal_plan(g,ids)!=(cat,ops): raise ValueError('멤버 또는 채널 변경 • 다시 확인하세요.')
    if not cat:
        cat=await g.create_category(PERSONAL,overwrites=private_acl(g),reason='상단 개인공간')
    d=read();d['personalCategory']=cat.id;save(d)
    for uid,k,name,display,user in ops:
        m=g.get_member(uid)
        if not m or m.bot: raise ValueError('대상 멤버를 찾을 수 없습니다.')
        c=await g.create_text_channel(name,category=cat,overwrites=private_acl(g,m),
            topic=ROOMS[k][2]+'  |  서버 소유자·관리자 및 봇 접근 가능',reason='상단원 개인공간')
        d=read();d[room_key(uid,k)]=c.id;save(d)
        if not protected(c,g,m): raise ValueError(name+' • 생성된 권한을 확인하세요.')
        log('비공개 채널 생성 • '+name)
    log(f'개인공간 생성 완료 • {len(ops)}개 채널')

# Data-only GitHub transport. Never extract arbitrary files or sync application settings.
import re,hashlib,base64,gzip,io,time,uuid,urllib.request,urllib.error
SYNC_REPO='Kais563/__LOCAL_2__'
SYNC_ID=__LOCAL_1__
SYNC_FILE='contents/__LOCAL_4__/state-v1.json'
SYNC_LOCAL=Path('sync-local.json')
BACKUPS=Path('sync-backups')
class SyncIssue(Exception): pass
def canonical(obj):
    return json.dumps(obj,sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()
def digest(obj): return hashlib.sha256(canonical(obj)).hexdigest()
def atomic_write(p,b):
    p.parent.mkdir(parents=True,exist_ok=True)
    t=p.with_suffix('.'+uuid.uuid4().hex+'.tmp')
    t.write_bytes(b)
    t.replace(p)
def local_info():
    return json.loads(SYNC_LOCAL.read_text('utf8')) if SYNC_LOCAL.exists() else {}
def sync_path(n):
    return n in ('support49.json','aid4.json','surveys.json','__LOCAL_4__.json','post-drafts.json','staff-history.jsonl','probation.enabled') or bool(re.fullmatch(r'(?:posts/|before-|display-|permissions-)\d{8}-\d{6}-\d{6}\.json',n))
def check_files(files):
    if not isinstance(files,dict) or not files: raise SyncIssue('빈 데이터는 저장할 수 없습니다.')
    for name,s in files.items():
        if not sync_path(name) or not isinstance(s,str): raise SyncIssue('허용되지 않은 데이터 파일')
        if re.search(r'github_pat_|gh[pousr]_[a-zA-Z0-9]{15}|[\w-]{22,}\.[\w-]{6,}\.[\w-]{24,}|-----BEGIN .*PRIVATE KEY',s):
            raise SyncIssue('인증 정보 의심 문자열 발견 • '+name+' 확인 필요')
        if name=='staff-history.jsonl':
            for line in s.splitlines():
                if not isinstance(json.loads(line),dict): raise SyncIssue('작업 기록 형식 오류')
            continue
        obj=json.loads(s)
        if name=='support49.json':
            rules49(obj['rules'])
            if not isinstance(obj['ids'],dict) or any(type(x)!=int or x<=0 for x in obj['ids'].values()): raise SyncIssue('지원센터 채널 정보 오류')
            if not isinstance(obj['records'],list) or not all(isinstance(r,dict) and all(isinstance(r.get(k),str) for k in ('id','uid','name','char','reason','stage','status','item','date','joined')) and isinstance(r.get('rule'),dict) and type(r['rule'].get('days'))==int for r in obj['records']): raise SyncIssue('신청 기록 형식 오류')
        if name=='aid4.json' and not (isinstance(obj,list) and all(isinstance(row,dict) and all(isinstance(row.get(k),str) for k in ('uid','stage','item','date')) for row in obj)): raise SyncIssue('지원 기록 형식 오류')
        if name=='__LOCAL_4__.json' and (not isinstance(obj,dict) or any(type(v)!=int or v<=0 for v in obj.values())): raise SyncIssue('__LOCAL_4__.json 형식 오류')
        if name=='post-drafts.json' and (not isinstance(obj,dict) or not all(isinstance(v,str) for v in obj.values())): raise SyncIssue('초안 형식 오류')
    if not json.loads(files.get('__LOCAL_4__.json','{}')): raise SyncIssue('기존 역할·채널 설정이 있는 PC에서 첫 저장을 진행하세요.')
def snapshot38():
    paths=list(Path('.').iterdir())+list(Path('posts').glob('*.json'))
    out={}
    for p in paths:
        n=p.as_posix()
        if sync_path(n) and p.is_file():
            if p.resolve()!=Path.cwd()/p: raise SyncIssue('링크된 데이터 파일 제외 필요')
            out[n]=p.read_text('utf-8-sig')
    return out
def encode38(files):
    check_files(files)
    raw=canonical(files)
    data=gzip.compress(raw,mtime=0)
    if len(raw)>18000000 or len(data)>680000: raise SyncIssue('동기화 용량 한도 초과 • 기존 파일은 유지됩니다.')
    return base64.b64encode(data).decode()
def decode38(data):
    with gzip.GzipFile(fileobj=io.BytesIO(base64.b64decode(data,validate=True))) as z: raw=z.read(18000001)
    if len(raw)>18000000: raise SyncIssue('백업 용량 초과')
    files=json.loads(raw)
    check_files(files)
    return files
def backup38(files):
    if not files: return
    path=BACKUPS/(datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')+'.json')
    atomic_write(path,canonical(files))
def replace38(old,files):
    check_files(files)
    if snapshot38()!=old: raise SyncIssue('로컬 데이터가 변경됐습니다. 다시 확인하세요.')
    backup38(old)
    def install(a,b):
        for n,s in b.items():
            p=Path(n)
            if not sync_path(n) or p.resolve()!=Path.cwd()/p: raise SyncIssue('대상 경로 오류')
            if a.get(n)!=s: atomic_write(p,s.encode())
        for n in a.keys()-b.keys(): Path(n).unlink(missing_ok=True)
    try: install(old,files)
    except Exception:
        install(snapshot38(),old)
        raise
class SyncAPI:
    def __init__(self,token):
        self.token=token
    def call(self,path='',body=None,missing=False):
        class StopRedirect(urllib.request.HTTPRedirectHandler):
            def redirect_request(self,*args): return None
        url='https://api.github.com/repos/'+SYNC_REPO+('/'+path if path else '')
        diagnostic=path in ('@user','@list')
        if diagnostic:
            if body: raise SyncIssue('진단 중 쓰기 차단')
            url='https://api.github.com/user'+('/repos?visibility=private&per_page=100' if path=='@list' else '')
        req=urllib.request.Request(url,headers={'Authorization':'Bearer '+self.token,'User-Agent':'GeosangDataSync','Accept':'application/vnd.github+json','Content-Type':'application/json','Cache-Control':'no-cache'},data=canonical(body) if body else None,method='PUT' if body else 'GET')
        try:
            with urllib.request.build_opener(StopRedirect).open(req,timeout=15) as response:
                return json.loads(response.read(2000000))
        except urllib.error.HTTPError as e:
            if missing and e.code==404:return None
            if e.code in (409,422): raise SyncIssue('다른 PC의 변경 감지 • 업로드 중단')
            if e.code==401: raise SyncIssue('GitHub 401 • 인증 실패. 데이터 토큰 값과 만료 여부를 확인하세요.')
            if diagnostic: raise SyncIssue(f'저장소 조회 실패 404 • 추가 진단 요청도 실패했습니다 (HTTP {e.code}).')
            if not path and e.code==404:
                account=self.call('@user').get('login','').lower()
                if account!='kais563': raise SyncIssue('저장소 조회 실패 404 • 토큰 인증 계정이 Kais563과 다릅니다.')
                repos=self.call('@list')
                for repo in repos:
                    if repo.get('id')==SYNC_ID and repo.get('full_name','').lower()==SYNC_REPO.lower():
                        return repo
                if len(repos)>=100: raise SyncIssue('저장소 조회 실패 404 • Kais563 인증 성공, 비공개 목록 첫 100개에서 데이터 저장소 미확인')
                if any(x.get('full_name','').lower()==(SYNC_REPO.lower().removesuffix('-data')) for x in repos):
                    raise SyncIssue('저장소 조회 실패 404 • Kais563 인증 성공. 업데이트 저장소는 보이지만 데이터 저장소는 보이지 않습니다.')
                raise SyncIssue('저장소 조회 실패 404 • Kais563 인증 성공. 이 토큰의 비공개 목록에 데이터 저장소가 없습니다.')
            if not path:
                raise SyncIssue(f'GitHub {e.code} • 저장소 조회 실패. 토큰의 Repository access에서 Kais563/__LOCAL_2__ 선택 여부를 확인하세요.')
            stage='쓰기' if body else '읽기'
            raise SyncIssue(f'GitHub {e.code} • 저장소 조회 성공, 파일 {stage} 실패. main 브랜치와 Contents → Read and write 권한을 확인하세요.')
    def verify(self):
        r=self.call()
        if r.get('id')!=SYNC_ID or r.get('private') is not True or r.get('visibility')!='private' or r.get('default_branch')!='main': raise SyncIssue('지정된 비공개 데이터 저장소 main이 아닙니다. 전송 차단')
    def get(self):
        self.verify()
        r=self.call(SYNC_FILE+'?ref=main',missing=True)
        if r is None:
            self.call('contents?ref=main')
            return None,None
        doc=json.loads(base64.b64decode(r['content']))
        if doc.get('server')!=ID or doc.get('format')!=1: raise SyncIssue('데이터 서버 불일치')
        return r['sha'],doc
    def put(self,sha,doc):
        self.verify()
        payload=dict(message='__LOCAL_4__ data sync',branch='main',content=base64.b64encode(canonical(doc)).decode())
        if sha:payload['sha']=sha
        return self.call(SYNC_FILE,payload)['content']['sha']

def sync38(api,mode,offline,device):
    sha,doc=api.get()
    if mode=='test': return '비공개 저장소 읽기 성공 • '+('기존 데이터 있음' if doc else '첫 저장 대기')+' • 쓰기는 저장 시 확인',False,0
    info=local_info()
    old=snapshot38()
    now=int(time.time())
    if doc and doc.get('owner') not in ('',device) and doc['until']>now:
        raise SyncIssue('다른 PC가 사용 중입니다. 기존 PC에서 저장 후 종료하세요.')
    if not doc and mode!='first':raise SyncIssue('서버 데이터 없음 • 기존 PC에서 첫 저장을 진행하세요.')
    if doc and mode=='first':raise SyncIssue('이미 저장된 데이터가 있습니다. 불러오기를 사용하세요.')
    local=digest(old)
    remote=decode38(doc['data']) if doc else None
    cloud=digest(remote) if doc else None
    if doc and cloud!=doc['hash']:raise SyncIssue('백업 검증 실패')
    base=info.get('base')
    if mode=='pull': target=remote
    elif not doc or local==cloud: target=old
    elif not base: raise SyncIssue('첫 연결 • 기존 데이터를 불러오세요.')
    elif local==base: target=remote
    elif cloud==base: target=old
    else: raise SyncIssue('양쪽 변경 충돌 • 자동 저장 중지. 로컬 백업 후 불러오기로 해결하세요.')
    changed=target!=old
    if changed and not offline: raise SyncIssue('다른 PC에서 변경됨 • 연결 종료 후 동기화하세요.')
    packed=encode38(target)
    if old!=snapshot38(): raise SyncIssue('작업 중 변경 감지 • 다시 시도하세요.')
    h=digest(target)
    release=mode=='release'
    until=0 if release else now+720
    if not release and doc and doc['owner']==device and doc['until']>now+420 and h==cloud:
        until=doc['until']
    else:
        if doc and cloud!=h: backup38(remote)
        api.put(sha,dict(format=1,server=ID,owner='' if release else device,until=until,hash=h,data=packed))
    if changed: replace38(old,target)
    stamp=datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S')
    atomic_write(SYNC_LOCAL,canonical(dict(base=h,last=stamp)))
    return ('저장 및 사용권 반환' if release else '다운로드 완료' if changed else '저장 완료' if h!=cloud else '동기화 확인')+f' • {len(target)}개 파일 • '+stamp,changed,until

PUBLIC_DIARY='📖ㆍ개인일지'

async def diary_plan(g):
    if g.id!=ID: raise ValueError('서버 불일치')
    channels=await g.fetch_channels()
    config=read()
    def simple(name):
        return re.sub('[^a-z가-힣0-9]','',name.lower())
    if any(c.id==config.get('publicDiary') or simple(c.name) in ('개인일지','공개개인일지','개인일지공개') for c in channels):
        raise ValueError('개인일지 채널이 이미 있습니다. 기존 채널과 권한은 유지했습니다.')
    cats=[c for c in channels if c.type==discord.ChannelType.category and simple(c.name) in ('community자유공간','자유공간','community')]
    if len(cats)!=1 or cats[0].id==config.get('personalCategory'):
        raise ValueError('COMMUNITY 자유공간 카테고리를 하나만 지정해 주세요.')
    cat=cats[0]
    if sum(c.category_id==cat.id for c in channels)>=50:
        raise ValueError('자유공간 카테고리에 빈자리가 없습니다.')
    p=cat.permissions_for(g.me)
    if not (p.view_channel and p.manage_channels and p.manage_roles and p.send_messages and p.read_message_history):
        raise ValueError('자유공간에서 봇의 채널 관리·역할 관리·보기·쓰기·기록 읽기 권한을 확인하세요.')
    ov=cat.overwrites
    everyone=g.default_role
    access=cat.overwrites_for(everyone)
    access.update(view_channel=True,read_message_history=True,send_messages=True)
    ov[everyone]=access
    return cat,ov

async def create_diary(g,confirm):
    cat,ov=await diary_plan(g)
    if not await confirm(f'{cat.name} → {PUBLIC_DIARY} 텍스트 채널 1개 생성\n서버 전체에 보기·기록 읽기·작성 허용 (@everyone)\n자유공간의 개별 역할 제한은 유지됩니다.\n비공개 일지와 메모는 복사하거나 변경하지 않습니다.'):
        return
    fresh,latest=await diary_plan(g)
    if fresh.id!=cat.id or fresh.name!=cat.name or latest!=ov:
        raise ValueError('카테고리 또는 권한이 변경되었습니다. 다시 확인하세요.')
    c=await g.create_text_channel(PUBLIC_DIARY,category=fresh,overwrites=latest,
        topic='서버 멤버에게 공개되는 육성일지입니다. 날짜 · 사냥터 · 경험치 · 획득 재료 · 오늘의 성과 · 다음 목표를 자유롭게 기록하세요. 비공개 기록은 개인공간을 이용해 주세요.',
        reason='상단 공개 개인일지 생성')
    d=read()
    d['publicDiary']=c.id
    save(d)
    channel=await g.fetch_channel(c.id)
    access=channel.overwrites_for(g.default_role)
    if channel.category_id!=cat.id or not (access.view_channel and access.read_message_history and access.send_messages):
        raise ValueError('채널이 생성됐습니다. Discord에서 위치와 공개 권한을 확인하세요.')
    return channel


def poll_target393(g,key):
    if g.id!=ID or key not in ('공지사항','건의및투표'):
        raise ValueError('투표 대상 서버와 채널을 확인하세요.')
    matches=[c for c in g.text_channels if re.sub('[^가-힣a-zA-Z0-9]','',c.name)==key]
    if len(matches)!=1: raise ValueError(key+' 채널이 없거나 중복됩니다.')
    c=matches[0]
    p=c.permissions_for(g.me)
    if not (p.view_channel and p.send_messages and p.read_message_history and getattr(p,'send_polls',False)):
        raise ValueError('봇의 채널 보기, 메시지 보내기, 기록 읽기, 투표 만들기 권한을 확인하세요.')
    return c

async def send_poll393(g,key,body,question,answers,hours,multi,confirm):
    if not hasattr(discord,'Poll'): raise ValueError('discord.py 2.4 이상이 필요합니다.')
    if not question or size36(question)>300 or size36(body)>2000:
        raise ValueError('질문은 1~300자, 안내문은 2,000자 이내로 작성하세요.')
    if not 2<=len(answers)<=10 or any(not a or size36(a)>55 for a in answers):
        raise ValueError('보기는 2~10개, 각 1~55자로 작성하세요.')
    if len(set(a.casefold() for a in answers))!=len(answers):
        raise ValueError('중복된 보기를 수정하세요.')
    if hours not in (1,4,8,24,48,72,168): raise ValueError('기간을 확인하세요.')
    c=poll_target393(g,key)
    name=c.name
    async def check():
        async for m in c.history(limit=50):
            p=m.poll
            if m.author.id==g.me.id and p and p.question==question and not p.is_finalised() and (not p.expires_at or p.expires_at>discord.utils.utcnow()):
                raise ValueError('최근 50개 글 중 같은 질문의 진행 중인 봇 투표가 있습니다.')
    await check()
    info=f'# 새 투표 • #{name}\n{hours}시간 · '+('복수 선택' if multi else '단일 선택')+' · 기명 투표\n\n'
    if not await confirm(info+body+'\n\n'+question+'\n'+'\n'.join(f'{i}. {a}' for i,a in enumerate(answers,1))):
        return
    current=poll_target393(g,key)
    if current.id!=c.id or current.name!=name: raise ValueError('대상 채널이 변경되었습니다.')
    await check()
    poll=discord.Poll(question=question,duration=datetime.timedelta(hours=hours),multiple=multi)
    for answer in answers: poll.add_answer(text=answer)
    msg=await current.send(content=body or None,poll=poll,allowed_mentions=discord.AllowedMentions.none())
    try: record('투표 게시',msg.id,'',msg.jump_url)
    except OSError: return '게시 완료 • 작업 기록 저장 실패\n'+msg.jump_url
    return '투표 게시 완료\n'+msg.jump_url

BOARD_KEY='건의및투표'
BOARD_TEXT="""# 🗳️ __LOCAL_4__ 상단 건의 및 투표
상단 운영과 지원 제도, 이벤트에 관한 의견을 남겨 주세요.

📝 **건의 등록**  닉네임과 내용이 이 채널에 공개됩니다.
🗳️ **투표 생성**  서버 소유자·대방·운영진 전용입니다.
📊 **진행 중**  투표 링크를 눌러 Discord에서 참여하세요.
📋 **종료된 투표**  결과와 원문을 확인하세요.

📋 **통합 설문**  대방·운영진·도방·대행수가 생성합니다. 상단원은 마감 전까지 응답을 수정할 수 있습니다.
일반 투표는 기명이며 통합 설문은 집계만 공개합니다."""
NO_PING=discord.AllowedMentions.none()

def board_access(i,staff=False):
    g=i.guild
    d=read()
    if not g or g.id!=ID or i.channel_id!=d.get('boardChannel') or not d.get('boardMessage'):
        raise ValueError('건의및투표 채널에서 최신 안내판을 이용하세요.')
    if not i.permissions.view_channel or not i.permissions.read_message_history:
        raise ValueError('채널 보기와 기록 읽기 권한이 필요합니다.')
    if staff and i.user.id!=g.owner_id:
        if not any(r.name in STAFF[:2] and not r.managed and d.get(r.name,r.id)==r.id and
                   sum(x.name==r.name for x in g.roles)==1 for r in i.user.roles):
            raise ValueError('서버 소유자·대방·운영진만 투표를 만들 수 있습니다.')
    if staff and poll_target393(g,BOARD_KEY).id!=i.channel_id:
        raise ValueError('투표 채널 설정을 확인하세요.')

async def private_reply(i,text):
    send=i.followup.send if i.response.is_done() else i.response.send_message
    await send(text,ephemeral=True,allowed_mentions=NO_PING)

async def board_error(i,e):
    if isinstance(e,ValueError): msg=str(e)
    elif isinstance(e,discord.Forbidden): msg='봇의 채널 보기·기록 읽기·보내기·투표 권한을 확인하세요.'
    else: msg='처리 결과를 채널에서 확인한 뒤 다시 시도하세요. '+type(e).__name__
    await private_reply(i,msg)

def poll_summary(m):
    p=m.poll
    title=discord.utils.escape_markdown(p.question.replace('\n',' ')[:42])
    text=f'[{title}]({m.jump_url})'
    if p.is_finalised():
        top=max((a.vote_count or 0 for a in p.answers),default=0)
        winners=[a.text for a in p.answers if a.vote_count==top]
        if not top: return text+' · 득표 없음'
        if len(winners)>1: return text+f' · 공동 1위 {len(winners)}개 ({top}표)'
        return text+' · '+discord.utils.escape_markdown(winners[0][:22])+f' ({top}표)'
    if p.expires_at:
        return text+(' · 집계 중' if p.expires_at<=discord.utils.utcnow() else ' · 마감 '+discord.utils.format_dt(p.expires_at,'R'))
    return text

class BoardForm(discord.ui.Modal):
    def __init__(self,board,poll):
        super().__init__(title='새 투표 게시' if poll else '건의 등록 · 닉네임과 내용 공개',timeout=600)
        self.board=board
        self.poll_mode=poll
        def add(label,length,default=None,paragraph=False,required=True):
            item=discord.ui.TextInput(label=label,max_length=length,required=required,default=default,
                    style=discord.TextStyle.paragraph if paragraph else discord.TextStyle.short)
            self.add_item(item)
            return item
        self.subject=add('투표 질문' if poll else '건의 제목',300 if poll else 70)
        self.body=add('안내문 (선택)' if poll else '건의 내용 · 제출 즉시 공개',1100,paragraph=True,required=not poll)
        if poll:
            self.answers=add('보기 2~10개 · 한 줄에 하나씩, 각 55자 이내',600,paragraph=True)
            self.hours=add('기간 (시간) · 1, 4, 8, 24, 48, 72, 168 중 선택',3,'168')
            self.multi=add('선택 방식 · 단일 또는 복수',2,'단일')

    async def on_submit(self,i):
        await i.response.defer(ephemeral=True,thinking=True)
        async with self.board.lock:
            board_access(i,self.poll_mode)
            title=self.subject.value.strip()
            body=self.body.value.strip()
            if not title: raise ValueError('제목을 입력하세요.')
            if self.poll_mode:
                mode=self.multi.value.strip()
                if mode not in ('단일','복수'): raise ValueError('단일 또는 복수를 입력하세요.')
                hours=self.hours.value.strip()
                if not hours.isdecimal(): raise ValueError('기간을 시간 단위 숫자로 입력하세요.')
                answers=tuple(a.strip() for a in self.answers.value.splitlines() if a.strip())
                async def approved(_):
                    board_access(i,True)
                    return True
                result=await send_poll393(i.guild,BOARD_KEY,body,title,answers,int(hours),mode=='복수',approved)
            else:
                if not body: raise ValueError('건의 내용을 입력하세요.')
                if not i.permissions.send_messages: raise ValueError('채널에 메시지를 작성할 권한이 필요합니다.')
                now=asyncio.get_running_loop().time()
                if self.board.next_time.get(i.user.id,0)>now: raise ValueError('건의는 1분에 한 번 등록할 수 있습니다.')
                safe=discord.utils.escape_markdown
                content=f'### 📝 {safe(title)}\n작성자 <@{i.user.id}>\n{safe(body)}'
                if size36(content)>2000: raise ValueError('건의 내용을 조금 줄여 주세요.')
                msg=await i.channel.send(content,allowed_mentions=NO_PING,suppress_embeds=True)
                self.board.next_time[i.user.id]=now+60
                result='건의 등록 완료 • '+msg.jump_url
                if i.app_permissions.create_public_threads:
                    try: await msg.create_thread(name=('건의 · '+title)[:70])
                    except discord.HTTPException: result+='\n토론 스레드는 생성되지 않았습니다.'
            await private_reply(i,result)

    async def on_error(self,i,error):
        await board_error(i,error)

SURVEY_ROLES=(STAFF[0],STAFF[1],OFFICERS[0],OFFICERS[1])

def survey_access(i):
    board_access(i)
    d=read()
    for r in i.user.roles:
        if r.name not in SURVEY_ROLES or r.managed: continue
        if d.get(r.name,r.id)!=r.id: continue
        if [x.id for x in i.guild.roles if x.name==r.name]==[r.id]:
            return
    raise ValueError('통합 설문은 대방·운영진·도방·대행수만 만들 수 있습니다.')

class PollBoard(discord.ui.View):
    def __init__(self):
        super().__init__(timeout=None)
        self.lock=asyncio.Lock()
        self.next_time={}

    async def interaction_check(self,i):
        board_access(i)
        if i.message.id!=read().get('boardMessage') or i.message.author.id!=i.guild.me.id:
            raise ValueError('현재 고정한 안내판을 이용하세요.')
        return True

    async def on_error(self,i,error,item):
        await board_error(i,error)

    @discord.ui.button(label='건의 등록',emoji='📝',custom_id='board394:idea',row=0)
    async def idea(self,i,button):
        await i.response.send_modal(BoardForm(self,False))

    @discord.ui.button(label='투표 생성',emoji='🗳️',style=discord.ButtonStyle.primary,custom_id='board394:poll',row=0)
    async def create(self,i,button):
        board_access(i,True)
        await i.response.send_modal(BoardForm(self,True))

    @discord.ui.button(label='통합 설문 생성',emoji='📋',custom_id='board396:new',row=2,style=discord.ButtonStyle.primary)
    async def survey(self,i,button):
        survey_access(i)
        await i.response.send_message('통합 설문 양식을 선택하세요. 이전 작성 내용은 자동으로 불러오지 않습니다.',ephemeral=True,view=SurveyChoice397(self,i.user.id))

    async def listing(self,i,ended):
        await i.response.defer(ephemeral=True,thinking=True)
        rows=[]
        async for m in i.channel.history(limit=300):
            p=m.poll
            if m.author.id!=i.guild.me.id or not p: continue
            done=p.is_finalised() or bool(p.expires_at and p.expires_at<=discord.utils.utcnow())
            if done==ended: rows.append(poll_summary(m))
            if len(rows)>=6: break
        title='종료된 투표' if ended else '진행 중인 투표'
        extra=[f"📋 [{plain396(s['title'][:30])}](https://discord.com/channels/{ID}/{i.channel_id}/{key})" for key,s in sorted(surveys().items(),reverse=True) if s['channel']==i.channel_id and not s.get('removed') and expired(s)==ended][:4]
        text=f'**{title}** · 통합 설문 4개 및 최근 메시지 300개 중 봇 투표 최대 6개\n'
        for row in extra+rows:
            if size36(text+row)>1950: break
            text+=row+'\n'
        await private_reply(i,text if extra or rows else '해당하는 투표가 없습니다.')

    @discord.ui.button(label='진행 중',emoji='📊',custom_id='board394:live',row=1)
    async def live(self,i,button):
        await self.listing(i,False)

    @discord.ui.button(label='종료된 투표',emoji='📋',custom_id='board394:past',row=1)
    async def past(self,i,button):
        await self.listing(i,True)

async def install_board(g,board,confirm):
    c=poll_target393(g,BOARD_KEY)
    d=read()
    if d.get('boardChannel',c.id)!=c.id: raise ValueError('기존 안내판 채널이 다릅니다.')
    if not await confirm('# '+c.name+' 안내판 게시 및 고정\n기존 안내판이 있으면 해당 글만 갱신합니다.\n\n'+BOARD_TEXT): return
    async with board.lock:
        if poll_target393(g,BOARD_KEY).id!=c.id: raise ValueError('채널이 변경되었습니다.')
        d=read()
        msg=None
        if d.get('boardMessage'):
            try: msg=await c.fetch_message(d['boardMessage'])
            except discord.NotFound: pass
        if not msg:
            async for candidate in c.history(limit=100):
                if candidate.author.id==g.me.id and candidate.content==BOARD_TEXT:
                    msg=candidate
                    break
        if msg:
            if msg.author.id!=g.me.id or not msg.content.startswith('# 🗳️ __LOCAL_4__ 상단 건의 및 투표'):
                raise ValueError('기존 메시지가 안내판이 아니므로 갱신을 중단했습니다.')
            msg=await msg.edit(content=BOARD_TEXT,view=board,allowed_mentions=NO_PING)
        else:
            msg=await c.send(BOARD_TEXT,view=board,allowed_mentions=NO_PING)
        d=read()
        d.update(boardChannel=c.id,boardMessage=msg.id)
        save(d)
        if not msg.pinned:
            try: await msg.pin(reason='상단 건의 및 투표 안내판')
            except discord.HTTPException: return '게시 완료 • 고정 실패. 메시지 고정 권한 확인 후 재시도하세요.\n'+msg.jump_url
        return '안내판 게시 및 고정 완료\n'+msg.jump_url

# Discord multi-question surveys. Responses are private, not anonymous to backup administrators.
SURVEY_FILE=Path('surveys.json')
SURVEY_TITLE='신규 상단원 성장 지원 제도'
SURVEY_INTRO='1차는 250레벨 음양사·염력사, 2차는 전설장수 제작용 영혼이 봉인된 호리병 지원입니다. 기간은 가입일 기준이며 2차는 제작 준비를 확인한 뒤 지급하는 안입니다. 다클라 포함 실제 이용자당 단계별 1회 지원합니다.'
SURVEY_FORM="""지원 제도 도입 여부 | 찬성 | 일부 수정 후 찬성 | 반대 | 판단 보류
지원품 지급 시기 | 1차 즉시 / 2차 7일 후 | 1차 7일 후 / 2차 14일 후 | 1차 7일 후 / 2차 30일 후 | 1차 14일 후 / 2차 30일 후 | 육성 진행도에 따라 지급
지원 물품 구성 | 250 음양사·염력사 중 1기 + 호리병 4개 | 250 음양사·염력사 중 1기 + 호리병 2개 | 두 용병 모두 + 호리병 4개 | 두 용병 중 1기만 지원 | 기타 (건의 등록)"""
SURVEY_PREFIX='📋 **통합 설문**'
SURVEY_PRIVACY='계정당 1회 · 마감 전 수정 가능 · 공개 결과는 집계만 표시합니다. 계정 구분값과 응답은 봇 PC에 저장하며 동기화 시 비공개 백업에도 남습니다.'

def surveys():
    return json.loads(SURVEY_FILE.read_text('utf8')) if SURVEY_FILE.exists() else {}

def write_survey(key,s):
    db=surveys()
    db[key]=s
    atomic_write(SURVEY_FILE,canonical(db))

def parse_survey(title,body,form,hours):
    if not title.strip() or hours not in ('1','4','8','24','48','72','168'):
        raise ValueError('제목과 기간을 확인하세요.')
    if re.search(r'github_pat_|gh[pousr]_|-----BEGIN |[\w-]{22,}\.[\w-]{6,}\.[\w-]{24,}',title+body+form):
        raise ValueError('인증 정보로 보이는 내용은 게시할 수 없습니다.')
    questions=[]
    for line in form.splitlines():
        if not line.strip(): continue
        parts=[x.strip() for x in line.split('|')]
        if not 3<=len(parts)<=11 or any(not v or size36(v)>70 for v in parts):
            raise ValueError('문항마다 질문 | 보기1 | 보기2 형식으로 보기를 2~10개 입력하세요. 항목당 70자까지 가능합니다.')
        if len(set(v.casefold() for v in parts[1:]))!=len(parts)-1:
            raise ValueError('중복된 보기를 수정하세요.')
        questions.append(parts)
    if not 2<=len(questions)<=3 or len(set(q[0] for q in questions))!=len(questions):
        raise ValueError('서로 다른 질문을 2~3줄 입력하세요.')
    s=dict(title=title.strip(),body=body.strip(),questions=questions,hours=int(hours),votes={},salt=uuid.uuid4().hex)
    if size36(survey_results(s)) + 50*sum(len(q) for q in questions)>3800:
        raise ValueError('결과 표시를 위해 보기 수나 길이를 줄여 주세요.')
    return s

def expired(s): return time.time()>=s['end']
def voter(s,uid): return digest([s['salt'],str(uid)])
def skip_allowed(s): return '반대' in s['questions'][0][1:]
def accept_vote(s,uid,values):
    if expired(s): raise ValueError('마감된 설문입니다.')
    if len(values)!=len(s['questions']): raise ValueError('문항이 변경되었습니다.')
    for j,(q,v) in enumerate(zip(s['questions'],values)):
        if j and v is None and s['questions'][0][1+values[0]]=='반대': continue
        if type(v)!=int or not 0<=v<len(q)-1: raise ValueError(f'{j+1}번 문항을 선택하세요.')
    s['votes'][voter(s,uid)]=list(values)

def plain396(t): return discord.utils.escape_markdown(discord.utils.escape_mentions(t))
def survey_results(s):
    if 'result' in s: return s['result']
    lines=[f"**{plain396(s['title'])}** · 참여 {len(s['votes'])}명"]
    for j,(q,*opts) in enumerate(s['questions']):
        vals=[v[j] for v in s['votes'].values() if v[j] is not None]
        counts=[vals.count(n) for n in range(len(opts))]
        lines.append(f"\n**{j+1}. {plain396(q)}** · 응답 {len(vals)}명")
        for opt,n in zip(opts,counts):
            badge='🏆 ' if n and n==max(counts) else ''
            lines.append(f"{badge}{plain396(opt)} — {n}표 ({100*n/max(1,len(vals)):.1f}%)")
    return '\n'.join(lines)

def survey_text(s):
    txt=f"{SURVEY_PREFIX} · {plain396(s['title'])}\n{plain396(s['body'])}\n"
    txt+='\n'.join(f"{n}. {plain396(q[0])}" for n,q in enumerate(s['questions'],1))
    if skip_allowed(s): txt+='\n첫 문항에서 반대 선택 시 이후 문항은 선택 사항입니다.'
    if 'end' in s:
        txt+=f"\n마감 <t:{s['end']}:f> · {s['hours']}시간 · 참여 {len(s['votes'])}명"
    return txt+'\n'+SURVEY_PRIVACY

def get_survey(i,key):
    board_access(i)
    s=surveys().get(key)
    if not s or s['channel']!=i.channel_id: raise ValueError('설문 데이터가 없습니다. 봇 PC 동기화를 확인하세요.')
    return s

class SurveyBase(discord.ui.View):
    async def on_error(self,i,error,item): await board_error(i,error)

class Vote396(SurveyBase):
    def __init__(self,s,key,uid):
        super().__init__(timeout=600)
        self.key=key
        self.uid=uid
        self.prev=s['votes'].get(voter(s,uid))
        self.values=list(self.prev or [None]*len(s['questions']))
        for j,(q,*opts) in enumerate(s['questions']):
            choices=[discord.SelectOption(label=a,value=str(n),default=n==self.values[j]) for n,a in enumerate(opts)]
            if j and skip_allowed(s): choices.append(discord.SelectOption(label='건너뛰기 (반대 선택 시)',value='skip'))
            pick=discord.ui.Select(placeholder=f'{j+1}. {q}',options=choices,row=j)
            async def choose(i,index=j,menu=pick):
                val=menu.values[0]
                self.values[index]=None if val=='skip' else int(val)
                await i.response.defer()
            pick.callback=choose
            self.add_item(pick)

    async def interaction_check(self,i): return i.user.id==self.uid

    @discord.ui.button(label='최종 제출',style=discord.ButtonStyle.success,row=3)
    async def submit(self,i,button):
        s=get_survey(i,self.key)
        if s['votes'].get(voter(s,i.user.id))!=self.prev:
            raise ValueError('다른 창에서 수정했습니다. 참여 화면을 다시 여세요.')
        accept_vote(s,i.user.id,self.values)
        write_survey(self.key,s)
        self.stop()
        await i.response.edit_message(content='응답을 저장했습니다. 마감 전까지 참여 버튼으로 수정할 수 있습니다.',view=None)

    @discord.ui.button(label='취소',row=3)
    async def cancel(self,i,button):
        self.stop()
        await i.response.edit_message(content='변경하지 않았습니다.',view=None)

class SurveyButtons(SurveyBase):
    def __init__(self): super().__init__(timeout=None)

    @discord.ui.button(label='참여·수정',emoji='🗳️',custom_id='survey396:vote',style=discord.ButtonStyle.primary)
    async def vote(self,i,button):
        key=str(i.message.id)
        s=get_survey(i,key)
        if expired(s): raise ValueError('설문이 종료되었습니다. 결과 확인을 이용하세요.')
        lines=[f'{j}. {plain396(q[0])}' for j,q in enumerate(s['questions'],1)]
        await i.response.send_message('**내 응답** · 각 항목을 선택한 후 최종 제출하세요.\n'+'\n'.join(lines),ephemeral=True,view=Vote396(s,key,i.user.id),allowed_mentions=NO_PING)

    @discord.ui.button(label='결과 확인',emoji='📊',custom_id='survey396:results')
    async def results(self,i,button):
        s=get_survey(i,str(i.message.id))
        await private_reply(i,('최종 결과' if expired(s) else '현재 집계')+'\n'+survey_results(s))

class Confirm396(SurveyBase):
    def __init__(self,s,board,uid):
        super().__init__(timeout=300)
        self.s,self.board,self.uid=s,board,uid
        self.sent=False

    @discord.ui.button(label='통합 설문 게시',style=discord.ButtonStyle.success)
    async def publish(self,i,button):
        if i.user.id!=self.uid: raise ValueError('작성자만 게시할 수 있습니다.')
        await i.response.defer()
        async with self.board.lock:
            survey_access(i)
            s=self.s
            if self.sent or any(x['title']==s['title'] and not expired(x) for x in surveys().values()):
                raise ValueError('이미 게시했거나 같은 제목의 설문이 진행 중입니다.')
            s.update(end=int(time.time())+s['hours']*3600,channel=i.channel_id)
            msg=await i.channel.send(survey_text(s),allowed_mentions=NO_PING,view=SurveyButtons())
            self.sent=True
            try: write_survey(str(msg.id),s)
            except Exception:
                await msg.edit(content='저장 실패로 설문을 취소했습니다.',view=None)
                raise
            self.stop()
            await i.edit_original_response(content='게시 완료 • '+msg.jump_url,view=None)

    @discord.ui.button(label='취소')
    async def cancel(self,i,button):
        self.stop()
        await i.response.edit_message(content='게시하지 않았습니다.',view=None)

class SurveyChoice397(SurveyBase):
    def __init__(self,board,uid):
        super().__init__(timeout=300)
        self.board,self.uid=board,uid

    async def open_form(self,i,example):
        if self.uid!=i.user.id: raise ValueError('본인의 작성 메뉴를 이용하세요.')
        survey_access(i)
        await i.response.send_modal(SurveyForm(self.board,example))

    @discord.ui.button(label='빈 설문 만들기',style=discord.ButtonStyle.primary)
    async def blank(self,i,button):
        await self.open_form(i,False)

    @discord.ui.button(label='신규 상단원 지원 예시')
    async def example(self,i,button):
        await self.open_form(i,True)

class SurveyForm(discord.ui.Modal,title='통합 설문 만들기'):
    def __init__(self,board,example=False):
        super().__init__(timeout=900)
        self.board=board
        self.title_box=discord.ui.TextInput(label='제목',default=SURVEY_TITLE if example else None,max_length=70)
        self.intro=discord.ui.TextInput(label='안내문',default=SURVEY_INTRO if example else None,style=discord.TextStyle.paragraph,required=False,max_length=400)
        self.items=discord.ui.TextInput(label='2~3줄 · 질문 | 보기1 | 보기2',placeholder='진행 요일 | 토요일 | 일요일\n시작 시간 | 오후 7시 | 오후 9시',default=SURVEY_FORM if example else None,style=discord.TextStyle.paragraph,max_length=900)
        self.hours=discord.ui.TextInput(label='시간 · 1, 4, 8, 24, 48, 72, 168',default='48',max_length=3)
        for item in (self.title_box,self.intro,self.items,self.hours): self.add_item(item)
    async def on_error(self,i,error): await board_error(i,error)
    async def on_submit(self,i):
        survey_access(i)
        s=parse_survey(self.title_box.value,self.intro.value,self.items.value,self.hours.value.strip())
        preview=survey_text(s)+f"\n기간 {s['hours']}시간\n"+'\n'.join(f"{j}. "+' / '.join(plain396(o) for o in q[1:]) for j,q in enumerate(s['questions'],1))
        if size36(preview)>1950 or size36(survey_results(s))+300>1950: raise ValueError('안내문이나 선택지를 줄여 주세요.')
        await i.response.send_message(preview,ephemeral=True,view=Confirm396(s,self.board,i.user.id),allowed_mentions=NO_PING)

async def finish_surveys(client):
    for key,s in surveys().items():
        if s.get('done') or (not expired(s) and s.get('shown',0)==len(s['votes'])): continue
        c=client.get_channel(s['channel'])
        if not c or c.guild.id!=ID: continue
        try:
            msg=await c.fetch_message(int(key))
            if msg.author.id!=c.guild.me.id or not msg.content.startswith(SURVEY_PREFIX): continue
            s=surveys()[key]
            if not expired(s):
                count=len(s['votes'])
                await msg.edit(content=survey_text(s),allowed_mentions=NO_PING)
                fresh=surveys()[key]
                fresh['shown']=count
                write_survey(key,fresh)
                continue
            result=survey_results(s)
            await msg.edit(content=SURVEY_PREFIX+' · 마감\n'+result,view=Closed396(),allowed_mentions=NO_PING)
            s.update(done=True,result=result,votes={})
            write_survey(key,s)
        except discord.NotFound:
            s=surveys()[key]
            s.update(done=True,removed=True,result=survey_results(s),votes={})
            write_survey(key,s)
        except discord.HTTPException: continue

class Closed396(SurveyButtons):
    def __init__(self):
        super().__init__()
        self.vote.disabled=True

NOTICE398=('공지사항','상단규칙')
WRITE398=('send_messages','send_messages_in_threads','create_public_threads','create_private_threads')
def norm398(s): return re.sub('[^가-힣A-Za-z0-9]','',s).lower()
def bits398(ov):
    return sorted((t.id,*[p.value for p in o.pair()]) for t,o in ov.items())
async def plan398(g,logs=False):
    if not g.me: raise ValueError('봇 멤버 정보를 확인할 수 없습니다.')
    trusted=[] if logs else [known(g,n) for n in STAFF[:2]]
    channels=await g.fetch_channels()
    categories=('management운영진전용','운영진전용','management') if logs else ('information상단안내','상단안내','information')
    cats=[c.id for c in channels if isinstance(c,discord.CategoryChannel) and norm398(c.name) in categories]
    if len(cats)!=1: raise ValueError(('운영진 전용' if logs else '상단 안내')+' 카테고리가 없거나 중복됩니다.')
    rows=[]
    for name in (('서버로그',) if logs else NOTICE398):
        found=[c for c in channels if isinstance(c,discord.TextChannel) and c.category_id==cats[0] and norm398(c.name)==name]
        if len(found)!=1 or read().get('channel:'+name,found[0].id)!=found[0].id:
            raise ValueError(name+' 채널 이름·중복·저장 ID를 확인하세요.')
        c=found[0]
        ov=c.overwrites
        before=bits398(ov)
        if before!=sorted((o.id,o.allow,o.deny) for o in c._overwrites) or any(not isinstance(t,(discord.Role,discord.Member)) for t in ov):
            raise ValueError(name+' 권한 대상 일부를 확인할 수 없습니다. 멤버 조회 설정을 확인하세요.')
        for t in [g.default_role,*trusted,g.me]: ov.setdefault(t,discord.PermissionOverwrite())
        for t,o in list(ov.items()):
            for flag in WRITE398:
                if t==g.default_role: setattr(o,flag,False)
                elif t in trusted: setattr(o,flag,True)
                elif t==g.me: setattr(o,flag,flag=='send_messages')
                elif getattr(o,flag) is True: setattr(o,flag,None)
            if o.is_empty(): del ov[t]
        if logs: ov[g.me].view_channel=True
        after=bits398(ov)
        p=c.permissions_for(g.me)
        if before!=after and not (p.view_channel and p.manage_roles and p.manage_channels):
            raise ValueError(name+' 봇의 채널 보기·채널 관리·역할 관리 권한을 확인하세요.')
        rows.append((c,ov,before,after))
    return rows

async def restrict398(g,confirm,logs=False):
    label='서버로그' if logs else '공지사항·상단규칙'
    rule='현재 봇만 게시 허용, 다른 멤버의 글·스레드 작성 차단' if logs else '대방·운영진만 글과 스레드 작성 허용, 현재 봇은 게시 허용'
    rows=await plan398(g,logs)
    signature=lambda rs:[(c.id,c.category_id,b,a) for c,_,b,a in rs]
    changed=[c.name for c,_,b,a in rows if b!=a]
    if not changed: return label+' 이미 쓰기 제한이 설정되어 있습니다.'
    if not await confirm('작성 제한 • '+', '.join(changed)+'\n'+rule+'\n다른 역할·개인의 별도 쓰기 허용 해제, 개인별 거부 유지\n보기·기록 권한 유지, 카테고리 권한 동기화가 풀릴 수 있습니다.\n서버 소유자·관리자는 제한되지 않습니다.'): return
    fresh=await plan398(g,logs)
    if signature(rows)!=signature(fresh): raise ValueError('권한 변경 감지 • 다시 점검하세요.')
    Path('permissions-'+datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')+'.json').write_text(json.dumps(signature(fresh)),'utf8')
    done=[]
    try:
        for c,ov,b,a in fresh:
            if b==a: continue
            result=await c.edit(overwrites=ov,reason=label+' 작성 권한 제한')
            if bits398(result.overwrites)!=a: raise ValueError(c.name+' 변경 결과 불일치')
            done.append(c.name)
            record(label+' 작성 제한',c.id,b,a)
        if any(b!=a for _,_,b,a in await plan398(g,logs)): raise ValueError('재조회 결과 불일치')
    except (ValueError,discord.HTTPException,OSError) as e:
        raise ValueError('적용 확인된 채널 '+(', '.join(done) or '없음')+' • 전체 재점검 필요\n'+str(e)) from e
    return label+' 쓰기 권한 설정 및 재조회 완료'

async def audit398(g):
    cs=await g.fetch_channels()
    cats={c.id:c for c in cs if isinstance(c,discord.CategoryChannel)}
    people=[m for m in g.members if not m.bot]
    roles=[r for r in g.roles if not r.managed and r!=g.default_role]
    rows=[]
    for c in sorted(cs,key=lambda c:(getattr(cats.get(c.category_id),'position',-1),c.position)):
        if isinstance(c,discord.CategoryChannel): continue
        cat=getattr(cats.get(c.category_id),'name','미분류')
        voice=isinstance(c,(discord.VoiceChannel,discord.StageChannel))
        labels=('채널 보기','접속','발언') if voice else ('채널 보기','기존 글 읽기','글쓰기','스레드 답글')
        def status(t):
            p=c.permissions_for(t)
            v=p.view_channel
            if voice: return v,v and p.connect,v and p.connect and p.speak
            pair=(v and p.send_messages,v and p.send_messages_in_threads)
            return (v,v and p.read_message_history,*pair)
        def explain(flags):
            return '   ·   '.join(k+(' 가능' if b else ' 차단') for k,b in zip(labels,flags))
        base=status(g.default_role)
        actual=[(m,status(m)) for m in people]
        counts=[sum(s[i] for _,s in actual) for i in range(len(labels))]
        def count(n):
            if not people: return '조회 불가'
            return f'전원 {n}명' if n==len(people) else f'{n}명'
        notes=[]
        notice=not voice and norm398(c.name) in NOTICE398 and norm398(cat) in ('information상단안내','상단안내','information')
        if notice:
            if any(base[-2:]): notes.append('기본 권한으로 글 또는 답글 작성 가능')
            for r in roles:
                if r.permissions.administrator: continue
                if r.name not in STAFF[:2] and any(status(r)[-2:]): notes.append(r.name+' 역할로 작성 가능')
            for name in STAFF[:2]:
                matches=[r for r in roles if r.name==name]
                if len(matches)!=1 or not status(matches[0])[-2]: notes.append(name+' 역할 또는 글쓰기 권한 확인 필요')
            for m,s in actual:
                if m.id==g.owner_id or m.guild_permissions.administrator: continue
                staff=any(r.name in STAFF[:2] for r in m.roles)
                if not staff and any(s[-2:]): notes.append(m.display_name+' 님은 직책 없이 작성 가능')
                if staff and not s[-2]: notes.append(m.display_name+' 님은 직책이 있지만 작성 불가')
            if people and counts[1]<len(people): notes.append('기존 글을 읽지 못하는 멤버가 있습니다.')
        if norm398(cat) in ('management운영진전용','personal개인공간') and base[0]:
            notes.append('비공개 구역이 기본 권한으로 보입니다.')
        logroom=norm398(c.name)=='서버로그' and isinstance(c,discord.TextChannel)
        if logroom:
            if not status(g.me)[-2]: notes.append('상단 관리 봇 게시 불가')
            if any(base[-2:]) or any(t!=g.me and any(getattr(o,f) is True for f in WRITE398) for t,o in c.overwrites.items()):
                notes.append('현재 봇 이외의 작성 허용 설정 확인 필요')
        lines=['확인 필요 • '+n for n in notes]
        if logroom:
            lines.append('서버 소유자·관리자는 제한 예외입니다. 기존 웹훅은 별도입니다.')
            lines.append('봇 감사 로그 보기 '+('가능' if g.me.guild_permissions.view_audit_log else '차단'))
        if notice: lines.append('작성 대상은 대방·운영진입니다. 서버 소유자와 관리자는 예외입니다.')
        if isinstance(c,discord.StageChannel): lines.append('무대 발언은 실제 발표자 지정 상태에 따라 달라집니다.')
        lines+=['','멤버별 실제 권한  ·  봇 제외']
        for i,k in enumerate(labels):
            names=[m.display_name for m,s in actual if s[i]]
            lines.append(k+' 가능   '+count(len(names))+('  —  '+', '.join(names) if names and len(names)<len(people) else ''))
        lines+=['','역할별 권한  ·  각 역할을 단독으로 가졌을 때','기본 권한    '+explain(base)]
        groups={}
        for r in roles:
            groups.setdefault(status(r),[]).append(r.name+(' (관리자)' if r.permissions.administrator else ''))
        for flags,names in groups.items(): lines.append(', '.join(names)+'\n    '+explain(flags))
        lines+=['','상단 관리 봇    '+explain(status(g.me))]
        if any(not isinstance(t,discord.Role) and t.id!=g.me.id for t in c.overwrites):
            lines.append('개인별로 별도 권한이 설정된 채널입니다.')
        verdict='봇 전용·공개' if logroom and notes==['비공개 구역이 기본 권한으로 보입니다.'] else '확인 필요' if notes else '봇 전용' if logroom else ('직책 제한' if notice else ('기본 허용' if base[-2] else '기본 차단'))
        rows.append((voice,cat,c.name,[count(n) for n in counts],verdict,'\n'.join(lines)))
    return len(people),g.chunked,rows

async def invite310(g):
    channels=[c for c in await g.fetch_channels() if not isinstance(c,discord.CategoryChannel)]
    def places(t):
        result=[]
        for c in channels:
            p=c.permissions_for(t)
            if p.view_channel and p.create_instant_invite: result.append(c.name)
        return result
    def summary(names):
        return ('가능 • '+str(len(names))+'곳  '+', '.join(names)) if names else '가능한 채널 없음'
    lines=['초대 코드 생성 권한 점검  ·  설정 변경 없음',
           '채널 보기와 초대 만들기 권한을 함께 확인합니다. 실제 초대 링크는 생성하지 않습니다.',
           '멤버 목록 전체 조회' if g.chunked else '일부 멤버만 조회됨 • 서버 멤버 인텐트 확인 필요',
           '', '지정 직책  ·  해당 역할만 가졌을 때']
    trusted=set()
    for name in STAFF[:4]:
        found=[r for r in g.roles if not r.managed and norm398(r.name)==norm398(name)]
        if len(found)!=1:
            lines.append(name+'   역할 없음 또는 중복 • 확인 필요')
            continue
        r=found[0]
        trusted.add(r.id)
        lines.append(r.name+'   '+summary(places(r)))
    lines+=['','기본 권한 및 그 외 초대 가능 역할']
    for r in g.roles:
        if r.id in trusted: continue
        names=places(r)
        if names or r==g.default_role: lines.append(r.name+'   '+summary(names))
    sections=[[],[],[],[]]
    for m in g.members:
        if m.bot: continue
        names=places(m)
        staff=any(r.id in trusted for r in m.roles)
        admin=m.id==g.owner_id or m.guild_permissions.administrator
        idx=3 if admin else 0 if staff and names else 1 if staff else 2 if names else None
        if idx is not None: sections[idx].append(m.display_name+'   '+summary(names))
    for title,items in zip(['지정 직책 중 초대 가능','지정 직책이지만 초대 불가','지정 직책 없이 초대 가능','서버 소유자·관리자 예외'],sections):
        lines+=['',title+'  '+str(len(items))+'명',*items]
    return '\n'.join(lines)

LOG4=Path('serverlog4.local')
AID4=Path('aid4.json')
def aid4():
    return json.loads(AID4.read_text('utf8')) if AID4.exists() else []
def issue4(uid,stage,item,ticket=None,meta=None):
    with desk_lock:
        if any(r['uid']==uid and r['stage']==stage and r['status'] in OPEN49 and r['id']!=ticket for r in desk49()['records']):
            raise ValueError('접수된 신청이 있습니다. 지원 관리에서 처리하세요.')
        return _issue49(uid,stage,item,ticket,meta)
def _issue49(uid,stage,item,ticket,meta):
    rows=aid4()
    if not uid.isdecimal() or stage not in (*STAGES,'상시') or not 0<len(item.strip())<=120:
        raise ValueError('대상과 지원품을 확인하세요.')
    if stage!='상시' and any(r['uid']==uid and r['stage']==stage for r in rows):
        raise ValueError('이미 지급한 단계입니다. 기존 기록을 확인하세요.')
    rows.append(dict(uid=uid,stage=stage,item=item.strip(),date=datetime.datetime.now().isoformat(timespec='minutes')))
    if meta:
        rows[-1].update(receipt=uuid.uuid4().hex,public=meta,posted=0)
    if ticket: rows[-1]["ticket"]=ticket
    atomic_write(AID4,canonical(rows))
def profiles4(g):
    now=discord.utils.utcnow()
    result={}
    for member in g.members:
        if member.bot: continue
        days=(now-member.joined_at).days if member.joined_at else None
        ranks=[r.name for r in titles(member)]
        result[str(member.id)]=(member.display_name,member.joined_at.astimezone().strftime('%Y-%m-%d') if member.joined_at else '미확인',days,
            days is not None and days>=14 and ranks==[TRAINEE],any(r in STAFF[:4] for r in ranks))
    return result
def logroom4(g):
    rooms=[c for c in g.text_channels if norm398(c.name)=='서버로그' and c.category and norm398(c.category.name) in ('management운영진전용','운영진전용','management')]
    if len(rooms)!=1: raise ValueError('운영진 전용 카테고리의 서버로그 채널 이름과 중복 여부를 확인하세요.')
    c=rooms[0]
    p=c.permissions_for(g.me)
    if not (p.view_channel and p.send_messages): raise ValueError('서버로그에서 봇의 보기·쓰기 권한이 필요합니다.')
    if c.permissions_for(g.default_role).view_channel: raise ValueError('서버로그가 전체 공개입니다. 운영진 전용 권한을 먼저 확인하세요.')
    return c
def diagnostics4(g):
    notes=[]
    try:
        room=logroom4(g)
        if room.permissions_for(g.default_role).send_messages or any(t!=g.me and any(getattr(o,f) is True for f in WRITE398) for t,o in room.overwrites.items()):
            notes.append('서버로그 작성 예외 확인')
        if LOG4.exists() and LOG4.read_text().strip()!=str(room.id): notes.append('서버로그 대상 변경 • 다시 설정 필요')
    except ValueError as e: notes.append(str(e))
    for c in g.text_channels:
        if norm398(c.name) in NOTICE398 and c.permissions_for(g.default_role).send_messages: notes.append(c.name+' 기본 쓰기 허용')
    if not g.me.guild_permissions.view_audit_log: notes.append('감사 로그 보기 미허용')
    return notes
def results4():
    lines=[]
    for s in reversed(list(surveys().values())):
        if s.get('removed'): continue
        lines+=['마감' if expired(s) else '진행 중',survey_results(s).replace('**',''),'']
    return '\n'.join(lines) or '등록된 통합 설문이 없습니다.'
def months4(joined,today=None):
    import calendar
    d=datetime.date.fromisoformat(joined)
    year,month=divmod(d.year*12+d.month-1+3,12)
    return (today or datetime.date.today())>=datetime.date(year,month+1,min(d.day,calendar.monthrange(year,month+1)[1]))
async def native4(g):
    lines=[]
    for key in (BOARD_KEY,'공지사항'):
        lines.append('■ '+key)
        rooms=[c for c in g.text_channels if norm398(c.name)==key]
        if len(rooms)!=1:
            lines.append('채널 이름 또는 중복 확인')
            continue
        c=rooms[0]
        perms=c.permissions_for(g.me)
        if not perms.view_channel or not perms.read_message_history:
            lines.append('채널 보기와 기록 읽기 권한 확인')
            continue
        start=len(lines)
        try:
            async for msg in c.history(limit=300):
                p=msg.poll
                if not p: continue
                lines.append(('마감' if p.is_finalised() else '진행 또는 집계 중')+'  '+p.question)
                total=sum(a.vote_count or 0 for a in p.answers)
                for a in p.answers:
                    n=a.vote_count or 0
                    lines.append(f'{a.text} — {n}표 ({100*n/max(1,total):.1f}%)')
                lines.append('')
        except discord.HTTPException: lines.append('기록 조회 실패 • 다시 시도하세요.')
        if len(lines)==start: lines.append('최근 300개 메시지에서 조회된 일반 투표가 없습니다.')
    return '\n'.join(lines)

# Support desk. Application data is separate from the existing paid ledger.
import threading
desk_lock=threading.RLock()
DESK=Path('support49.json')
STAGES=('1차','2차','3차')
OPEN49=('접수','검토 중','지급 예정')
DEFAULT49=[dict(enabled=False,days=0,items=['영웅의 영혼석 20개 + 손자병법 3개'],prior=False),
           dict(enabled=False,days=3,items=['250레벨 음양사 1기','250레벨 염력사 1기'],prior=False),
           dict(enabled=False,days=7,items=['철괴리의 호리병 40개','영혼이 봉인된 호리병 2개'],prior=False)]
def rules49(raw):
    if not isinstance(raw,list) or len(raw) not in (2,3): raise ValueError('지원 단계 확인 필요')
    if len(raw)==2: raw.append(json.loads(json.dumps(DEFAULT49[2])))
    for j,r in enumerate(raw):
        if type(r['days'])!=int or not 0<=r['days']<=3650: raise ValueError('가입 조건은 0~3650일로 입력하세요.')
        if not isinstance(r['items'],list) or not 1<=len(r['items'])<=10 or len(set(r['items']))!=len(r['items']) or any(not isinstance(v,str) or not v.strip() or len(v)>60 or '\n' in v for v in r['items']):
            raise ValueError('단계별로 중복 없이 1~10개 품목을 입력하세요. 품목당 최대 60자입니다.')
        if type(r['enabled'])!=bool or type(r['prior'])!=bool or (not j and r['prior']): raise ValueError('선행 지급 조건 오류')
    return raw
def desk49():
    d=json.loads(DESK.read_text('utf8')) if DESK.exists() else dict(rules=json.loads(json.dumps(DEFAULT49)),records=[],ids={})
    rules49(d['rules'])
    settled={a.get('ticket') for a in aid4()}
    for r in d['records']:
        if r['id'] in settled: r['status']='지급 완료'
    return d
def store49(d):
    atomic_write(DESK,canonical(d))
def key49(uid,j): return str(uid),STAGES[j]
def eligible49(d,m,j):
    r=d['rules'][j]
    if not r['enabled']: raise ValueError('현재 해당 단계는 접수하지 않습니다.')
    if m.bot or not m.joined_at: raise ValueError('가입 정보를 확인할 수 없습니다.')
    days=(discord.utils.utcnow()-m.joined_at).days
    if days<r['days']: raise ValueError(f"가입 후 {r['days']}일 경과 시 신청 가능합니다. 현재 {days}일 경과했습니다.")
    paid={(a['uid'],a['stage']) for a in aid4()}
    if key49(m.id,j) in paid: raise ValueError('이미 지급된 단계입니다.')
    if r['prior'] and key49(m.id,0) not in paid: raise ValueError('1차 지급 완료 후 신청하세요.')
    if any((a['uid'],a['stage'])==key49(m.id,j) and a['status'] in OPEN49 for a in d['records']): raise ValueError('진행 중인 신청이 있습니다. 내 신청 현황을 확인하세요.')
    return r
def stamp49(): return datetime.datetime.now().isoformat(timespec='minutes')
def submit49(m,j,rule,item,char,reason):
    with desk_lock:
        d=desk49()
        if eligible49(d,m,j)!=rule or item not in rule['items']: raise ValueError('지원 조건이 변경되었습니다. 다시 신청하세요.')
        if not char.strip() or len(char)>32 or len(reason)>200: raise ValueError('캐릭터명과 신청 사유를 확인하세요.')
        if re.search(r'github_pat_|gh[pousr]_[a-zA-Z0-9]{15}|[\w-]{22,}\.[\w-]{6,}\.[\w-]{24,}|-----BEGIN .*PRIVATE KEY',char+' '+reason+' '+m.display_name): raise ValueError('인증 정보로 보이는 문자열을 제거하세요.')
        row=dict(id=uuid.uuid4().hex,uid=str(m.id),name=m.display_name,char=char.strip(),reason=reason.strip(),stage=STAGES[j],item=item,joined=m.joined_at.astimezone().date().isoformat(),status='접수',date=stamp49(),changed=stamp49(),rule=rule)
        d['records'].append(row)
        store49(d)
        return row
def change49(ticket,state,uid=None,meta=None):
    with desk_lock:
        d=desk49()
        row=next((r for r in d['records'] if r['id']==ticket),None)
        if not row or row['status'] not in OPEN49: raise ValueError('이미 처리된 신청입니다.')
        if uid is not None and (row['uid']!=str(uid) or state!='취소'): raise ValueError('본인의 신청만 취소할 수 있습니다.')
        if state not in {'접수':['검토 중','지급 예정','반려','취소'],'검토 중':['지급 예정','반려','취소'],'지급 예정':['지급 완료','반려']}[row['status']]: raise ValueError('현재 단계에서는 처리할 수 없습니다. 승인 후 지급 완료를 선택하세요.')
        if state=='지급 완료': issue4(row['uid'],row['stage'],row['item'],ticket,meta)
        row.update(status=state,changed=stamp49())
        store49(d)
        return row
def access49(i):
    d=desk49()
    if i.guild_id!=ID or i.channel_id!=d['ids'].get('지원신청') or not i.permissions.view_channel: raise ValueError('지원신청 채널을 확인하세요.')
    return d
class Form49(discord.ui.Modal,title='신규 상단원 지원 신청'):
    def __init__(self,j,rule,item):
        super().__init__(timeout=300)
        self.j,self.rule,self.item=j,rule,item
        self.char=discord.ui.TextInput(label=STAGES[j]+' · 거상 캐릭터명',placeholder=item,max_length=32)
        self.reason=discord.ui.TextInput(label='신청 사유 (선택) · 개인정보 입력 금지',required=False,max_length=200)
        self.add_item(self.char)
        self.add_item(self.reason)
    async def on_submit(self,i):
        access49(i)
        submit49(i.user,self.j,self.rule,self.item,self.char.value,self.reason.value)
        await private_reply(i,'접수 완료 • '+self.item+'\n내 신청 현황에서 진행 상황을 확인하세요.')
    async def on_error(self,i,e): await board_error(i,e)
class Select49(discord.ui.View):
    def __init__(self,j,rule):
        super().__init__(timeout=180)
        select=discord.ui.Select(placeholder='희망 지원품 선택',options=[discord.SelectOption(label=item,value=str(n)) for n,item in enumerate(rule['items'])])
        async def choose(i):
            if eligible49(access49(i),i.user,j)!=rule: raise ValueError('지원 조건이 바뀌었습니다. 다시 신청하세요.')
            await i.response.send_modal(Form49(j,rule,rule['items'][int(select.values[0])]))
        select.callback=choose
        self.add_item(select)
    async def on_error(self,i,e,item): await board_error(i,e)
class Cancel49(discord.ui.View):
    def __init__(self,rows):
        super().__init__(timeout=120)
        for row in rows:
            b=discord.ui.Button(label=row['stage']+' 신청 취소',style=discord.ButtonStyle.danger)
            async def cancel(i,t=row['id']):
                access49(i)
                change49(t,'취소',i.user.id)
                await i.response.edit_message(content='취소 완료 • 내 신청 현황을 다시 확인하세요.',view=None)
            b.callback=cancel
            self.add_item(b)
    async def on_error(self,i,e,item): await board_error(i,e)
class Center49(discord.ui.View):
    def __init__(self):
        super().__init__(timeout=None)
    async def interaction_check(self,i):
        if i.message.id!=access49(i)['ids'].get('board'): raise ValueError('현재 지원신청 안내판을 이용하세요.')
        return True
    async def start(self,i,j):
        r=eligible49(access49(i),i.user,j)
        await i.response.send_message('희망 품목을 고른 뒤 캐릭터명을 작성해 주세요.',view=Select49(j,r),ephemeral=True)
    @discord.ui.button(label='1차 지원 신청',custom_id='center49:first',style=discord.ButtonStyle.primary)
    async def first(self,i,b): await self.start(i,0)
    @discord.ui.button(label='2차 지원 신청',custom_id='center49:second',style=discord.ButtonStyle.primary)
    async def second(self,i,b): await self.start(i,1)
    @discord.ui.button(label='3차 지원 신청',custom_id='center49:third',style=discord.ButtonStyle.primary)
    async def third(self,i,b): await self.start(i,2)
    @discord.ui.button(label='내 신청 현황',custom_id='center49:status')
    async def status(self,i,b):
        rows=[r for r in access49(i)['records'] if r['uid']==str(i.user.id)]
        paid=[a for a in aid4() if a['uid']==str(i.user.id)]
        lines=[r['stage']+' · '+r['status']+' · '+r['item'] for r in rows[-6:]]
        lines+=['지급 기록 · '+a['stage']+' · '+a['item'] for a in paid[-6:] if not a.get('ticket')]
        await i.response.send_message('\n'.join(lines) or '신청 내역이 없습니다.',ephemeral=True,view=Cancel49([r for r in rows if r['status'] in OPEN49[:2]]),allowed_mentions=NO_PING)
    async def on_error(self,i,e,item): await board_error(i,e)

def guide49(rules):
    lines=['# 🎁 상단 성장 지원센터','디스코드 서버 가입일 기준입니다. 운영진 확인 후 게임에서 지급합니다. 다클라·부계정 중복 신청은 금지합니다.']
    for j,r in enumerate(rules):
        lines.append('### '+STAGES[j]+(' · 접수 중' if r['enabled'] else ' · 접수 중지'))
        if r['enabled']:
            lines.append('가입 후 '+str(r['days'])+'일 경과'+(' · 1차 지급 완료 필요' if r['prior'] else ''))
            lines.extend('• '+v for v in r['items'])
    lines.append('지원신청 채널에서 신청하고 내 신청 현황을 확인하세요.')
    msg='\n'.join(lines)
    if size36(msg)>1950: raise ValueError('안내문이 너무 깁니다. 지원품 이름을 줄여 주세요.')
    return msg
async def setup49(g,rules,confirm,channels_only=False):
    if g.id!=ID: raise ValueError('대상 서버 불일치')
    if re.search(r'github_pat_|gh[pousr]_|-----BEGIN .*PRIVATE KEY',str(rules)): raise ValueError('지원품에 인증 정보를 입력하지 마세요.')
    msg=guide49(rules49(rules))
    old=desk49()['ids']
    ids=old.copy()
    names=['지원안내','지원신청','도움요청','지원내역']
    def locate(cs):
        result={}
        for k in ['센터']+names:
            matches=[c for c in cs if norm398(c.name) in (('support상단지원센터','상단지원센터','support지원센터','지원센터') if k=='센터' else (k,))]
            if len(matches)>1: raise ValueError(k+' 이름 중복 • 자동 생성 중단')
            if k in ids and any(c.id==ids[k] and c not in matches for c in cs):
                raise ValueError(k+' 이름 변경 감지 • 기존 채널을 확인하세요.')
            if matches:
                c=matches[0]
                if k in ids and ids[k]!=c.id: raise ValueError(k+' 기존 채널 ID와 다릅니다.')
                types=(discord.CategoryChannel,) if k=='센터' else ((discord.TextChannel,discord.ForumChannel) if k=='도움요청' else (discord.TextChannel,))
                if not isinstance(c,types): raise ValueError(k+' 채널 유형 확인 필요')
                if k!='센터' and ('센터' not in result or c.category_id!=result['센터'].id):
                    raise ValueError(k+' 채널이 다른 위치에 있습니다. 이동하거나 이름을 확인하세요.')
                result[k]=c
        return result
    def persist():
        with desk_lock:
            d=desk49()
            d['ids']=ids
            store49(d)
    channels=locate(await g.fetch_channels())
    existing={k:c.id for k,c in channels.items()}
    if len(existing)<5:
        p=g.me.guild_permissions
        if not p.manage_channels: raise ValueError('상단_관리인 역할의 채널 관리 권한이 필요합니다.')
        if '센터' in channels and not channels['센터'].permissions_for(g.me).manage_channels:
            raise ValueError('지원센터에서 봇의 채널 관리 권한을 확인하세요.')
    if not channels_only:
        if not await confirm('지원센터 생성 또는 갱신 • '+('포럼 지원' if 'COMMUNITY' in g.features else '도움요청은 일반 채팅')+'\n지원내역은 지급 대상·품목·회수 내역·담당자 공개, 지원안내·지원신청은 전체 열람, 도움요청은 전체 작성입니다. 신청 내역은 매니저와 동기화 저장소에 보관합니다. 처리 시 신청자에게 DM을 보냅니다.\n\n'+msg): return
        channels=locate(await g.fetch_channels())
        if existing!={k:c.id for k,c in channels.items()}: raise ValueError('채널 변경 감지 • 다시 시도하세요.')
    ids.update(existing)
    for key,tag in [('지원안내','guide'),('지원신청','board')]:
        if key not in existing: ids.pop(tag,None)
    if '센터' not in channels:
        cat=await g.create_category('🎁 SUPPORT ┃ 상단 지원센터',reason='신규 상단원 지원')
        ids['센터']=cat.id
        persist()
    else: cat=channels['센터']
    for idx,k in enumerate(names):
        if k in channels: continue
        helpdesk=idx==2
        ov={g.default_role:discord.PermissionOverwrite(view_channel=True,read_message_history=True,send_messages=helpdesk,send_messages_in_threads=helpdesk,create_public_threads=helpdesk,create_private_threads=False),
            g.me:discord.PermissionOverwrite(view_channel=True,read_message_history=True,send_messages=True)}
        kw=dict(category=cat,overwrites=ov,reason='상단 지원센터')
        if helpdesk and 'COMMUNITY' in g.features:
            c=await g.create_forum('🤝ㆍ도움요청',available_tags=[discord.ForumTag(name=t) for t in ('도움 필요','진행 중','해결 완료','사냥','퀘스트','제작','육성 상담')],**kw)
        else: c=await g.create_text_channel(['📋ㆍ지원안내','🎁ㆍ지원신청','🤝ㆍ도움요청','📦ㆍ지원내역'][idx],**kw)
        ids[k]=c.id
        channels[k]=c
        persist()
    checked=locate(await g.fetch_channels())
    if len(checked)!=5 or any(ids.get(k)!=c.id for k,c in checked.items()):
        raise ValueError('채널 생성 결과 확인 필요 • 지원 설정에서 다시 시도하세요.')
    with desk_lock:
        d=desk49()
        d.update(ids=ids,channels491=True)
        store49(d)
    if channels_only:
        return '지원센터 채널 4개 확인 완료 • '+('안내판 등록됨' if 'board' in ids and 'guide' in ids else '지원 설정에서 안내문·신청 버튼을 게시하세요.')
    for k,tag,content,view in [('지원안내','guide',msg,None),('지원신청','board','## 🎁 지원 신청\n지급 완료 시 캐릭터명·차수·품목·회수 내역이 지원내역에 공개됩니다. 신청서는 운영진이 매니저에서 확인합니다. 처리 결과는 DM 또는 내 신청 현황에서 확인하세요.\n캐릭터명과 신청 내용은 운영용 저장소에 보관됩니다. 개인정보를 입력하지 마세요.',Center49())]:
        c=channels[k]
        target=None
        if tag in ids:
            try: target=await c.fetch_message(ids[tag])
            except discord.NotFound: pass
        if target:
            if target.author.id!=g.me.id: raise ValueError('다른 작성자의 게시글입니다.')
            await target.edit(content=content,view=view,allowed_mentions=NO_PING)
        else:
            new=await c.send(content,view=view,allowed_mentions=NO_PING)
            ids[tag]=new.id
            persist()
    with desk_lock:
        d=desk49()
        d['rules']=rules
        store49(d)
    return '지원센터 게시 및 설정 저장 완료'


def pending492():
    return [r for r in aid4() if r.get('receipt') and not r.get('posted')]

async def flush492(g):
    if g.id!=ID: raise ValueError('서버 확인 필요')
    todo=pending492()
    if not todo: return '지원내역 게시 대기 없음'
    try:
        ids=desk49()['ids']
        c=await g.fetch_channel(ids['지원내역'])
        if c.guild.id!=ID or c.category_id!=ids['센터'] or norm398(c.name)!='지원내역':
            raise ValueError('지원내역 위치 확인')
        perms=c.permissions_for(g.me)
        if not (perms.view_channel and perms.read_message_history and perms.send_messages):
            raise ValueError('채널 보기·기록 읽기·메시지 보내기 권한 확인')
        found={}
        markers={'기록 '+r['receipt'] for r in todo}
        async for m in c.history(limit=None):
            if m.author.id!=g.me.id: continue
            key=m.content.split('\n')[-1]
            if key in markers: found[key]=m.id
            if len(found)==len(markers): break
        def clean(v):
            return discord.utils.escape_markdown(discord.utils.escape_mentions(' '.join(v.split())[:120]))
        for r in todo:
            key='기록 '+r['receipt']
            mid=found.get(key)
            if not mid:
                meta=r['public']
                body='\n'.join(['## 📦 '+r['stage']+' 지원 지급 완료','지급일시  '+r['date'].replace('T',' '),
                    '지급 대상  '+clean(meta['name']),'지급 물품  '+clean(r['item']),
                    '회수 물품  '+clean(meta['back'] or '없음'),'지급 담당  '+clean(meta['staff']),key])
                mid=(await c.send(body,allowed_mentions=NO_PING)).id
            with desk_lock:
                rows=aid4()
                next(a for a in rows if a.get('receipt')==r['receipt'])['posted']=mid
                atomic_write(AID4,canonical(rows))
        return f'지원내역 {len(todo)}건 게시 확인 완료'
    except Exception as e:
        detail=str(e) if isinstance(e,ValueError) else type(e).__name__
        return '지급 기록 유지 · 게시 보류 '+detail+' · 지원 설정에서 채널 생성·복구 후 재시도'

# Pawn desk: a private category, individually scoped public boards and private tickets.
BANK493='🏦 BANK ┃ 상단 전당포'
ROOMS493=('📢ㆍ전당포안내','📝ㆍ대여신청','📋ㆍ대여및상환내역','💰ㆍ자금관리')
ACCESS493=('담당자만','상단원 열람','상단원 작성')
BANK_TAG='bank493:'
bank_busy493=threading.Lock()

def bank_roles493(g,names):
    if not names or not set(names)<=set(STAFF[:5]): raise ValueError('담당 직책을 선택하세요.')
    out=[]
    for name in names:
        found=[r for r in g.roles if r.name==name]
        if len(found)!=1: raise ValueError(name+' 직책이 없거나 중복입니다. 직책 선택을 확인하세요.')
        out.append(found[0])
    return out

def bank_acl493(g,staff,mode,member=None):
    # Only write permissions we actually control. Never omit the privacy boundary.
    perms=g.me.guild_permissions
    acl={g.default_role:discord.PermissionOverwrite(view_channel=False,send_messages=False)}
    for key in ('create_public_threads','create_private_threads','send_messages_in_threads','create_instant_invite','add_reactions'):
        if getattr(perms,key):
            setattr(acl[g.default_role],key,False)
    if mode:
        for name in STAFF[5:8]:
            for role in bank_roles_member493(g,name):
                acl[role]=discord.PermissionOverwrite(view_channel=True,read_message_history=True,send_messages=mode==2)
    for target in [*staff,g.me]+([member] if member else []):
        acl[target]=discord.PermissionOverwrite(view_channel=True,read_message_history=True,send_messages=True)
        if member and perms.attach_files: acl[target].attach_files=True
    return acl

def bank_check495(g,channel=None,editing=False):
    labels={'view_channel':'채널 보기','manage_channels':'채널 관리','manage_roles':'역할 관리',
            'send_messages':'메시지 보내기','read_message_history':'메시지 기록 보기'}
    if channel and not editing: labels={k:labels[k] for k in ('view_channel','manage_channels','manage_roles')}
    p=channel.permissions_for(g.me) if channel else g.me.guild_permissions
    missing=[label for k,label in labels.items() if not getattr(p,k)]
    if missing: raise ValueError((channel.name if channel else '서버')+' · 상단 관리인 봇에 필요한 권한 → '+', '.join(missing))

def bank_private496(g):
    # Start with an empty staff list. Never create a visible placeholder.
    return {g.default_role:discord.PermissionOverwrite(view_channel=False),
            g.me:discord.PermissionOverwrite(view_channel=True)}

async def bank_create496(g,cat,name,topic):
    bank_check495(g,cat)
    try:
        return await g.create_text_channel(name,category=cat,topic=topic,
            overwrites=bank_private496(g),reason='전당포 비공개 채널 준비')
    except discord.Forbidden as exc:
        if exc.code!=50013:raise
        # Inherit only from a verified bot-only category, never from an open category.
        fresh=await g.fetch_channel(cat.id)
        acl=fresh.overwrites
        if (not isinstance(fresh,discord.CategoryChannel) or set(acl)!={g.default_role,g.me}
            or acl[g.default_role].view_channel is not False or acl[g.me].view_channel is not True
            or len(getattr(fresh,'_overwrites',acl))!=2):
            raise ValueError(name+' 비공개 생성 거부 (50013) · '+cat.name+' 권한에서 상단 관리인의 채널 관리·권한 관리·채널 보기를 확인하세요.') from exc
        return await g.create_text_channel(name,category=fresh,topic=topic,reason='전당포 비공개 카테고리 상속')

def bank_overwrites497(g,cat,c,acl):
    # Parent overwrites can narrow what a bot may write on a child channel.
    current=c.overwrites
    parent=cat.permissions_for(g.me)
    own=c.permissions_for(g.me)
    previous=current.get(g.default_role,discord.PermissionOverwrite())
    if g.me in current and own.view_channel:
        bot=discord.PermissionOverwrite.from_pair(*current[g.me].pair())
        bot.view_channel=bot.send_messages=bot.read_message_history=True
        acl[g.me]=bot
    for key in ('create_public_threads','create_private_threads','send_messages_in_threads','create_instant_invite','add_reactions'):
        if not (getattr(parent,key) and getattr(own,key)):
            setattr(acl[g.default_role],key,False if getattr(previous,key) is False else None)
    if not parent.attach_files or not own.attach_files:
        for obj,ow in acl.items():
            if obj!=g.me: ow.attach_files=None
    return acl

async def bank_write497(g,cat,c,acl):
    desired=bank_overwrites497(g,cat,c,acl)
    old=c.overwrites
    if old==desired: return
    # Restrict the default role first, revoke obsolete entries, then grant access.
    order=[g.me,g.default_role]+[t for t in old if t not in desired]+[t for t in desired if t not in (g.me,g.default_role)]
    for t in order:
        value=desired.get(t)
        if old.get(t)==value:continue
        try:
            await c.set_permissions(t,overwrite=value,reason='상단 전당포 채널 권한')
        except discord.Forbidden as exc:
            label='상단 관리인' if t==g.me else getattr(t,'name',str(t.id))
            keys={'view_channel':'채널 보기','send_messages':'메시지 전송','read_message_history':'기록 보기',
                  'create_instant_invite':'초대','add_reactions':'반응','create_public_threads':'공개 스레드',
                  'create_private_threads':'비공개 스레드','send_messages_in_threads':'스레드 전송'}
            bits=' · '.join(keys.get(k,k) for k,v in value if v is not None) if value else '기존 설정 제거'
            raise ValueError(f'{c.name} → {label} 권한 변경 거부 ({exc.code}) · {bits} · 해당 채널에서 봇의 권한 관리 확인') from exc

def bank_roles_member493(g,name):
    hits=[r for r in g.roles if r.name==name]
    if len(hits)>1: raise ValueError(name+' 역할 중복')
    return hits

def bank_layout494(channels):
    cats=[c for c in channels if isinstance(c,discord.CategoryChannel) and norm398(c.name)==norm398(BANK493)]
    if len(cats)>1: raise ValueError('상단 전당포 카테고리가 여러 개입니다. 이름을 확인하세요.')
    cat=cats[0] if cats else None
    local=[c for c in channels if cat and c.category_id==cat.id]
    used={norm398(c.name) for c in local}
    rooms=[]
    planned=[]
    for name in ROOMS493:
        base=norm398(name)
        matched=[c for c in local if isinstance(c,discord.TextChannel)
            and re.fullmatch(re.escape(base)+r'(?:봇[0-9]*)?',norm398(c.name))
            and re.fullmatch(r'bank493:(?:닫힘|접수중)(?::[0-9]+)?',c.topic or '')]
        if len(matched)>1: raise ValueError(name+' 봇 관리 채널이 여러 개입니다. 중복을 확인하세요.')
        room=matched[0] if matched else None
        rooms.append(room)
        if room:
            planned.append(room.name)
            continue
        chosen=name
        suffix=1
        while norm398(chosen) in used:
            chosen=name+'-봇'+(str(suffix) if suffix>1 else '')
            suffix+=1
        planned.append(chosen)
    return cat,rooms,planned

def bank_plan493(channels):
    return bank_layout494(channels)[:2]

def bank_sig493(c):
    if not c:return None
    return (c.id,getattr(c,'topic',None),sorted((x.id,*[v.value for v in o.pair()]) for x,o in c.overwrites.items()))

async def setupbank493(g,names,modes,opened,confirm):
    if g.id!=ID or len(modes)!=4 or modes[1] not in (0,1) or modes[3]!=0 or any(m not in range(3) for m in modes):
        raise ValueError('대상 서버 및 권한 확인 필요')
    if not g.me.guild_permissions.manage_channels or not g.me.guild_permissions.manage_roles:
        raise ValueError('봇의 채널 관리와 역할 관리 권한이 필요합니다.')
    bank_check495(g)
    staff=bank_roles493(g,names)
    if any(modes) and not any(bank_roles_member493(g,n) for n in STAFF[5:8]):
        raise ValueError('수습상단원·상단원·정예상단원 역할을 먼저 생성하세요.')
    acls=[bank_acl493(g,staff,m) for m in modes]
    cat,rooms,planned=bank_layout494(await g.fetch_channels())
    if cat: bank_check495(g,cat,True)
    for room in rooms:
        if room: bank_check495(g,room,True)
    sig=list(map(bank_sig493,[cat,*rooms]))
    msg=['전당포 채널 생성 및 권한 적용','담당자 작성 가능  '+' / '.join(names),
         '상단원 범위  수습·정식·정예','신청 접수 '+('열기' if opened else '닫기')]
    msg += [('기존 권한 교체  ' if c else '새로 생성  ')+n+' · '+ACCESS493[m] for n,c,m in zip(planned,rooms,modes)]
    if planned!=list(ROOMS493): msg.append('직접 만든 채널은 그대로 두고 위 채널만 관리합니다.')
    msg+=['신청 안내 버튼을 게시·갱신합니다. 기존 개인 상담방 권한은 유지됩니다.','서버 소유자와 관리자는 비공개 채널도 볼 수 있습니다.']
    if not await confirm('\n'.join(msg)):return '전당포 변경 취소'
    if not bank_busy493.acquire(False):raise ValueError('신청 처리 중입니다. 다시 시도하세요.')
    step='전당포 채널 조회'
    try:
        cat,rooms,again=bank_layout494(await g.fetch_channels())
        if planned!=again or sig!=list(map(bank_sig493,[cat,*rooms])) or bank_roles493(g,names)!=staff:
            raise ValueError('권한 또는 채널 변경 감지. 다시 확인하세요.')
        if not cat:
            step=BANK493+" 카테고리 생성"
            cat=await g.create_category(BANK493,overwrites=bank_private496(g),reason='상단 전당포')
        bank_check495(g,cat,True)
        for j in (3,0,2,1):
            c=rooms[j]
            topic=BANK_TAG+'닫힘'
            if not c:
                step=planned[j]+' 채널 생성'
                c=await bank_create496(g,cat,planned[j],topic)
            step=c.name+' 담당자 및 상단원 권한 설정'
            bank_check495(g,c,True)
            await bank_write497(g,cat,c,acls[j])
            rooms[j]=c
        c=rooms[1]
        old=None
        step=c.name+' 신청 안내 조회'
        ref=c.topic.split(':')[-1]
        if ref.isdecimal():
            try: old=await c.fetch_message(int(ref))
            except discord.NotFound:pass
        if old and old.author.id!=g.me.id:raise ValueError('전당포 신청 안내 작성자가 다릅니다.')
        body='## 🏦 상단 전당포\n'+('아래 버튼으로 개인 신청방을 열어 주세요. 본인·담당자·서버 관리자가 볼 수 있습니다. 신청은 대여 승인이 아닙니다.' if opened else '현재 대여 신청 접수가 닫혀 있습니다.')
        opts=dict(content=body,view=Bank493() if opened else None,allowed_mentions=NO_PING)
        step=c.name+' 신청 안내 게시'
        post=await old.edit(**opts) if old else await c.send(**opts)
        step=c.name+' 채널 주제 변경'
        topic=BANK_TAG+('접수중' if opened else '닫힘')+':'+str(post.id)
        if c.topic!=topic: await c.edit(topic=topic)
        return '전당포 4개 채널 적용 완료 · 신청 '+('접수 중' if opened else '닫힘')
    except discord.Forbidden as exc:
        hint='채널 관리·역할 관리 및 상위 카테고리 권한'
        if '담당자 및' in step: hint='해당 채널 권한 관리 및 담당 직책 설정'
        if '안내 조회' in step: hint='채널 보기·메시지 기록 보기'
        if '안내 게시' in step: hint='메시지 보내기'
        raise ValueError(f'{step} 거부 ({exc.code}) · 상단 관리인 봇의 {hint} 확인') from exc
    finally:bank_busy493.release()

class Bank493(discord.ui.View):
    def __init__(self):super().__init__(timeout=None)
    @discord.ui.button(label='비공개 대여 신청방 열기',custom_id='bank493:open',style=discord.ButtonStyle.primary)
    async def open_room(self,i,b):
        await i.response.defer(ephemeral=True)
        if not bank_busy493.acquire(False):
            return await i.followup.send('다른 신청 처리 중입니다. 잠시 후 다시 시도하세요.',ephemeral=True)
        try:
            g=i.guild
            if not g or g.id!=ID or i.user.bot:raise ValueError('대상 서버를 확인하세요.')
            channels=await g.fetch_channels()
            cat,rooms=bank_plan493(channels)
            c=rooms[1]
            if not c or i.channel_id!=c.id or c.topic!=BANK_TAG+'접수중:'+str(i.message.id) or not c.permissions_for(i.user).view_channel:
                raise ValueError('현재 접수 중인 안내판을 사용하세요.')
            staff=[r for r,o in c.overwrites.items() if isinstance(r,discord.Role) and r.name in STAFF[:5] and o.send_messages and o.view_channel]
            if not staff:raise ValueError('운영진에게 담당 직책 설정을 요청하세요.')
            key='loan493:'+str(i.user.id)
            room=next((x for x in channels if x.category_id==cat.id and getattr(x,'topic',None)==key),None)
            if not room:
                room=await bank_create496(g,cat,'대여-'+uuid.uuid4().hex[:8],key)
            if set(room.overwrites)=={g.default_role,g.me} and room.overwrites[g.default_role].view_channel is False:
                bank_check495(g,room,True)
                desired=bank_overwrites497(g,cat,room,bank_acl493(g,staff,0,i.user))
                room=await room.edit(overwrites=desired,reason='비공개 대여 상담')
                await room.send('## 📝 대여 신청서\n게임 닉네임 / 상단 가입일\n희망 금액 및 사용 계획\n담보 품목·수량·단가\n상환 예정일 및 금액\n담보 스크린샷을 첨부해 주세요. 계정 정보는 가려 주세요.',allowed_mentions=NO_PING)
            await i.followup.send('개인 신청방  '+room.mention,ephemeral=True)
        except ValueError as e:await i.followup.send(str(e),ephemeral=True)
        except discord.HTTPException:await i.followup.send('신청방 생성 또는 안내 오류입니다. 운영진에게 문의하세요.',ephemeral=True)
        finally:bank_busy493.release()
