import sys,json
import discord, guild
from pathlib import Path

RELEASE_REPO='Kais563/Geosang-Manager-Releases'
RELEASE_ID=1504492292
def download391(ver,M):
    import urllib.request,io,zipfile,hashlib,base64
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self,*args): return None
    opener=urllib.request.build_opener(NoRedirect)
    def fetch(path):
        req=urllib.request.Request('https://api.github.com/repos/'+RELEASE_REPO+path,
            headers={'Accept':'application/vnd.github+json','User-Agent':'GuildManagerUpdater','Cache-Control':'no-cache'})
        with opener.open(req,timeout=20) as resp:
            return json.loads(resp.read(1500000))
    repo=fetch('')
    if not RELEASE_ID or repo['id']!=RELEASE_ID or repo['full_name']!=RELEASE_REPO or repo['private'] is not False:
        raise ValueError('배포 저장소 불일치')
    commit=fetch('/commits/main')['sha']
    if len(commit)!=40 or not all(x in '0123456789abcdef' for x in commit): raise ValueError()
    def file(name):
        result=fetch('/contents/'+name+'?ref='+commit)
        if result['type']!='file' or result['encoding']!='base64': raise ValueError()
        return base64.b64decode(result['content'])
    m=json.loads(file('manifest.json'))
    if m['app']!='guild-manager-public' or m['format']!=1 or set(m['sha256'])!=set(M.FILES): raise ValueError()
    if M.number(m['version'])<=M.number(ver):
        return '최신 버전 확인 완료 • '+m['version'],None
    mapping=[str(guild.ID),str(guild.SYNC_ID),guild.SYNC_REPO.split('/')[-1],
             guild.SYNC_REPO.split('/')[-1].lower(),'__LOCAL_4__','__LOCAL_5__']
    buf=io.BytesIO()
    with zipfile.ZipFile(buf,'w',zipfile.ZIP_DEFLATED) as z:
        for n in M.FILES:
            b=file(n+'.tpl')
            if hashlib.sha256(b).hexdigest()!=m['sha256'][n]: raise ValueError()
            s=b.decode('utf8')
            for j,value in enumerate(mapping):
                s=s.replace('__LOCAL_%d__'%j,value)
            if any(('__LOCAL_%d__'%k) in s for k in range(10)): raise ValueError()
            b=s.encode('utf8')
            compile(b,n,'exec')
            m['sha256'][n]=hashlib.sha256(b).hexdigest()
            z.writestr(n,b)
        m['app']='__LOCAL_4__-'+str(guild.ID)
        z.writestr('manifest.json',json.dumps(m))
    return '새 버전 '+m['version'],buf.getvalue()

def report(g):
    me = g.me
    p = me.guild_permissions
    lines = [f'{g.name} | 서버 기본 권한']
    for key, label in [('administrator','관리자'),('view_channel','채널 보기'),('manage_channels','채널 관리'),('manage_roles','역할 관리'),('send_messages','메시지 보내기')]:
        lines.append(label + (' O' if getattr(p,key) else ' X'))
    lines.append('각 채널에서 봇에게 적용되는 권한')
    for category, channels in g.by_category():
        lines.append(f'\n[{category.name if category else "미분류"}]')
        for c in channels:
            perms = c.permissions_for(me)
            lines.append(f'{c.name} ({c.type}) | 보기 {"O" if perms.view_channel else "X"} / 관리 {"O" if perms.manage_channels else "X"}')
    return '\n'.join(lines)

import asyncio, threading, queue
import tkinter as tk
from tkinter import ttk, messagebox
from tkinter.scrolledtext import ScrolledText
import win32cred as vault

KEY='Geosang.BotCheck.Discord'
def save(value):
    vault.CredWrite(dict(Type=vault.CRED_TYPE_GENERIC,TargetName=KEY,UserName='GeosangBot',
        CredentialBlob=value,Persist=vault.CRED_PERSIST_LOCAL_MACHINE),0)

def load():
    blob=vault.CredRead(KEY,vault.CRED_TYPE_GENERIC,0)['CredentialBlob']
    return blob.decode('utf-16le') if isinstance(blob,bytes) else blob

events=queue.Queue()
stop=threading.Event()
def snapshot_for(g):
    groups=[]
    for cat,items in g.by_category():
        rows=[]
        for c in items:
            p=c.permissions_for(g.me)
            typ=str(c.type)
            rows.append((c.name,{'text':'텍스트','voice':'음성','forum':'포럼','news':'공지','stage_voice':'스테이지'}.get(typ,typ),p.view_channel,p.manage_channels))
        groups.append((cat.name if cat else '미분류',rows))
    try: d=guild.read()
    except Exception: return groups,['설정 파일 확인 필요']*4,'__LOCAL_4__.json을 확인하세요.'
    count=sum(guild.similar(g,n) for n in guild.STAFF)
    post='선택 안내 게시 기록 있음' if d.get('pickMessage') and g.get_channel(d.get('pickChannel',0)) else '선택 안내 미게시'
    return groups,guild.summary(g,d),post+f'     ·     직책 {count} / {len(guild.STAFF)}  (운영진 지정)'

def worker(token,commands):
    async def run(members=True):
        client=discord.Client(intents=discord.Intents(guilds=True,members=members))
        view=guild.Picker()
        client.add_view(view)
        unified=guild.Unified(view.lock)
        client.add_view(unified)
        board=guild.PollBoard()
        client.add_view(board)
        client.add_view(guild.SurveyButtons())
        client.add_view(guild.Center49())
        client.add_view(guild.Bank493())
        lock=asyncio.Lock()
        def view35(g,force=False):
            events.put(('view35',(guild.display_roles(g),guild.display_members(g) if members else None,force)))
        def refresh(g):
            events.put(('profile4',guild.profiles4(g) if members else None))
            events.put(('health4',guild.diagnostics4(g)))
            view35(g)
            events.put(('members',guild.roster(g) if members else None))
        async def confirm(prompt):
            response=queue.Queue()
            events.put(('confirm',(prompt,response)))
            while response.empty():
                if stop.is_set(): return False
                await asyncio.sleep(.1)
            return response.get() and not stop.is_set()
        async def personnel(g,cmd):
            op,*args=cmd
            if op=='view35':
                view35(g,True)
                return
            if op=='retry39':
                old,wanted=args
                live=guild.display_roles(g)
                if not guild.retry39(old,wanted,live):
                    raise ValueError('다른 변경이 감지되었습니다. 역할을 새로고침하세요.')
                args=[live,wanted]
                op='display35'
            if op=='display35':
                async with lock:
                    applied=await guild.set_display(g,*args,confirm,lambda msg:events.put(('log',msg)))
                if not applied: return
                await asyncio.sleep(.7)
                view35(g,True)
                return
            if op=='list':
                if not members: raise ValueError('Server Members Intent 활성화 후 다시 연결하세요.')
                refresh(g)
                return
            if op=='title':
                if not members: raise ValueError('멤버 조회를 먼저 활성화하세요.')
                async with lock: await guild.assign(g,*args,confirm)
            elif op=='paint':
                name,hexval=args
                r=guild.known(g,name)
                guild.manageable(g,r)
                color=discord.Colour(int(hexval[1:],16))
                if await confirm(f'{name} 색상 변경\n{r.colour} → {hexval}'):
                    cur=guild.known(g,name)
                    if cur.id!=r.id or cur.colour!=r.colour: raise ValueError('역할이 바뀌었습니다.')
                    await cur.edit(colour=color,reason='상단 역할 색상')
                    guild.record('역할 색상',r.id,str(r.colour),hexval)
            elif op=='private':
                await guild.private(g,confirm)
            elif op=='auto':
                if guild.AUTO.exists():
                    if await confirm('신규 가입자 자동 지정을 끌까요?'): guild.AUTO.unlink()
                else:
                    if not members: raise ValueError('Server Members Intent 활성화 후 다시 연결하세요.')
                    r=guild.known(g,guild.TRAINEE)
                    guild.manageable(g,r)
                    if not guild.safe(g,r) or guild.read().get(r.name)!=r.id:
                        raise ValueError('앱에서 생성한 별도 권한 없는 수습상단원만 사용할 수 있습니다.')
                    key=guild.rolekey(g,r)
                    if await confirm('봇 실행 중 새로 가입하는 멤버에게 수습상단원을 지정할까요?\n기존 멤버, 봇, 직책 보유자는 제외됩니다.'):
                        guild.AUTO.write_text(json.dumps(key),'utf8')
            await asyncio.sleep(.5)
            refresh(g)
            events.put(('audit',None))
        async def send4(g,text):
            if not g or g.id!=guild.ID or not guild.LOG4.exists() or not members: return
            try:
                room=guild.logroom4(g)
                if str(room.id)!=guild.LOG4.read_text().strip(): return
                await room.send(discord.utils.escape_markdown(text[:900]),allowed_mentions=discord.AllowedMentions.none())
                events.put(('log','서버로그 게시 완료 • '+text.split(' · ')[0]))
            except Exception as exc:
                events.put(('log','서버로그 게시 보류 • '+(str(exc) if isinstance(exc,ValueError) else type(exc).__name__)))
        def channel4(c,action):
            if c.guild.id!=guild.ID: return
            events.put(('snapshot',snapshot_for(c.guild)))
            events.put(('health4',guild.diagnostics4(c.guild)))
            if '개인공간' in getattr(getattr(c,'category',None),'name','') or any(c.name.endswith(v[1]) for v in guild.ROOMS): return
            if getattr(c,'category_id',None)==guild.read().get('personalCategory',-1) or '개인공간' in c.name: return
            return action+' · '+c.name
        @client.event
        async def on_guild_channel_create(channel):
            msg=channel4(channel,'채널 생성')
            if msg: await send4(channel.guild,msg)
        @client.event
        async def on_guild_channel_delete(channel):
            msg=channel4(channel,'채널 삭제')
            if msg: await send4(channel.guild,msg)
        @client.event
        async def on_guild_channel_update(before,after):
            if before.name==after.name and before.overwrites==after.overwrites: return
            msg=channel4(after,'채널 이름 또는 권한 변경')
            if msg: await send4(after.guild,msg)
        @client.event
        async def on_member_join(member):
            if member.guild.id!=guild.ID or member.bot: return
            await send4(member.guild,'가입 · '+member.display_name)
            if guild.AUTO.exists():
                try:
                    async with lock: await guild.assign(member.guild,member.id,guild.TRAINEE,confirm,True)
                except Exception as e:
                    events.put(('log','자동 지정 보류 • '+(str(e) if isinstance(e,ValueError) else type(e).__name__)))
                events.put(('audit',None))
            refresh(member.guild)
        @client.event
        async def on_member_update(before,after):
            if after.guild.id!=guild.ID: return
            refresh(after.guild)
            if not after.bot and before.roles!=after.roles:
                diff=['+ '+r.name for r in after.roles if r not in before.roles]+['- '+r.name for r in before.roles if r not in after.roles]
                if diff: await send4(after.guild,'역할 변경 · '+after.display_name+' · '+', '.join(diff))
        @client.event
        async def on_member_remove(member):
            if member.guild.id==guild.ID:
                refresh(member.guild)
                if not member.bot: await send4(member.guild,'퇴장 · '+member.display_name)
        async def action(mode):
            g=client.get_guild(guild.ID)
            if not client.is_ready() or not g: raise ValueError('__LOCAL_4__ 서버 연결을 확인하세요.')
            if isinstance(mode,tuple) and mode[0]=='bank493':
                try:
                    async with lock:
                        result=await guild.setupbank493(g,*mode[1:],confirm)
                    events.put(('snapshot',snapshot_for(g)))
                except Exception as exc:
                    result='전당포 적용 중단 · '+(str(exc) if isinstance(exc,ValueError) else type(exc).__name__+' '+str(getattr(exc,'code','')))+' · 앞서 적용된 항목은 유지됩니다.'
                events.put(('bank493',result))
                return
            if mode=='publish492':
                async with lock:
                    result=await guild.flush492(g)
                events.put(('support49',result))
                return
            if mode=='channels491':
                try:
                    async with lock:
                        result=await guild.setup49(g,guild.desk49()['rules'],None,channels_only=True)
                        if guild.pending492(): result=await guild.flush492(g)
                    events.put(('snapshot',snapshot_for(g)))
                except discord.Forbidden:
                    result='지원센터 생성 보류 • 봇의 채널 관리 및 역할 관리 권한을 확인하세요.'
                except Exception as e:
                    result='지원센터 생성 보류 • '+(str(e) if isinstance(e,ValueError) else type(e).__name__+' '+str(getattr(e,'code','')))
                events.put(('support49',result))
                return
            if isinstance(mode,tuple) and mode[0]=='setup49':
                async with lock:
                    result=await guild.setup49(g,mode[1],confirm)
                if result:
                    events.put(('support49',result))
                    events.put(('snapshot',snapshot_for(g)))
                return
            if isinstance(mode,tuple) and mode[0]=='process49':
                _,ticket,state,meta=mode
                row=guild.change49(ticket,state,meta=meta)
                if meta:
                    async with lock:
                        events.put(('log',await guild.flush492(g)))
                events.put(('support49',state+' 기록 완료'))
                try:
                    person=g.get_member(int(row['uid'])) or await g.fetch_member(int(row['uid']))
                    await person.send(f"🎁 {g.name} 상단 지원 • {row['stage']} • {state}\n{row['item']}\n문의는 운영진에게 부탁드립니다.",allowed_mentions=discord.AllowedMentions.none())
                except discord.HTTPException:
                    events.put(('log',state+' 저장 완료 • DM 전송 실패, 신청자는 내 신청 현황에서 확인 가능'))
                return
            if isinstance(mode,tuple) and mode[0] in ('post36','personal','poll393'):
                async def postconfirm(prompt):
                    response=queue.Queue()
                    events.put(('confirm36',(prompt,response)))
                    while response.empty():
                        if stop.is_set(): return False
                        await asyncio.sleep(.1)
                    return response.get() and not stop.is_set()
                try:
                    if mode[0]=='poll393':
                        try:
                            msg=await guild.send_poll393(g,*mode[1:],postconfirm)
                            if msg: events.put(('pollResult',msg))
                        except Exception as exc:
                            msg=str(exc) if isinstance(exc,ValueError) else f'게시 여부를 Discord에서 확인하세요. {type(exc).__name__} {getattr(exc,"code","")}'
                            events.put(('pollResult',msg))
                        return
                    if mode[0]=='personal':
                        if not members: raise ValueError('Server Members Intent를 켜고 다시 연결하세요.')
                        try:
                            await guild.make_personal(g,mode[1],postconfirm,lambda msg:events.put(('log',msg)))
                        except discord.Forbidden:
                            raise ValueError('채널 생성 및 권한 관리 권한을 확인하세요.')
                        finally:
                            refresh(g)
                            events.put(('snapshot',snapshot_for(g)))
                        return
                    await guild.post36(g,*mode[1:],unified,postconfirm,lambda k,x:events.put((k,x)))
                except discord.Forbidden:
                    raise ValueError('대상 채널에서 봇의 보기, 기록 읽기, 보내기 권한을 확인하세요.')
                events.put(('snapshot',snapshot_for(g)))
                return
            if isinstance(mode,tuple): return await personnel(g,mode)
            if mode=='native4':
                events.put(('native4',await guild.native4(g)))
                return
            if mode=='toggle4':
                if guild.LOG4.exists():
                    guild.LOG4.unlink()
                else:
                    if not members: raise ValueError('Server Members Intent 활성화 후 다시 연결하세요.')
                    room=guild.logroom4(g)
                    if not await confirm('이 PC에서 자동 기록을 켤까요?\n'+room.name+' 채널에 가입·퇴장 시 닉네임, 역할 변경 내역, 채널 생성·삭제·변경을 게시합니다.\n채널 열람자에게 공개됩니다. 개인공간과 대화 내용은 제외합니다.\n중복 방지를 위해 한 PC에서만 켜세요.'): return
                    if guild.logroom4(g).id!=room.id: raise ValueError('서버로그 대상 변경')
                    guild.atomic_write(guild.LOG4,str(room.id).encode())
                events.put(('health4',guild.diagnostics4(g)))
                return
            if mode in ('notice398','audit398','log310','invite310'):
                try:
                    async with lock:
                        if mode=='invite310':
                            events.put(('invite310',await guild.invite310(g)))
                            return
                        if mode in ('notice398','log310'):
                            result=await guild.restrict398(g,confirm,mode=="log310")
                            if result: events.put(('notice398',result))
                        events.put(('audit398',await guild.audit398(g)))
                except (ValueError,discord.HTTPException,OSError) as exc:
                    events.put(('notice398',str(exc)))
                return
            if mode=='board394':
                try:
                    result=await guild.install_board(g,board,confirm)
                    if result: events.put(('pollResult',result))
                except (ValueError,discord.HTTPException) as exc:
                    events.put(('pollResult',str(exc)))
                return
            if mode=='publicDiary':
                try:
                    async with lock:
                        room=await guild.create_diary(g,confirm)
                    if room:
                        events.put(('diaryResult',f'{room.name} 생성 및 공개 권한 확인 완료'))
                        events.put(('snapshot',snapshot_for(g)))
                except (ValueError,discord.HTTPException) as e:
                    events.put(('diaryResult',str(e)))
                return
            if mode=='check':
                refresh(g)
                events.put(('snapshot',snapshot_for(g)))
                events.put(('log','채널과 역할을 새로고침했습니다.'))
                return
            if mode=='picker':
                d=guild.read()
                ch=g.get_channel(d.get('pickChannel',0))
                if ch and d.get('pickMessage') and ch in guild.channels(g):
                    try: await ch.fetch_message(d['pickMessage'])
                    except discord.NotFound:
                        d.pop('pickMessage')
                        guild.save(d)
                    except discord.Forbidden: pass
            ops=guild.plan(g,mode)
            if not ops:
                events.put(('log','추가할 항목이 없습니다. 이미 생성되었거나 게시 기록이 있습니다.'))
                return
            prompt=guild.preview(g,ops)
            response=queue.Queue()
            events.put(('confirm',(prompt,response)))
            while response.empty():
                if stop.is_set(): return
                await asyncio.sleep(.1)
            if response.get() and not stop.is_set():
                await guild.apply(g,mode,ops,unified if mode=="picker" else view,lambda x:events.put(('log',x)))
                await asyncio.sleep(.8)
                view35(g)
                events.put(('snapshot',snapshot_for(g)))
                events.put(('log','적용 완료 • '+mode))
                if any(k=='role' for k,_,_ in ops):
                    original=guild.display_roles(g)
                    proposal=guild.plan39(original,'sort')
                    if proposal!=original:
                        async with lock:
                            if await guild.set_display(g,original,proposal,confirm,lambda msg:events.put(('log',msg))):
                                await asyncio.sleep(.7)
                                view35(g,True)
        @client.event
        async def on_ready():
            events.put(('ready',bool(client.get_guild(guild.ID))))
            for g in client.guilds:
                if g.id!=guild.ID: continue
                if g.unavailable or not g.me:
                    events.put(('log','서버 정보를 아직 받을 수 없습니다.'))
                    continue
                events.put(('snapshot',snapshot_for(g)))
                refresh(g)
                data=report(g)
                path=Path(f'channels-{g.id}.txt')
                try:
                    path.write_text(data,encoding='utf-8-sig')
                    data+='\n저장 완료  '+path.name
                except OSError:
                    data+='\n파일 저장 실패 • 폴더 쓰기 권한 확인'
                events.put(('log',data.splitlines()[-1]))
        @client.event
        async def on_resumed():
            await on_ready()
        @client.event
        async def on_disconnect():
            events.put(('status','연결 끊김 • 재연결 대기'))
        async with client:
            from discord.ext import tasks
            @tasks.loop(seconds=30)
            async def watch_surveys():
                if client.is_ready() and guild.SURVEY_FILE.exists():
                    try: await guild.finish_surveys(client)
                    except Exception as exc: events.put(('log','설문 마감 재시도 • '+type(exc).__name__))
            watch_surveys.start()
            task=asyncio.create_task(client.start(token))
            task.add_done_callback(lambda _:watch_surveys.cancel())
            while not task.done():
                if stop.is_set():
                    task.cancel()
                    break
                if not commands.empty():
                    try: await action(commands.get())
                    except Exception as e:
                        if isinstance(e,ValueError) and 'display-' in str(e):
                            events.put(('role_error39',str(e)))
                        events.put(('log','작업 중단 • '+(str(e) if isinstance(e,ValueError) else type(e).__name__+' '+str(getattr(e,'code','')))+' • 이미 완료된 변경은 유지됩니다.'))
                    finally: events.put(('done',None))
                await asyncio.sleep(.2)
            await task
    msg='연결 종료'
    try:
        try:
            asyncio.run(run())
        except discord.PrivilegedIntentsRequired:
            if not stop.is_set():
                events.put(('log','멤버 조회 비활성 • 일반 연결로 전환합니다.'))
                asyncio.run(run(False))
    except asyncio.CancelledError:
        pass
    except discord.LoginFailure:
        msg='인증 실패 • Bot 메뉴의 토큰을 다시 붙여넣으세요.'
    except Exception as e:
        msg='연결 오류 • '+type(e).__name__
    finally:
        events.put(('end',msg))

def main():
    root=tk.Tk()
    root.title('상단_관리인   |   __LOCAL_4__ 관리 2.0')
    root.geometry('760x650')
    root.minsize(690,490)
    root.option_add('*Font','{Malgun Gothic} 10')
    import manager as M, time
    from datetime import datetime
    version=M.config()['current']
    bg='#101620'; surface='#1b2535'; accent='#65e1bd'; fg='#eef4ff'; muted='#a8b9d3'
    root.configure(bg=bg)
    style=ttk.Style(root)
    style.theme_use('clam')
    style.configure('.',background=bg,foreground=fg,font=('Malgun Gothic',10),bordercolor=bg,lightcolor=bg,darkcolor=bg)
    style.configure('TButton',padding=(10,7),background='#293951',borderwidth=0)
    style.map('TButton',background=[('disabled','#202b3a'),('pressed','#244a63'),('active','#375477')],foreground=[('disabled','#8796ab')])
    style.configure('TEntry',fieldbackground=surface,foreground=fg,insertcolor=fg,padding=6)
    style.map('TEntry',fieldbackground=[('disabled',surface)])
    style.map('TCheckbutton',background=[('active',bg)],foreground=[('disabled',muted)])
    style.configure('TNotebook',borderwidth=0)
    style.configure('TNotebook.Tab',padding=(4,8),background=surface,foreground=muted)
    style.map('TNotebook.Tab',background=[('selected','#254643')],foreground=[('selected',accent)])
    style.configure('Treeview',background=surface,fieldbackground=surface,foreground=fg,rowheight=33)
    style.configure('Treeview.Heading',background='#28374e',foreground=fg,padding=6)
    style.map('Treeview',background=[('selected','#345575')])
    shell=ttk.Frame(root,padding=18)
    shell.pack(fill='both',expand=True)
    head=ttk.Frame(shell)
    head.pack(fill='x')
    ttk.Label(head,text='__LOCAL_4__   /   상단 관리인',font=('Malgun Gothic',17,'bold')).pack(side='left')
    ttk.Button(head,text='트레이로',command=lambda:root.withdraw()).pack(side='right')
    ttk.Label(head,text='설치 버전   '+version+'     ',foreground=muted).pack(side='right')
    status=tk.StringVar(value='연결 설정에서 봇 토큰을 등록하세요.')
    gitstate=tk.StringVar(value='확인 전')
    latest=tk.StringVar(value='—')
    auto_state=tk.StringVar()
    def autolabel():
        auto_state.set('자동 업데이트   '+('켜짐 · 10분 간격' if M.config().get('github') else '꺼짐'))
    autolabel()
    strip=ttk.Frame(shell)
    strip.pack(fill='x',pady=(8,9))
    def tile(parent,i,key,var):
        parent.columnconfigure(i,weight=1,uniform='tiles')
        f=tk.Frame(parent,bg=surface,padx=11,pady=5)
        f.grid(row=0,column=i,sticky='nsew',padx=3)
        tk.Label(f,text=key,bg=surface,fg=muted,anchor='w').pack(side='left',padx=(0,9))
        t=tk.Label(f,textvariable=var,bg=surface,fg=accent,anchor='w',justify='left',font=('Malgun Gothic',11,'bold'))
        t.pack(fill='x')
        f.bind('<Configure>',lambda e:t.configure(wraplength=max(120,e.width-115)))
    tile(strip,0,'Discord',status)
    tile(strip,1,'GitHub',gitstate)
    tile(strip,2,'저장소 버전',latest)
    notice=tk.StringVar(value='변경 사항은 미리보기에서 승인한 뒤 적용됩니다.')
    ttk.Label(shell,textvariable=notice,foreground=muted,wraplength=730).pack(side='bottom',fill='x',pady=(9,0))
    style.configure('Main.TNotebook.Tab',padding=(15,8),font=('Malgun Gothic',11,'bold'))
    style.configure('Sub.TNotebook.Tab',padding=(12,5))
    style.map('Sub.TNotebook.Tab',background=[('selected','#293951')],foreground=[('selected',fg)])
    rail=tk.Frame(shell,bg=surface)
    rail.pack(side='left',fill='y',padx=(0,14))
    workspace=ttk.Frame(shell)
    workspace.pack(side='left',fill='both',expand=True)
    pages={}
    groups4={}
    navkeys={}
    def navigate(page):
        target=page.master
        for group,button in navkeys.items():
            if group!=target: group.pack_forget()
            button.configure(bg='#244842' if group==target else surface,fg=accent if group==target else fg)
        target.pack(fill='both',expand=True)
        target.select(page)
    for section,titles in [
        ('대시보드',('운영 현황',)),
        ('상단원 관리',('멤버','승급 검토')),
        ('지원 관리',('신청 관리','지원 설정','지원품 지급','지원 통계','전당포 설정')),
        ('역할 관리',('역할 관리','직책 설정','역할 표시')),
        ('채널 관리',('채널 현황','개인공간')),
        ('권한 관리',('권한 관리',)),
        ('게시글 관리',('게시글 관리',)),
        ('투표 관리',('투표 관리','결과 통계')),
        ('운영 기록',('서버로그','작업 기록')),
        ('환경설정',('연결 설정','동기화','업데이트'))]:
        group=ttk.Notebook(workspace)
        groups4[section]=group
        for title in titles:
            page=ttk.Frame(group,padding=(4,9))
            group.add(page,text=title)
            pages[title]=page
        b4=tk.Button(rail,text=section,anchor='w',width=13,padx=13,pady=6,relief='flat',bd=0,bg=surface,fg=fg,activebackground='#244842',activeforeground=accent,cursor='hand2',command=lambda key=titles[0]:navigate(pages[key]))
        b4.pack(fill='x',pady=1)
        navkeys[group]=b4
    def tab(title): return pages[title]
    navigate(tab('운영 현황'))
    channels=tab('채널 현황')
    personal=tab('개인공간')
    roles=tab('역할 관리')
    box=tab('연결 설정')
    updates=tab('업데이트')
    history=tab('작업 기록')
    def caption(p,s):
        ttk.Label(p,text=s,foreground=muted,wraplength=710).pack(anchor='w',pady=(4,9))
    counts=tk.StringVar(value='서버 연결 대기 중')
    ttk.Label(channels,textvariable=counts,font=('Malgun Gothic',11,'bold')).pack(anchor='w')
    channelbar=ttk.Frame(channels)
    channelbar.pack(fill='x',pady=9)
    search=tk.StringVar()
    ttk.Label(channelbar,text='검색  ').pack(side='left')
    ttk.Entry(channelbar,textvariable=search,width=18).pack(side='left')
    restricted=tk.BooleanVar()
    ttk.Checkbutton(channelbar,text='권한 제한만',variable=restricted).pack(side='left',padx=8)
    frame=ttk.Frame(channels)
    frame.pack(fill='both',expand=True)
    tree=ttk.Treeview(frame,columns=('type','view','edit'),selectmode='browse')
    scroll=ttk.Scrollbar(frame,command=tree.yview)
    scroll.pack(side='right',fill='y')
    tree.configure(yscrollcommand=scroll.set)
    tree.pack(fill='both',expand=True)
    for ident,name,w in [('#0','카테고리 / 채널',380),('type','유형',100),('view','봇 보기',95),('edit','봇 관리',95)]:
        tree.heading(ident,text=name)
        tree.column(ident,width=w,anchor='w' if ident=='#0' else 'center')
    tree.tag_configure('group',foreground=accent)
    tree.tag_configure('limit',foreground='#ffc67d')
    snapshot=[]
    def draw(*args):
        tree.delete(*tree.get_children())
        q=search.get().strip().casefold()
        for title,rows in snapshot:
            subset=[r for r in rows if q in (title+' '+r[0]).casefold() and (not restricted.get() or not all(r[2:]))]
            if not subset and (q or restricted.get()): continue
            parent=tree.insert('','end',text=title+'   ·   '+str(len(subset)),open=True,tags=('group',))
            for name,typ,v,m in subset:
                tree.insert(parent,'end',text=name,values=(typ,'가능' if v else '제한','가능' if m else '제한'),tags=() if v and m else ('limit',))
    search.trace_add('write',draw)
    restricted.trace_add('write',draw)
    caption(roles,'① 자율 역할을 만든 후 ② 전용 채널에 선택 안내를 게시하세요. 직책은 선택 사항이며 권한이 부여되지 않습니다.')
    flags=[]
    for i,name in enumerate(guild.GROUPS):
        v=tk.StringVar(value='연결 대기')
        flags.append(v)
        r=tk.Frame(roles,bg=surface,padx=16,pady=10)
        r.pack(fill='x',pady=3)
        tk.Label(r,text=name,bg=surface,fg=['#ffa284','#76cdff','#80e6c3','#f5d67c'][i],font=('Malgun Gothic',12,'bold')).pack(side='left')
        tk.Label(r,textvariable=v,bg=surface,fg=fg).pack(side='right')
    posted=tk.StringVar(value='게시 기록 확인 대기')
    ttk.Label(roles,textvariable=posted,foreground=muted).pack(anchor='w',pady=9)
    rolebar=ttk.Frame(roles)
    rolebar.pack(fill='x')
    def display(data):
        groups,states,post=data
        snapshot[:]=groups
        rows=[r for _,ls in groups for r in ls]
        counts.set(f'채널 {len(rows)}개     관리 가능 {sum(r[3] for r in rows)}개     음성 {sum(r[1]=="음성" for r in rows)}개     ·     '+time.strftime('%H:%M:%S'))
        for var,val in zip(flags,states): var.set(val)
        posted.set(post)
        draw()
    caption(box,'Discord 봇 연결   ·   데이터 저장소 인증은 설정 → 동기화에서 관리합니다.')
    row=ttk.Frame(box)
    row.pack(fill='x')
    entry=ttk.Entry(row,show='●',exportselection=False)
    entry.pack(side='left',fill='x',expand=True,ipady=4)
    show=tk.BooleanVar()
    remember=tk.BooleanVar()
    def paste(event=None):
        try:
            t=root.clipboard_get().strip()
            if not t or any(c.isspace() for c in t):
                raise ValueError()
            entry.delete(0,'end')
            entry.insert(0,t)
            status.set('붙여넣기 완료 • 연결하기를 누르세요.')
        except (tk.TclError,ValueError):
            status.set('토큰 한 줄만 다시 복사해 주세요.')
        return 'break'
    entry.bind('<<Paste>>',paste)
    entry.bind('<Button-3>',paste)
    pb=ttk.Button(row,text='붙여넣기',command=paste)
    pb.pack(side='left',padx=6)
    reveal=ttk.Checkbutton(row,text='표시',variable=show,command=lambda:entry.configure(show='' if show.get() else '●'))
    reveal.pack(side='left')
    check=ttk.Checkbutton(box,text='이 Windows 계정에 저장하고 다음 실행부터 자동 연결',variable=remember)
    check.pack(anchor='w',pady=10)
    actions=ttk.Frame(box)
    actions.pack(fill='x')
    commands=queue.Queue()
    pending=None
    busy=False
    def lock(flag):
        nonlocal busy
        busy=flag
        for w in (entry,pb,reveal,check,connect):
            w.configure(state='disabled' if flag else 'normal')
        disconnect.configure(state='normal' if flag else 'disabled')
    def begin(t=None):
        nonlocal pending
        if busy or changing or syncbusy: return
        if flag38.exists() and leased<=time.time():
            navigate(cloudtab)
            return log('먼저 지금 동기화를 눌러 이 PC의 사용권을 확인하세요.')
        manual=t is None
        if manual: t=entry.get().strip()
        if not t or any(c.isspace() for c in t):
            status.set('봇 토큰을 확인하세요.')
            return
        pending=t if manual and remember.get() else None
        show.set(False)
        entry.configure(show='●')
        entry.delete(0,'end')
        stop.clear()
        lock(True)
        status.set('Discord 연결 중…')
        threading.Thread(target=worker,args=(t,commands),daemon=True).start()
    def halt():
        nonlocal pending
        pending=None
        stop.set()
        status.set('연결 종료 중…')
    def forget():
        nonlocal pending
        pending=None
        remember.set(False)
        try:
            vault.CredDelete(KEY,vault.CRED_TYPE_GENERIC,0)
            log('저장된 토큰 삭제 완료 • 현재 연결은 유지됩니다.')
        except Exception as e:
            log('저장된 토큰이 없습니다.' if getattr(e,'winerror',0)==1168 else '자격 증명 삭제 실패')
    connect=ttk.Button(actions,text='연결하기',command=begin)
    connect.pack(side='left')
    disconnect=ttk.Button(actions,text='연결 종료',command=halt,state='disabled')
    disconnect.pack(side='left',padx=6)
    ttk.Button(actions,text='저장 토큰 삭제',command=forget).pack(side='right')
    caption(history,'현재 실행 중 발생한 이벤트입니다. 최신 연결 상태는 상단에서 확인하세요.')
    out=ScrolledText(history,wrap='word',state='disabled',relief='flat',bg=surface,fg=fg,padx=12,pady=10)
    out.pack(fill='both',expand=True)
    def log(s):
        notice.set(s.splitlines()[0][:95])
        out.configure(state='normal')
        out.insert('end',time.strftime('%H:%M:%S   ')+s+'\n\n')
        out.see('end')
        out.configure(state='disabled')
    buttons=[]
    def enable(flag):
        for w in buttons: w.configure(state='normal' if flag else 'disabled')
    def request(key):
        nonlocal active
        if active or changing or syncbusy: return log("동기화 또는 작업 완료 후 다시 시도하세요.")
        enable(False)
        active=True
        commands.put(key)
    for parent,label,key in [(rolebar,'① 자율 역할 생성','roles'),(rolebar,'② 채널 및 안내 게시','picker'),(rolebar,'도방·대행수·행수','officers'),(rolebar,'전체 직책 생성','staff'),(rolebar,'새로고침','check'),(channelbar,'채널 정리 미리보기','channels'),(channelbar,'새로고침','check')]:
        w=ttk.Button(parent,text=label,command=lambda k=key:request(k),state='disabled')
        w.pack(side='left' if parent==rolebar else 'right',padx=3)
        buttons.append(w)
    from tkinter import colorchooser
    people=tab('멤버')
    manage=tab('직책 설정')
    memberstate=tk.StringVar(value='연결 대기')
    ttk.Label(people,textvariable=memberstate,foreground=accent,wraplength=730).pack(anchor='w')
    top=ttk.Frame(people)
    top.pack(fill='x',pady=6)
    query=tk.StringVar()
    ttk.Entry(top,width=18,textvariable=query).pack(side='left')
    ttk.Label(top,text='  이름 검색').pack(side='left')
    def opbutton(parent,title,call):
        b=ttk.Button(parent,text=title,command=call,state='disabled')
        b.pack(side='right',padx=3)
        buttons.append(b)
    publicbar=ttk.Frame(personal)
    publicbar.pack(fill='x',pady=5)
    opbutton(publicbar,'공개 개인일지 생성',lambda:request('publicDiary'))
    ttk.Label(publicbar,text='자유공간  /  📖ㆍ개인일지  ·  서버 전체 공유용 채널 1개',foreground=accent).pack(side='left')
    caption(personal,'멤버 한 명당 육성일지와 개인메모를 별도 생성합니다. 서버 소유자·관리자와 봇은 접근할 수 있습니다.')
    pbar=ttk.Frame(personal)
    pbar.pack(side='bottom',fill='x',pady=8)
    memberbox=ttk.Frame(personal)
    memberbox.pack(fill='both',expand=True)
    ptree=ttk.Treeview(memberbox,show='headings',columns=('n','id','diary','memo'),height=6,selectmode='extended')
    for k,t in [('n','닉네임'),('id','계정'),('diary','육성일지'),('memo','개인메모')]:
        ptree.heading(k,text=t)
        ptree.column(k,width=170)
    sb37=ttk.Scrollbar(memberbox,command=ptree.yview)
    ptree.configure(yscrollcommand=sb37.set)
    sb37.pack(side='right',fill='y')
    ptree.pack(fill='both',expand=True)
    pstatus=tk.StringVar(value='연결 대기')
    ttk.Label(pbar,textvariable=pstatus).pack(side='left')
    def fill37(data):
        selection=ptree.selection()
        ptree.delete(*ptree.get_children())
        try: d=guild.read()
        except Exception: d={}
        for uid,n,user,_,_,bot in data or []:
            if bot: continue
            ptree.insert('','end',iid=uid,values=(n,user,*['등록됨' if d.get(guild.room_key(uid,k)) else '미등록' for k in guild.ROOMS]))
        for uid in selection:
            if ptree.exists(uid): ptree.selection_add(uid)
        pstatus.set('Ctrl로 여러 명 선택 가능' if data else '멤버 조회 연결 필요')
    def start37():
        ids=[int(i) for i in ptree.selection()]
        if not ids: return log('개인공간을 만들 멤버를 선택하세요.')
        request(('personal',ids))
    opbutton(pbar,'생성 미리보기',start37)
    opbutton(pbar,'새로고침',lambda:request(('list',)))
    ttk.Button(pbar,text='전체 선택',command=lambda:ptree.selection_set(ptree.get_children())).pack(side='right')
    opbutton(top,'새로고침',lambda:request(('list',)))
    controls=ttk.Frame(people)
    controls.pack(side='bottom',fill='x',pady=6)
    choice=ttk.Combobox(controls,values=guild.STAFF[1:]+['직책 해제'],state='readonly',width=18)
    choice.pack(side='left')
    def change():
        if not listing.selection() or choice.current()<0: return log('멤버와 변경할 직책을 선택하세요.')
        request(('title',int(listing.selection()[0]),'' if choice.get()=='직책 해제' else choice.get()))
    opbutton(controls,'직책 변경 미리보기',change)
    details=tk.StringVar(value='멤버를 선택하면 보유 역할 전체가 표시됩니다.')
    ttk.Label(people,textvariable=details,wraplength=710,foreground=muted).pack(side='bottom',anchor='w')
    table=ttk.Frame(people)
    table.pack(fill='both',expand=True)
    listing=ttk.Treeview(table,columns=('display','login','rank'),show='headings',selectmode='browse',height=5)
    for k,title in [('display','서버 닉네임'),('login','계정'),('rank','현재 직책')]:
        listing.heading(k,text=title)
        listing.column(k,width=190)
    scroll2=ttk.Scrollbar(table,command=listing.yview)
    listing.configure(yscrollcommand=scroll2.set)
    scroll2.pack(side='right',fill='y')
    listing.pack(fill='both',expand=True)
    roster={}
    def detail(*args):
        sel=listing.selection()
        details.set('보유 역할   '+roster[sel[0]][4] if sel and sel[0] in roster else '멤버를 선택하세요. 대방은 Discord에서 직접 지정합니다.')
    def showmembers(*args):
        sel=listing.selection()
        listing.delete(*listing.get_children())
        for uid,n,user,t,rs,bot in roster.values():
            if query.get().casefold() in (n+' '+user).casefold():
                listing.insert('','end',iid=uid,values=(n+(' [봇]' if bot else ''),user,t))
        if sel and listing.exists(sel[0]): listing.selection_set(sel[0])
        detail()
    listing.bind('<<TreeviewSelect>>',detail)
    query.trace_add('write',showmembers)
    autostate=tk.StringVar()
    def populate(data):
        fill37(data)
        roster.clear()
        roster.update({r[0]:r for r in data or []})
        memberstate.set('조회 불가 • Developer Portal → Bot → Server Members Intent 활성화 후 재연결' if data is None else f'멤버 {sum(not r[5] for r in roster.values())}명   ·   봇 {sum(r[5] for r in roster.values())}개')
        showmembers()
    autoRow=ttk.Frame(manage)
    autoRow.pack(fill='x')
    ttk.Label(autoRow,textvariable=autostate).pack(side='left')
    opbutton(autoRow,'자동 지정 전환',lambda:request(('auto',)))
    styleRow=ttk.Frame(manage)
    styleRow.pack(fill='x',pady=6)
    paint=ttk.Combobox(styleRow,state='readonly',values=guild.STAFF+guild.SELF,width=19)
    paint.pack(side='left')
    paint.current(0)
    def recolor():
        color=colorchooser.askcolor(title=paint.get(),parent=root)[1]
        if color: request(('paint',paint.get(),color))
    opbutton(styleRow,'선택 역할 색상',recolor)
    caption(manage,'직책 변경 이력   ·   이 프로그램에서 처리한 최근 100건과 권한·색상 변경 기록')
    audit=ScrolledText(manage,wrap='word',state='disabled',relief='flat',bg=surface,fg=fg,height=5,padx=8,pady=6)
    audit.pack(fill='both',expand=True)
    def history34():
        autostate.set('신규 수습 자동 지정   '+('켜짐 · 멤버 연결 필요' if guild.AUTO.exists() else '꺼짐'))
        audit.configure(state='normal')
        audit.delete('1.0','end')
        import json as js
        if guild.HISTORY.exists():
            for line in reversed(guild.HISTORY.read_text('utf8').splitlines()[-100:]):
                try:
                    r=js.loads(line)
                    desc=str(r['before'])+' → '+str(r['after']) if isinstance(r['before'],str) else '채널 권한 변경'
                    audit.insert('end',f"{r['time'].replace('T',' ')}   {r['action']}   {r['id']}\n{desc}\n\n")
                except (KeyError,ValueError,TypeError): continue
        audit.configure(state='disabled')
    history34()
    visibility=tab('역할 표시')
    locked_hint=tk.StringVar(value='Discord 연결 대기')
    ttk.Label(visibility,textvariable=locked_hint,foreground=muted,wraplength=750).pack(anchor='w')
    actions35=ttk.Frame(visibility)
    actions35.pack(fill='x',pady=7)
    lower35=ttk.Frame(visibility)
    lower35.pack(side='bottom',fill='x',pady=6)
    ttk.Label(lower35,text='⚠ 등급색 불일치 · 전체 멤버 예상 표시',foreground=muted).pack(side='left')
    panels=ttk.Frame(visibility)
    panels.pack(fill='both',expand=True)
    panels.columnconfigure(0,weight=3)
    panels.columnconfigure(1,weight=2)
    panels.rowconfigure(0,weight=1)
    def role_table(col):
        f=ttk.Frame(panels)
        f.grid(row=0,column=col,sticky='nsew',padx=3)
        tv=ttk.Treeview(f,height=5,selectmode='browse')
        sb=ttk.Scrollbar(f,command=tv.yview)
        tv.configure(yscrollcommand=sb.set)
        sb.pack(side='right',fill='y')
        tv.pack(fill='both',expand=True)
        return tv
    rt=role_table(0)
    pt=role_table(1)
    rt.configure(columns=('show','rgb','state'))
    for k,label,w in [('#0','역할 · 높은 순',160),('show','분리',52),('rgb','색상',86),('state','상태',85)]:
        rt.heading(k,text=label)
        rt.column(k,width=w,minwidth=42,stretch=(k=='#0'))
    pt.heading('#0',text='멤버 · 색상 결정 역할')
    pt.column('#0',width=235)
    rt.tag_configure('dirty',foreground=accent)
    rt.tag_configure('locked',foreground=muted)
    pt.tag_configure('heading',foreground=accent)
    tools39=ttk.Frame(visibility)
    tools39.pack(fill='x',before=actions35)
    status39=tk.StringVar()
    ttk.Label(visibility,textvariable=status39,foreground=accent,wraplength=650).pack(anchor='w',before=actions35)
    def prepare39(mode):
        if active or changing or not base: return log('연결 후 역할 목록을 확인하세요.')
        if mode=='restore':
            path=filedialog.askopenfilename(title='변경 전 역할 백업 선택',initialdir=str(Path.cwd()),filetypes=[('역할 설정','display-*.json')])
            if not path: return
            candidate=guild.restore39(base,json.loads(Path(path).read_text('utf8')))
            if draft!=base and not messagebox.askyesno('역할 복원','현재 미적용 변경을 백업 미리보기로 교체할까요?',default='no'):return
        else:
            candidate=guild.plan39(draft,mode)
        guild.display_delta(base,candidate)
        draft[:]=candidate
        paint_roles()
        locked_hint.set('미리보기 • 변경 적용 후 승인하세요. 잠금·중복·별도 역할을 넘어 자동 정렬하지 않습니다.' if mode!='restore' else '복원 미리보기 • '+Path(path).name+' • 변경 적용 후 승인하세요.')
    ttk.Button(tools39,text='남은 변경 재시도',command=lambda:request(('retry39',list(base),list(draft))) if base and draft!=base else log('재시도할 변경이 없습니다.')).pack(side='right')
    for title,key in [('등급 우선 추천안','preset'),('순서만 정렬','sort'),('개인 3종 기본색','clear'),('역할 복원','restore')]:
        ttk.Button(tools39,text=title,command=lambda k=key:guarded(lambda:prepare39(k))).pack(side='left',padx=2)
    base=[];draft=[];persons=None
    def paint_roles():
        issues=guild.issues39(draft)
        count=sum(r!=stored for r,stored in zip(draft,base))
        msg=f'변경 {count}개 • '
        if not draft: msg=''
        elif issues: msg+=f'등급 색상 충돌 가능 {len(issues)}개 • '+', '.join(issues[:3])+(' 외' if len(issues)>3 else '')
        else: msg+='개인 역할과 등급 색상 충돌 없음' if any(r[1] in guild.STAFF for r in draft) else '상단 직책이 없습니다.'
        status39.set(msg)
        selected=rt.selection()
        rt.delete(*rt.get_children())
        pt.delete(*pt.get_children())
        stored={r[0]:r for r in base}
        for row in draft:
            i,n,p,h,c,lock=row
            diff=row!=stored[i]
            rt.insert('','end',iid=str(i),text=n,values=('ON' if h else 'OFF',f'#{c:06X}' if c else '기본',lock or ('변경' if diff else '가능')),tags=('locked',) if lock else ('dirty',) if diff else ())
        if selected and rt.exists(selected[0]):
            rt.selection_set(selected[0])
            rt.see(selected[0])
        if persons is None:
            pt.insert('','end',text='멤버 조회 권한 필요')
            return
        labels={r[0]:r[1] for r in draft}
        for i,ls in guild.groups_for(draft,persons).items():
            if not ls: continue
            parent=pt.insert('','end',text=labels.get(i,'기본 그룹')+'  ·  '+str(len(ls)),open=True,tags=('heading',))
            for n,c in ls:
                key=f'c{c}'
                pt.tag_configure(key,foreground=f'#{c:06X}' if c else fg)
                pt.insert(parent,'end',text=n,tags=(key,))
    def receive_roles(info):
        nonlocal persons
        rows,persons,force=info
        if not force and draft!=base:
            if rows!=base: locked_hint.set('서버 역할이 변경되었습니다. 새로고침 후 다시 설정하세요.')
        else:
            base[:]=rows
            draft[:]=rows
            locked_hint.set('역할을 선택한 뒤 설정하세요. 상위·연동 역할은 Discord에서 확인하세요.')
        paint_roles()
    def update35(cmd):
        if active or changing or not base: return
        if cmd=='reset': draft[:]=base
        elif cmd in ('all','none'):
            affected=0
            for j,(i,n,p,h,c,lock) in enumerate(draft):
                if not lock and n in guild.STAFF:
                    draft[j]=(i,n,p,cmd=='all',c,lock)
                    affected+=1
            locked_hint.set(f'관리 가능한 직책 {affected}개 선택 • 잠긴 역할 제외 • 적용 전 미리보기')
        else:
            if not rt.selection(): return log('먼저 왼쪽에서 역할을 선택하세요.')
            key=int(rt.selection()[0])
            j=next(k for k,r in enumerate(draft) if r[0]==key)
            i,n,p,h,c,lock=draft[j]
            if lock: return log(n+' • '+lock+' • Discord에서 확인하세요.')
            if cmd in ('up','down'):
                target=j+(-1 if cmd=='up' else 1)
                if not 0<=target<len(draft) or draft[target][5]: return log('이 위치로 이동할 수 없습니다.')
                other=draft[target]
                if any(sum(x[2]==v for x in draft)>1 for v in (p,other[2])): return log('동일 순위는 Discord에서 정렬하세요.')
                draft[j]=(*other[:2],p,*other[3:])
                draft[target]=(i,n,other[2],h,c,lock)
            else:
                if cmd=='default': c=0
                if cmd=='toggle': h=not h
                if cmd=='color':
                    chosen=colorchooser.askcolor(color=f'#{c:06X}' if c else '#88aaff',title=n,parent=root)[1]
                    if not chosen: return
                    c=int(chosen[1:],16)
                draft[j]=(i,n,p,h,c,lock)
        paint_roles()
    for title,key in [('분리 ON/OFF','toggle'),('직책 전체 ON','all'),('직책 전체 OFF','none'),('색상','color'),('기본색','default'),('▲','up'),('▼','down')]:
        ttk.Button(actions35,text=title,width=3 if len(title)==1 else 9,command=lambda k=key:update35(k)).pack(side='left',padx=2)
    def sync35():
        if base==draft or messagebox.askyesno('새로고침','미적용 변경을 버리고 새로고침할까요?',default='no'):
            request(('view35',))
    opbutton(lower35,'변경 적용',lambda:request(('display35',list(base),list(draft))))
    opbutton(lower35,'새로고침',sync35)
    ttk.Button(lower35,text='초기화',command=lambda:update35('reset')).pack(side='right')
    posts=tab('게시글 관리')
    def compose393():
        win=tk.Toplevel(root)
        win.title('새 투표 만들기')
        win.configure(bg=bg)
        win.geometry('650x620')
        win.transient(root)
        win.grab_set()
        bar=ttk.Frame(win)
        bar.pack(fill='x',padx=14,pady=12)
        durations={'1시간':1,'4시간':4,'8시간':8,'1일':24,'48시간':48,'3일':72,'7일':168}
        target=ttk.Combobox(bar,values=['공지사항','건의및투표'],state='readonly',width=14)
        target.current(0)
        target.pack(side='left')
        period=ttk.Combobox(bar,values=list(durations),state='readonly',width=8)
        period.set('7일')
        period.pack(side='left',padx=10)
        multi=tk.BooleanVar(master=win,value=False)
        ttk.Checkbutton(bar,text='복수 선택 허용',variable=multi).pack(side='left')
        bottom=ttk.Frame(win)
        bottom.pack(side='bottom',fill='x',padx=14,pady=12)
        def field(label,value,height):
            ttk.Label(win,text=label).pack(anchor='w',padx=14,pady=3)
            box=ScrolledText(win,height=height,wrap='word',bg=surface,fg=fg,insertbackground=fg,padx=8,pady=5,font=('Malgun Gothic',10))
            box.pack(fill='both',expand=True,padx=14)
            box.insert('1.0',value)
            return box
        body=field('안내문 · 선택 사항',"""📢 **신규 상단원 성장 지원 시기 투표**

1차 지원은 250레벨 음양사 또는 염력사 중 1기, 2차 지원은 전설장수 제작용 영혼이 봉인된 호리병 4개로 제안합니다.
기간은 모두 가입일 기준이며 2차 지원은 제작 준비 상황을 확인한 후 지급하는 안입니다. 다클라를 포함해 실제 이용자 한 명당 단계별 한 번씩 지원합니다.

적절한 지급 시기에 투표해 주세요. 추가 의견은 건의및투표 채널에 남겨 주세요.""",8)
        q=field('질문 · 300자 이내','신규 상단원의 1차·2차 성장 지원품은 언제 지급하는 것이 좋을까요?',2)
        a=field('보기 · 한 줄에 하나씩 2~10개 · 각 55자 이내',"""1차 가입 즉시 / 2차 7일 후
1차 7일 후 / 2차 14일 후
1차 7일 후 / 2차 30일 후
1차 14일 후 / 2차 30일 후
가입 기간보다 육성 진행도에 따라 지급""",7)
        def submit():
            if active or changing or syncbusy: return messagebox.showinfo('잠시 후 재시도','진행 중인 작업이 있습니다.',parent=win)
            args=('poll393',target.get(),body.get('1.0','end').strip(),q.get('1.0','end').strip(),tuple(v.strip() for v in a.get('1.0','end').splitlines() if v.strip()),durations[period.get()],multi.get())
            win.destroy()
            request(args)
        ttk.Label(bottom,text='기명 투표 · 기존 글 유지 · 전체 알림 차단').pack(side='left')
        ttk.Button(bottom,text='게시 전 확인',command=submit).pack(side='right')
    def section311(parent,title):
        ttk.Label(parent,text=title,font=('Malgun Gothic',11,'bold'),foreground=accent).pack(anchor='w',pady=(6,5))
    def action311(parent,title,helptext,label,callback):
        row=tk.Frame(parent,bg=surface,padx=12,pady=4)
        row.pack(fill='x',pady=2)
        opbutton(row,label,callback)
        tk.Label(row,text=title,anchor='w',bg=surface,fg=fg,font=('Malgun Gothic',10,'bold')).pack(fill='x')
        tk.Label(row,text=helptext,anchor='w',bg=surface,fg=muted).pack(fill='x')
    rights=tab('권한 관리')
    section311(rights,'권한 점검   ·   서버 설정을 변경하지 않습니다')
    action311(rights,'전체 채널','채널별 읽기·쓰기와 음성 채널 접속·발언 권한을 확인합니다.','전체 채널 권한 점검',lambda:request('audit398'))
    action311(rights,'초대 코드','초대할 수 있는 역할과 멤버를 확인합니다.','초대 권한 점검',lambda:request('invite310'))
    section311(rights,'권한 변경   ·   미리보기에서 승인한 후 적용됩니다')
    action311(rights,'공지사항과 상단규칙','대방·운영진과 관리 봇만 글을 작성하도록 설정합니다.','공지·규칙 쓰기 제한',lambda:request('notice398'))
    action311(rights,'서버로그','읽기 권한을 유지하고 상단 관리 봇만 게시하도록 설정합니다.','서버로그 봇만 작성',lambda:request('log310'))
    action311(rights,'운영진 전용 채널','대방·운영진과 관리 봇만 볼 수 있도록 설정합니다.','운영진 권한 설정',lambda:request(('private',)))
    ttk.Label(rights,text='서버 소유자와 관리자 권한 보유자는 채널 제한에서 제외됩니다.',foreground=muted).pack(anchor='w')
    polls311=tab('투표 관리')
    section311(polls311,'투표와 건의')
    action311(polls311,'새 투표','질문과 선택지, 투표 기간을 정하고 게시 전 내용을 확인합니다.','투표 만들기',compose393)
    action311(polls311,'건의및투표 안내판','건의 등록과 통합 설문을 이용할 안내판을 게시하거나 갱신합니다.','안내판 게시·갱신',lambda:request('board394'))
    caption(polls311,'통합 설문은 디스코드 건의및투표 채널의 안내판에서 만들 수 있습니다.')
    postbar=ttk.Frame(posts)
    postbar.pack(fill='x')
    postkey=ttk.Combobox(postbar,values=list(guild.TEMPLATES),state='readonly',width=16)
    postkey.pack(side='left')
    postkey.current(0)
    pin36=tk.BooleanVar(value=False)
    count36=tk.StringVar()
    desc36=tk.StringVar()
    ttk.Label(posts,textvariable=desc36,foreground=muted,wraplength=720).pack(fill='x',pady=6)
    foot=ttk.Frame(posts)
    foot.pack(side='bottom',fill='x',pady=6)
    ttk.Label(foot,textvariable=count36).pack(side='left')
    ttk.Checkbutton(foot,text='게시 후 고정',variable=pin36).pack(side='left',padx=5)
    editor=ScrolledText(posts,wrap='word',undo=True,relief='flat',height=6,bg=surface,fg=fg,insertbackground=accent,padx=12,pady=8)
    editor.pack(fill='both',expand=True)
    drafts=dict(guild.TEMPLATES)
    draftfile=Path('post-drafts.json')
    if draftfile.exists():
        try:
            saved_drafts=json.loads(draftfile.read_text('utf8'))
            drafts.update({k:v for k,v in saved_drafts.items() if k in drafts and isinstance(v,str)})
        except Exception: log('임시저장 파일을 확인하세요.')
    selected=[guild.PICK]
    def draft36():
        return editor.get('1.0','end-1c')
    def changed36(*unused):
        if editor.edit_modified():
            count36.set(f'{guild.size36(draft36())} / 2000')
            editor.edit_modified(False)
    editor.bind('<<Modified>>',changed36)
    def replace36(value):
        editor.delete('1.0','end')
        editor.insert('1.0',value)
        editor.edit_reset()
        editor.yview_moveto(0)
        count36.set(f'{guild.size36(value)} / 2000')
    def select36(event=None):
        if event:
            drafts[selected[0]]=draft36()
            selected[0]=postkey.get()
            pin36.set(False)
        k=selected[0]
        desc36.set('게시·수정은 기존 봇 글의 버튼 위에 본문을 넣습니다. 재게시는 새 글로 옮깁니다.' if k==guild.PICK else '채널마다 봇 안내문 한 건을 관리합니다. 기존 사용자 글은 유지됩니다. 예시의 운영 기준을 확인하세요.')
        replace36(drafts[k])
    select36()
    postkey.bind('<<ComboboxSelected>>',select36)
    def persist36():
        drafts[selected[0]]=draft36()
        tmp=draftfile.with_suffix('.tmp')
        tmp.write_text(json.dumps(drafts,ensure_ascii=False),'utf8')
        tmp.replace(draftfile)
        log('안내문 초안을 PC에 저장했습니다.')
        if leased and flag38.exists(): root.after(1600,lambda:sync38('auto'))
    def postaction(mode):
        if mode=='load' and not messagebox.askyesno('봇 글 불러오기','편집 중인 본문을 현재 봇 게시글로 바꿀까요?',default='no'): return
        if mode in ('save','again'): persist36()
        request(('post36',selected[0],draft36().strip(),mode,pin36.get()))
    def preview36(text,answer=None):
        win=tk.Toplevel(root)
        win.title('적용 전 확인' if answer else '안내문 미리보기')
        win.configure(bg=bg)
        win.geometry('660x520')
        win.transient(root)
        win.grab_set()
        def finish36(value):
            if answer is not None: answer.put(value)
            win.destroy()
        win.protocol('WM_DELETE_WINDOW',lambda:finish36(False))
        win.bind('<Escape>',lambda e:finish36(False))
        bottom=ttk.Frame(win,padding=10)
        bottom.pack(side='bottom',fill='x')
        ttk.Button(bottom,text='취소' if answer else '닫기',command=lambda:finish36(False)).pack(side='left')
        if answer is not None: ttk.Button(bottom,text='Discord에 적용',command=lambda:finish36(True)).pack(side='right')
        area=ScrolledText(win,wrap='word',bg=surface,fg=fg,padx=15,pady=10,relief='flat')
        area.pack(fill='both',expand=True)
        area.tag_configure('title',font=('Malgun Gothic',14,'bold'),foreground=accent)
        area.tag_configure('bold',font=('Malgun Gothic',10,'bold'))
        area.tag_configure('quote',foreground=muted)
        for line in text.splitlines():
            if line.startswith('# ' ) or line.startswith('## '): area.insert('end',line.lstrip('# ')+chr(10),'title')
            else:
                for j,s in enumerate(line.split('**')): area.insert('end',s,'bold' if j%2 else 'quote' if line.startswith('>') else ())
                area.insert('end',chr(10))
        area.configure(state='disabled')
    def reset36():
        if messagebox.askyesno('기본 안내문','현재 초안을 기본안으로 바꿀까요?',default='no'): replace36(guild.TEMPLATES[selected[0]])
    for label,fn in [('기본안',reset36),('초안 저장',persist36),('미리보기',lambda:preview36(draft36()+('\n\n⚔️ 사천왕 버튼 4개  ·  다중 선택 메뉴 3개' if selected[0]==guild.PICK else '')))]:
        ttk.Button(postbar,text=label,command=fn).pack(side='left',padx=2)
    opbutton(postbar,'봇 글 불러오기',lambda:postaction('load'))
    opbutton(foot,'게시·수정',lambda:postaction('save'))
    opbutton(foot,'기존 글 고정',lambda:postaction('pin'))
    opbutton(foot,'맨 아래 재게시',lambda:postaction('again'))
    import manager as M, os, pystray
    from tkinter import filedialog
    from PIL import Image,ImageDraw
    root.title('상단 관리인   /   __LOCAL_4__    '+M.config()['current'])
    root.geometry(f'{min(1100,root.winfo_screenwidth()-36)}x{min(790,root.winfo_screenheight()-80)}')
    root.minsize(970,655)
    active=False
    changing=False
    def guarded(fn):
        try: fn()
        except Exception as e: messagebox.showerror('작업 확인',str(e),parent=root)
    def leave(restart=False):
        nonlocal changing
        if syncbusy: return log("데이터 동기화가 끝나면 다시 시도하세요.")
        if active or changing:
            log('진행 중인 작업을 마친 뒤 다시 시도하세요.')
            return
        changing=True
        stop.set()
        root.withdraw()
        tray.stop()
        def finish():
            if busy: root.after(200,finish)
            elif leased and flag38.exists():
                def closejob():
                    try: guild.sync38(guild.SyncAPI(token38()),'release',True,device38)
                    except Exception: events.put(('close38',False))
                    else: events.put(('close38',True))
                threading.Thread(target=closejob,daemon=True).start()
            else: root.destroy()
        root.after(200,finish)
        root.restart=restart
    def switch(ver):
        if active or changing or syncbusy: return log('진행 중인 작업을 마친 뒤 다시 시도하세요.')
        if ver==M.config().get("previous"): M.write(dict(M.config(),github=False))
        M.activate(ver)
        leave(True)
    def rollback():
        v=M.config().get('previous')
        if not v: return log('이전 설치 버전이 없습니다.')
        if messagebox.askyesno('이전 버전 복구',f'{v} 버전으로 재시작할까요? 설정과 Discord 변경 사항은 유지됩니다.',default='no'):
            switch(v)
    def applyfile(p,auto=False):
        if active or changing or syncbusy: return log('진행 중인 작업을 마친 뒤 다시 시도하세요.')
        v,b=M.inspect_zip(p)
        if not auto and not messagebox.askyesno('업데이트',f'{p.name}\n버전 {v} 설치 후 재시작할까요?\n이 채팅에서 받은 신뢰할 수 있는 파일만 설치하세요.',default='no'): return
        M.stage(v,b)
        if auto: p.rename(p.with_suffix('.installed-'+M.uuid.uuid4().hex[:6]))
        switch(v)
    def choose():
        p=filedialog.askopenfilename(title='전용 업데이트 파일 선택',filetypes=[('업데이트','*.zip')])
        if p: applyfile(Path(p))
    def migrate():
        if busy: return log('연결 종료 후 설정을 가져오세요.')
        p=filedialog.askopenfilename(filetypes=[('기존 설정','__LOCAL_4__.json')])
        if p:
            M.migrate(Path(p))
            log('이전 완료 • 프로그램을 다시 실행하세요.')
    caption(box,'Windows 설정   ·   트레이로 보내면 봇이 계속 실행됩니다.')
    settings=ttk.Frame(box)
    settings.pack(fill='x')
    caption(updates,'GitHub   /   공개 배포 · 업데이트 토큰 불필요')
    ttk.Label(updates,textvariable=auto_state,foreground=accent).pack(anchor='w')
    ghbar=ttk.Frame(updates)
    ghbar.pack(fill='x',pady=8)
    caption(updates,'로컬 업데이트와 복구')
    toolbar=ttk.Frame(updates)
    toolbar.pack(fill='x')
    for label,fn in [('업데이트 ZIP 선택',choose),('업데이트 폴더',lambda:os.startfile(M.INBOX)),('이전 버전 복구',rollback),('설정 가져오기',migrate),('데이터 폴더',lambda:os.startfile(M.DATA))]:
        ttk.Button(settings if label in ('설정 가져오기','데이터 폴더') else toolbar,text=label,command=lambda f=fn:guarded(f)).pack(side='left',padx=2)
    options=ttk.Frame(box)
    options.pack(fill='x',pady=12)
    watching=tk.BooleanVar(value=M.config().get('watch',False))
    startup=tk.BooleanVar(value=M.shortcut(True)[1].exists())
    def watch():
        if watching.get() and not messagebox.askyesno('자동 업데이트','전용 폴더에 저장한 업데이트 ZIP은 확인 없이 실행됩니다.\n공유 폴더로 사용하지 말고 이 채팅에서 받은 파일만 넣으세요.\n자동 적용을 켤까요?',default='no'):
            watching.set(False)
        M.write(dict(M.config(),watch=watching.get()))
    ttk.Checkbutton(options,text='전용 폴더 자동 업데이트',variable=watching,command=watch).pack(side='left')
    ttk.Checkbutton(options,text='Windows 로그인 시 실행',variable=startup,command=lambda:guarded(lambda:M.link(True,startup.get()))).pack(side='left',padx=16)
    ttk.Label(options,text='창 닫기(X) = 프로그램 종료').pack(side='right')
    seen={}
    def monitor():
        if not changing:
            root.after(5000,monitor)
            if syncbusy: return
            if watching.get() and not active and root.grab_current() is None:
                for p in sorted(M.INBOX.glob('Geosang_Update_*.zip')):
                    try:
                        key=(p.stat().st_size,p.stat().st_mtime_ns)
                        if seen.get(p)!=key:
                            seen[p]=key
                            continue
                        if key in seen: continue
                        applyfile(p,True)
                        break
                    except Exception as e:
                        if p in seen: seen[seen[p]]=True
                        log('업데이트 보류 • '+p.name+' • '+str(e))
    im=Image.new('RGB',(64,64),'#20365e')
    ImageDraw.Draw(im).ellipse((14,14,50,50),fill='#50e4bb')
    tray=pystray.Icon('__LOCAL_4__',im,'상단 관리인',pystray.Menu(pystray.MenuItem('열기',lambda:events.put(('open',None)),default=True),pystray.MenuItem('종료',lambda:events.put(('exit',None)))))
    tray.run_detached()
    root.protocol('WM_DELETE_WINDOW',leave)
    root.after(5000,monitor)
    M.write(dict(M.config(),trial=False))
    import urllib.request,urllib.error,base64,hashlib,tempfile,zipfile
    def remote(ver,check):
        try:
            msg,data=download391(ver,M)
        except urllib.error.HTTPError as e:
            msg,data=f'공개 배포 조회 실패 HTTP {e.code} • 네트워크 또는 배포 상태 확인',None
        except Exception as e:
            msg,data='업데이트 검증 실패 • 기존 버전 유지 • '+type(e).__name__,None
        events.put(('github',(msg,data,check)))
    checking=False
    epoch=[0]
    def lookup():
        nonlocal checking
        if changing or checking: return
        gitstate.set('공개 배포 확인 중…')
        checking=True
        threading.Thread(target=remote,args=(M.config()['current'],epoch[0]),daemon=True).start()
    def configure():
        win=tk.Toplevel(root)
        win.configure(bg=bg)
        win.title('GitHub 자동 업데이트')
        win.transient(root)
        win.grab_set()
        ttk.Label(win,text='공개 배포 전용 • 업데이트 토큰 불필요\n데이터 동기화 인증은 동기화 탭에서 관리합니다.',padding=12).pack()
        auto=tk.BooleanVar(value=M.config().get('github',False))
        ttk.Checkbutton(win,text='시작 시 및 10분마다 확인하고 자동 설치·재시작',variable=auto).pack(pady=8)
        def commit():
            M.write(dict(M.config(),github=auto.get()))
            win.destroy()
            autolabel()
            lookup()
        ttk.Button(win,text='저장 및 확인',command=lambda:guarded(commit)).pack(pady=5)
    cloudtab=tab('동기화')
    cloudkey='Geosang__LOCAL_5__.Data.Only'
    flag38=Path('sync-enabled.local')
    devicefile=M.BASE/'sync-device.local'
    if not devicefile.exists(): guild.atomic_write(devicefile,guild.uuid.uuid4().hex.encode())
    device38=devicefile.read_text('ascii')
    syncbusy=False
    leased=0
    state38=tk.StringVar(value='마지막 동기화 • '+guild.local_info().get('last','아직 없음'))
    mode38=tk.StringVar()
    def show38():
        mode38.set('자동 동기화  '+('ON  ·  시작 시 및 5분 간격' if flag38.exists() else 'OFF'))
    show38()
    ttk.Label(cloudtab,text='Kais563 / __LOCAL_2__',font=('Malgun Gothic',13,'bold')).pack(anchor='w')
    ttk.Label(cloudtab,textvariable=mode38,foreground=accent).pack(anchor='w')
    caption(cloudtab,'데이터 저장소에만 Contents 읽기·쓰기가 허용된 GitHub 토큰을 등록하세요. 프로그램 업데이트 토큰과 별개입니다.')
    bar38=ttk.Frame(cloudtab)
    bar38.pack(fill='x')
    secret38=ttk.Entry(bar38,show='●',exportselection=False)
    secret38.pack(side='left',fill='x',expand=True)
    def token38(key=cloudkey):
        b=vault.CredRead(key,vault.CRED_TYPE_GENERIC,0)['CredentialBlob']
        if isinstance(b,bytes): b=b.decode('utf-16le' if b'\x00' in b else 'ascii')
        return b.strip('\ufeff\x00 \r\n')
    def store38():
        if syncbusy: return
        t=secret38.get().strip()
        if not t.startswith('github_pat_') or not t.isascii() or any(c.isspace() for c in t): return state38.set('데이터 전용 Fine-grained 토큰을 입력하세요.')
        sync38('test',t)
    def forget38():
        if syncbusy or busy or flag38.exists() or leased: return state38.set('연결을 종료하고 자동 동기화를 먼저 끄세요.')
        vault.CredDelete(cloudkey,vault.CRED_TYPE_GENERIC,0)
        state38.set('이 PC의 데이터 토큰 삭제 완료')
    ttk.Button(bar38,text='토큰 저장 및 확인',command=lambda:guarded(store38)).pack(side='left',padx=4)
    ttk.Button(bar38,text='저장 토큰 재확인',command=lambda:guarded(lambda:sync38('test'))).pack(side='left',padx=4)
    ttk.Button(bar38,text='토큰 삭제',command=lambda:guarded(forget38)).pack(side='left')
    ttk.Label(cloudtab,textvariable=state38,wraplength=720,padding=(0,9),foreground=accent).pack(anchor='w')
    row38=ttk.Frame(cloudtab)
    row38.pack(fill='x')
    caption(cloudtab,'처음에는 기존 PC에서 첫 저장 → 앱 완전 종료 → 새 PC에서 불러오기 순서로 진행하세요.\n동기화 대상은 지원 신청서·설정·지원품 지급 이력·통합 설문·응답, 역할·채널 ID, 저장한 초안, 게시·직책 이력, 설정 백업, 수습 자동 지정 설정입니다.\nPC의 인증 정보와 개인 채널 대화는 제외됩니다. 같은 저장소에 접근하는 사람은 백업 내용을 볼 수 있습니다.')
    tools38=ttk.Frame(cloudtab)
    tools38.pack(fill='x')
    caption(cloudtab,'충돌 시 자동 덮어쓰지 않습니다. 불러오기 전의 PC 데이터는 sync-backups에 보관합니다.\n복구는 로컬 파일에만 적용됩니다. 동기화된 다른 PC를 사용할 때는 이전 앱을 종료하세요.')
    def reload38():
        restore49()
        refresh49()
        dashboard4()
        drafts.clear()
        drafts.update(guild.TEMPLATES)
        if draftfile.exists(): drafts.update(json.loads(draftfile.read_text('utf8')))
        select36()
        history34()
    def restore38():
        if busy or syncbusy or active: return state38.set('연결을 종료한 뒤 복구하세요.')
        f=filedialog.askopenfilename(initialdir=str(guild.BACKUPS.resolve()),filetypes=[('백업','*.json')])
        if not f: return
        if Path(f).resolve().parent!=guild.BACKUPS.resolve(): return state38.set('sync-backups 폴더의 백업만 선택하세요.')
        if not messagebox.askyesno('복구','자동 동기화를 끄고 현재 PC 설정을 이 백업으로 교체할까요? 미저장 편집 내용은 사라집니다.',default='no'):return
        flag38.unlink(missing_ok=True)
        show38()
        guild.replace38(guild.snapshot38(),json.loads(Path(f).read_text('utf8')))
        reload38()
        state38.set('로컬 복구 완료 • 설정 확인 후 자동 동기화를 켜세요.')
    def sync38(mode,candidate=None):
        nonlocal syncbusy
        if active or changing or syncbusy: return
        if mode in ('pull','first','boot','on') and busy: return state38.set('연결 설정 → 연결 종료 후 다시 시도하세요.')
        if mode in ('auto','boot') and not flag38.exists(): return
        if mode=='manual' and not flag38.exists():
            return state38.set('기존 PC 첫 저장, 새 PC 불러오기 또는 자동 ON으로 먼저 연결하세요.')
        if mode=='off':
            if busy: return state38.set('Discord 연결 종료 후 동기화를 끄세요.')
            flag38.unlink(missing_ok=True)
            show38()
            if not leased: return state38.set('자동 동기화 꺼짐')
            mode='release'
        try: t=candidate or token38()
        except Exception: return state38.set('데이터 토큰을 먼저 등록하세요.')
        msg={'first':'지정된 비공개 저장소에 현재 설정·초안·이력 및 백업을 처음 올립니다.', 'pull':'현재 PC 설정과 초안을 원격 데이터로 교체합니다. 미저장 편집은 사라집니다.', 'on':'기존 연결 기준으로 양쪽의 변경 사항을 확인합니다.'}
        if mode in msg and not messagebox.askyesno('데이터 동기화',msg[mode]+'\n성공하면 자동 동기화가 켜집니다. 진행할까요?',default='no'):return
        if candidate: secret38.delete(0,'end')
        state38.set('비공개 저장소와 데이터 확인 중…')
        syncbusy=True
        offline=not busy
        def job():
            try:
                result=guild.sync38(guild.SyncAPI(t),mode,offline,device38)
                if candidate:
                    try:
                        vault.CredWrite(dict(Type=vault.CRED_TYPE_GENERIC,TargetName=cloudkey,UserName='Kais563',CredentialBlob=t,Persist=vault.CRED_PERSIST_LOCAL_MACHINE),0)
                        if token38()!=t: raise ValueError()
                    except Exception: raise guild.SyncIssue('읽기 성공 • Windows 자격 증명 저장 또는 재확인 실패')
                    result=('토큰 저장 완료 • '+result[0],False,0)
                events.put(('sync38',(mode,result,None)))
            except Exception as e:
                detail=str(e) if isinstance(e,guild.SyncIssue) else '전송 중단 • '+type(e).__name__
                if mode=='test': detail=('입력값 검사 • 저장 안 됨 • ' if candidate else '저장값 검사 • ')+detail
                events.put(('sync38',(mode,None,detail)))
        threading.Thread(target=job,daemon=True).start()
    def syncresult(mode,result,error):
        nonlocal syncbusy,leased
        syncbusy=False
        if error:
            if mode!='test':
                if busy and ('다른 PC' in error or '충돌' in error or '전송 차단' in error or time.time()>=leased): halt()
                if mode=='release': leased=0
            state38.set(error)
            log(error)
            if mode=='boot': navigate(cloudtab)
            return
        msg,changed,until=result
        if mode!='test':
            leased=until
            if mode in ('pull','first','on'): flag38.touch()
            show38()
            if changed: reload38()
        state38.set(msg)
        log(msg)
        if mode in ('first','pull','boot','on'):
            try: saved_token=load()
            except Exception: navigate(box)
            else:
                remember.set(True)
                begin(saved_token)
    for parent,label,command in [(row38,'기존 PC 첫 저장','first'),(row38,'불러오기','pull'),(row38,'지금 동기화','manual'),(tools38,'자동 ON','on'),(tools38,'자동 OFF','off')]:
        ttk.Button(parent,text=label,command=lambda k=command:sync38(k)).pack(side='left',padx=3)
    ttk.Button(tools38,text='백업 복구',command=lambda:guarded(restore38)).pack(side='left',padx=3)
    def clock38():
        if flag38.exists() and busy and time.time()>=leased: halt()
        root.after(10000,clock38)
    def tick38():
        root.after(300000,tick38)
        if flag38.exists() and not root.grab_current(): sync38('auto')
    root.after(10000,clock38)
    root.after(300000,tick38)
    def tick():
        if M.config().get('github'): lookup()
        root.after(600000,tick)
    def received(x):
        msg,b,gen=x
        if gen!=epoch[0] or changing: return
        ok=msg.startswith(('최신 버전','새 버전'))
        gitstate.set(('연결됨' if ok else '확인 실패')+time.strftime('  %H:%M:%S'))
        latest.set(msg.split()[-1] if ok else '—')
        log(msg)
        if not b: return
        if active or syncbusy or root.grab_current() is not None:
            log('작업이 끝난 뒤 GitHub 확인을 다시 눌러 주세요.')
            return
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'GitHub.zip'
            p.write_bytes(b)
            applyfile(p,M.config().get('github',False))
    caption(updates,'업데이트 내역')
    changes311=ScrolledText(updates,wrap='word',height=5,bg=surface,fg=fg,relief='flat',padx=12,pady=8,spacing3=6)
    changes311.pack(fill='both',expand=True)
    for item in ['4.9.7    전당포 상위 권한 반영 및 직책별 권한 변경','4.9.6    전당포 비공개 채널 생성과 담당자 권한 적용 분리','4.9.5    전당포 권한 사전 점검 및 50013 오류 단계 표시','4.9.4    전당포 미리보기 동명 채널 충돌 수정','4.9.3    전당포 채널과 권한 설정 · 비공개 대여 신청방','4.9.2    지원내역 자동 게시 · 3차 신청 · 상시 지급 기록','4.9.1    지원센터 채널 최초 자동 생성 및 복구','4.9.0    지원센터 · 신청과 승인 · 지급 이력 · 통계 및 결과 알림','4.4.0    대시보드 · 승급 검토 · 서버로그 · 지원품 기록 · 투표 통계','3.11.0    메뉴 5개로 정리 · 권한 관리와 투표 관리 분리','3.10.0    초대 권한 점검 및 서버로그 봇 전용 작성','3.9.9    채널별 권한표와 멤버별 상세 보기','3.9.8    공지·규칙 작성 제한 및 전체 채널 권한 점검','3.9.7    통합 설문 생성 직책 제한 · 빈 양식과 지원 예시 분리','3.9.6    통합 설문 · 항목별 집계와 자동 마감','3.9.5    Discord 및 PC 투표 기간에 48시간 추가','3.9.4    Discord 건의 및 투표 안내판 · 생성과 결과 조회','3.9.3    공지사항·건의및투표 채널 투표 생성','3.9.2    자유공간 공개 개인일지 생성 및 중복 확인','3.9.1    공개 배포 자동 업데이트 • 업데이트 토큰 불필요','3.9.0    등급 우선 정렬, 개인 역할 기본색, 색상 충돌 확인 및 역할 복원','3.8.2    404 발생 시 계정 및 비공개 저장소 목록 교차 확인','3.8.1    데이터 토큰 사전 검증 및 저장소·파일 접근 오류 구분','3.8.0    비공개 데이터 동기화 및 작업 이력 복구','3.7.0    멤버별 개인공간 분리 및 비공개 일지·메모 생성','3.6.1    도방·대행수·행수 추가 및 직책별 분리 표시 지원','3.6.0    게시글 관리, 역할 안내 통합, 고정 및 재게시','3.5.0    역할별 멤버 분리 표시, 색상·순서와 목록 미리보기','3.4.0    멤버와 직책 관리, 수습 자동 지정, 색상과 운영진 채널 설정','3.3.0    자율 역할 21개, 직책 6개, 역할선택 채널 안내','3.2.0    채널 검색과 권한 필터, 사천왕 역할 상태, 연결 상태와 기록 분리','3.1.2    GitHub 주소 및 오류 진단 수정','3.1.1    Windows 토큰 저장 형식 수정','3.1.0    GitHub 자동 업데이트 지원']:
        changes311.insert('end',item+'\n')
    changes311.configure(state='disabled')
    changes311.yview_moveto(0)
    ttk.Button(ghbar,text='GitHub 설정',command=configure).pack(side='left')
    ttk.Button(ghbar,text='GitHub 확인',command=lookup).pack(side='left',padx=6)

    home=tab('운영 현황')
    profiles={}
    online4=tk.BooleanVar(value=False)
    health4=[]
    kpi=[tk.StringVar(value='—') for _ in range(4)]
    cards=ttk.Frame(home)
    cards.pack(fill='x')
    for idx,(label,dest) in enumerate(zip(('상단원','승급 검토','전체 채널','진행 중 설문'),('멤버','승급 검토','채널 현황','결과 통계'))):
        cards.columnconfigure(idx,weight=1,uniform='card')
        block=tk.Frame(cards,bg=surface,padx=13,pady=10,cursor='hand2')
        block.grid(row=0,column=idx,padx=3,sticky='ew')
        tk.Label(block,text=label,fg=muted,bg=surface).pack(anchor='w')
        tk.Label(block,textvariable=kpi[idx],fg=accent,bg=surface,font=('Malgun Gothic',17,'bold')).pack(anchor='w')
        for part in [block,*block.winfo_children()]: part.bind('<Button-1>',lambda e,key=dest:navigate(tab(key)))
    section311(home,'빠른 실행')
    def quick4(dest):
        if dest=='게시글 관리' and selected[0]!='공지사항':
            postkey.set('공지사항')
            select36(True)
        navigate(tab(dest))
    shortcuts=ttk.Frame(home)
    shortcuts.pack(fill='x')
    for i,(label,dest) in enumerate([('공지 작성','게시글 관리'),('투표 관리','투표 관리'),('직책 변경','멤버'),('지원품 기록','지원품 지급'),('권한 점검','권한 관리'),('동기화','동기화')]):
        shortcuts.columnconfigure(i%3,weight=1,uniform='quick')
        ttk.Button(shortcuts,text=label,command=lambda key=dest:quick4(key)).grid(row=i//3,column=i%3,sticky='ew',padx=3,pady=3)
    homebar=ttk.Frame(home)
    homebar.pack(fill='x',pady=(10,4))
    opbutton(homebar,'현황 갱신',lambda:request('check'))
    section311(homebar,'확인할 사항')
    def text4(parent):
        t=ScrolledText(parent,height=4,bg=surface,fg=fg,wrap='word',padx=12,pady=9,relief='flat',spacing3=5,state='disabled')
        t.pack(fill='both',expand=True)
        return t
    def fill4(w,s):
        w.configure(state='normal')
        w.delete('1.0','end')
        w.insert('end',s)
        w.configure(state='disabled')
        w.yview_moveto(0)
    alerts=text4(home)
    review=tab('승급 검토')
    caption(review,'디스코드 가입 후 14일이 지난 수습상단원입니다. 직책 변경은 미리보기에서 승인해야 합니다.')
    candidates=ttk.Treeview(review,columns=('name','date','days'),show='headings',height=5,selectmode='browse')
    for k,l in zip(candidates['columns'],('상단원','가입일','경과 일수')):
        candidates.heading(k,text=l)
    def promote4():
        sel=candidates.selection()
        if not sel or not profiles.get(sel[0],[None]*4)[3]: return log('승급 검토 대상을 선택하세요.')
        navigate(people)
        query.set('')
        listing.selection_set(sel[0])
        listing.see(sel[0])
        choice.set(guild.STAFF[6])
        detail()
    reviewbar=ttk.Frame(review)
    reviewbar.pack(side='bottom',fill='x',pady=6)
    opbutton(reviewbar,'멤버 화면에서 검토',promote4)
    opbutton(reviewbar,'새로고침',lambda:request('check'))
    sb4=ttk.Scrollbar(review,command=candidates.yview)
    candidates.configure(yscrollcommand=sb4.set)
    sb4.pack(side='right',fill='y')
    candidates.pack(fill='both',expand=True)
    def profile4():
        sel=listing.selection()
        if not sel or sel[0] not in profiles: return log('봇을 제외한 멤버를 선택하세요.')
        uid=sel[0]
        name,date,days,eligible,staff=profiles[uid]
        roles4=roster[uid][4]
        cfg=guild.read()
        rooms=', '.join(v[1] for k,v in guild.ROOMS.items() if cfg.get(guild.room_key(uid,k))) or '미등록'
        items=[name+'   ·   '+roster[uid][3], '가입일  '+date+'   ·   '+(str(days)+'일 경과' if days is not None else '경과일 미확인'), '수습 승급 검토 대상' if eligible else '수습 승급 검토 대상 아님','개인공간  '+rooms,'보유 역할  '+roles4,'','지원품 지급 내역']
        items+=[r['date']+'  '+r['stage']+'  '+r['item'] for r in guild.aid4() if r['uid']==uid] or ['기록 없음']
        items+=['','직책 변경 이력']
        if guild.HISTORY.exists():
            for line in reversed(guild.HISTORY.read_text('utf8').splitlines()):
                r=json.loads(line)
                if r.get('id')==uid: items.append(str(r['time'])+'  '+r['action']+'  '+str(r['before'])+' → '+str(r['after']))
        w=tk.Toplevel(root,bg=bg)
        w.title(name+' · 상단원 정보')
        w.geometry('590x470')
        fill4(text4(w),'\n'.join(items))
    ttk.Button(top,text='상세 프로필',command=lambda:guarded(profile4)).pack(side='right')
    listing.bind('<Double-1>',lambda e:guarded(profile4))
    aidtab=tab('지원품 지급')
    caption(aidtab,'게임에서 지급한 뒤 기록하세요. 같은 멤버와 단계는 한 번만 등록됩니다. 데이터 동기화 시 비공개 저장소에 포함됩니다.')
    aidline=ttk.Frame(aidtab)
    aidline.pack(fill='x')
    recipient=ttk.Combobox(aidline,state='readonly',width=29)
    recipient.pack(side='left')
    phase=ttk.Combobox(aidline,state='readonly',values=(*guild.STAGES,'상시'),width=7)
    phase.pack(side='left',padx=6)
    phase.current(0)
    product=ttk.Combobox(aidtab,values=('250레벨 음양사','250레벨 염력사','영혼이 봉인된 호리병 4개'))
    product.pack(fill='x',pady=8)
    caption(aidtab,'목록에서 선택하거나 실제 지급한 물품과 수량을 직접 입력하세요.')
    ledger=text4(aidtab)
    recipients={}
    def details492(name):
        from tkinter import simpledialog
        staff=simpledialog.askstring('지원내역 공개 기록','공개할 지급 담당자 닉네임 (필수)',parent=root)
        if staff is None: return
        back=simpledialog.askstring('지원내역 공개 기록','회수 물품과 수량 (없으면 빈칸)',parent=root)
        if back is None: return
        if not staff.strip() or len(staff)>32 or len(back)>120: raise ValueError('담당자 1~32자, 회수 내역 120자 이하')
        if not messagebox.askyesno('지원내역 공개 확인',f'지급 대상 {name} · 담당 {staff} · 회수 {back or "없음"}\n차수·지급 물품과 함께 지원내역 채널에 게시할까요?',default='no'): return
        return dict(name=name,staff=staff.strip(),back=back.strip())
    def save4():
        if syncbusy or changing or active: return log('진행 중인 작업이 끝난 뒤 기록하세요.')
        uid=recipients.get(recipient.get())
        item=product.get().strip()
        stage=phase.get()
        if not uid or not item: raise ValueError('상단원과 지급 물품을 확인하세요.')
        if not messagebox.askyesno('지급 기록',recipient.get()+'\n'+stage+'  '+item+'\n이미 지급한 내역을 기록할까요?',default='no'): return
        if syncbusy or changing or uid not in profiles: raise ValueError('멤버와 동기화 상태를 다시 확인하세요.')
        meta=details492(profiles[uid][0])
        if not meta: return
        if active or syncbusy or changing: raise ValueError('작업 완료 후 다시 시도하세요.')
        guild.issue4(uid,stage,item,meta=meta)
        if online4.get(): request('publish492')
        product.set('')
        dashboard4()
        log('지급 기록 저장 완료')
        if leased and flag38.exists(): root.after(1600,lambda:sync38('auto'))
    ttk.Button(aidline,text='지급 내역 기록',command=lambda:guarded(save4)).pack(side='right')
    logtab=tab('서버로그')
    state4=tk.StringVar()
    ttk.Label(logtab,textvariable=state4,foreground=accent).pack(anchor='w',pady=7)
    action311(logtab,'서버로그 자동 게시','가입·퇴장, 역할 변경, 채널 변경을 기록합니다.','자동 게시 켜기 / 끄기',lambda:request('toggle4'))
    caption(logtab,'봇 연결 중에만 작동합니다. 한 PC에서만 켜세요. 퇴장 사유는 구분하지 않습니다.\n대화 본문은 수집하지 않습니다. 전체 공개 채널이면 게시를 보류합니다.')
    ttk.Button(logtab,text='서버로그 권한 확인',command=lambda:navigate(rights)).pack(anchor='w')
    results=tab('결과 통계')
    statbar=ttk.Frame(results)
    statbar.pack(fill='x')
    native_text4=tk.StringVar(value='일반 투표 조회를 누르면 공지사항과 건의및투표 채널별 최근 메시지 300개를 확인합니다.')
    opbutton(statbar,'일반 투표 조회',lambda:request('native4'))
    ttk.Button(statbar,text='설문 갱신',command=lambda:guarded(chart4)).pack(side='right')
    caption(results,'통합 설문은 문항별 응답 수, 일반 투표는 전체 득표 수를 기준으로 비율을 계산합니다.')
    stats=text4(results)
    def chart4():
        import re
        data='통합 설문\n\n'+guild.results4()+'\n\n일반 투표\n\n'+native_text4.get()
        if stats.get("1.0","end-1c") and getattr(stats,"last4",None)==data: return
        stats.last4=data
        fill4(stats,data)
        stats.configure(state='normal')
        for i,line in reversed(list(enumerate(data.splitlines(),1))):
            match=re.search(r'표 \(([0-9.]+)%\)$',line)
            if match:
                stats.insert(f'{i}.end','  '+'━'*round(float(match[1])/5),'bar')
        stats.tag_configure('bar',foreground=accent)
        stats.configure(state='disabled')
        stats.yview_moveto(0)
    attempted491=False
    support491=tk.StringVar(value='봇 연결 대기')
    bankpage=tab('전당포 설정')
    caption(bankpage,'🏦 상단 전당포   |   새 설정을 선택한 뒤 미리보기에서 적용하세요. 초기 선택값은 현재 서버 상태와 다를 수 있습니다.')
    caption(bankpage,'담당 직책은 네 채널 모두 작성 가능합니다. 서버 소유자와 관리자는 항상 접근할 수 있습니다.')
    staffline=ttk.Frame(bankpage)
    staffline.pack(anchor='w',pady=6)
    officers={}
    for n in guild.STAFF[:5]:
        officers[n]=tk.BooleanVar(value=n in guild.STAFF[:2])
        ttk.Checkbutton(staffline,text=n,variable=officers[n]).pack(side='left',padx=3)
    caption(bankpage,'상단원 열람·작성은 수습상단원, 상단원, 정예상단원 역할에 적용됩니다.')
    bankmodes=[]
    for j,name in enumerate(guild.ROOMS493):
        bar493=ttk.Frame(bankpage)
        bar493.pack(fill='x',pady=4)
        ttk.Label(bar493,text=name,width=25).pack(side='left')
        box493=ttk.Combobox(bar493,state='readonly',values=guild.ACCESS493[:(3,2,3,1)[j]],width=18)
        box493.current((1,1,1,0)[j])
        box493.pack(side='left')
        bankmodes.append(box493)
    bankopen=tk.BooleanVar(value=False)
    ttk.Checkbutton(bankpage,text='비공개 신청방 개설 버튼 활성화 (봇 연결 필요)',variable=bankopen).pack(anchor='w',pady=8)
    caption(bankpage,'신청방은 신청자와 담당자만 사용합니다. 기존 신청방의 권한 변경·종료는 Discord에서 관리하세요.')
    bankline=ttk.Frame(bankpage)
    bankline.pack(fill='x')
    def updatebank():
        request(('bank493',[n for n,v in officers.items() if v.get()],[w.current() for w in bankmodes],bankopen.get()))
    opbutton(bankline,'채널 생성·권한 적용 미리보기',updatebank)
    bankstate=tk.StringVar(value='기본값은 접수 닫힘입니다. 적용 전에는 서버에 변경이 없습니다.')
    ttk.Label(bankpage,textvariable=bankstate,wraplength=670,foreground=accent).pack(anchor='w',pady=8)
    center=tab('지원 설정')
    ttk.Label(center,textvariable=support491,foreground=accent,wraplength=730).pack(anchor='w')
    section311(center,'신규 상단원 성장 지원')
    caption(center,'투표 결과를 확인한 뒤 접수를 켜세요. 가입 후 0일은 즉시 신청입니다. 품목과 수량을 한 줄에 하나씩 입력하세요.')
    editors49=[]
    columns49=ttk.Frame(center)
    columns49.pack(fill='x')
    for j in range(3):
        group49=ttk.Frame(columns49,padding=8)
        group49.pack(side='left',expand=True,fill='both')
        active49=tk.BooleanVar()
        ttk.Checkbutton(group49,text=guild.STAGES[j]+' 신청 받기',variable=active49).pack(anchor='w')
        days49=ttk.Entry(group49,width=8)
        ttk.Label(group49,text='디스코드 가입 후 경과일').pack(anchor='w',pady=(8,2))
        days49.pack(anchor='w')
        items49=ScrolledText(group49,width=20,height=4,bg=surface,fg=fg,insertbackground=fg,relief='flat',padx=5,pady=5)
        items49.pack(fill='x',pady=6)
        prior49=tk.BooleanVar()
        if j: ttk.Checkbutton(group49,text='1차 지급 완료 후에만 신청',variable=prior49).pack(anchor='w')
        editors49.append((active49,days49,items49,prior49))
    def restore49():
        for (enabled,days,items,prior),rule in zip(editors49,guild.desk49()['rules']):
            enabled.set(rule['enabled'])
            days.delete(0,'end')
            days.insert(0,str(rule['days']))
            items.delete('1.0','end')
            items.insert('1.0','\n'.join(rule['items']))
            prior.set(rule['prior'])
    def apply49():
        rules=[]
        for enabled,days,items,prior in editors49:
            if not days.get().strip().isdecimal(): raise ValueError('가입 경과일은 정수로 입력하세요.')
            rules.append(dict(enabled=enabled.get(),days=int(days.get()),items=[s.strip() for s in items.get('1.0','end').splitlines() if s.strip()],prior=prior.get()))
        request(('setup49',guild.rules49(rules)))
    start49=ttk.Frame(center)
    start49.pack(fill='x',pady=6)
    opbutton(start49,'채널 생성·복구',lambda:request('channels491'))
    opbutton(start49,'안내문·신청 버튼 적용',lambda:guarded(apply49))
    ttk.Button(start49,text='저장값 복원',command=lambda:guarded(restore49)).pack(side='right')
    opbutton(start49,'게시 재시도',lambda:request('publish492'))
    caption(center,'채널 생성·복구 시 지원내역을 만들고 대기 건을 게시합니다. 기존 지급 이력은 공개하지 않습니다.')
    caption(center,'신청자 정보와 신청 사유는 이 프로그램 및 데이터 저장소 접근자가 볼 수 있습니다. 부계정 여부는 직접 확인하세요.')
    queue49=tab('신청 관리')
    count49=tk.StringVar()
    line49=ttk.Frame(queue49)
    line49.pack(fill='x',pady=4)
    ttk.Label(line49,textvariable=count49,foreground=accent).pack(side='left')
    only49=tk.BooleanVar(value=True)
    ttk.Button(line49,text='새로고침',command=lambda:guarded(refresh49)).pack(side='right')
    ttk.Checkbutton(line49,text='진행 중만',variable=only49,command=lambda:guarded(refresh49)).pack(side='right')
    frame49=ttk.Frame(queue49)
    frame49.pack(fill='x')
    tickets=ttk.Treeview(frame49,columns=('date','member','char','stage','item','status'),show='headings',height=5,selectmode='browse')
    for k,l,width in zip(tickets['columns'],('접수일','닉네임','캐릭터','단계','신청 품목','상태'),(125,100,108,46,190,90)):
        tickets.heading(k,text=l)
        tickets.column(k,width=width,minwidth=42)
    y49=ttk.Scrollbar(frame49,command=tickets.yview)
    tickets.configure(yscrollcommand=y49.set)
    y49.pack(side='right',fill='y')
    tickets.pack(fill='x',expand=True)
    desc49=tk.StringVar(value='신청을 선택하면 가입일과 신청 사유를 확인할 수 있습니다.')
    ttk.Label(queue49,textvariable=desc49,wraplength=720,foreground=muted).pack(anchor='w',pady=7)
    def selected49():
        sel=tickets.selection()
        return next((r for r in guild.desk49()['records'] if sel and r['id']==sel[0]),None)
    def detail49(*args):
        row=selected49()
        if row:
            desc49.set('가입 '+row['joined']+'  ·  ID '+row['uid']+'  ·  신청 당시 조건 '+str(row['rule']['days'])+'일  ·  '+(row['reason'] or '사유 없음'))
        else: desc49.set('신청을 선택하세요.')
    tickets.bind('<<TreeviewSelect>>',detail49)
    def process49(state):
        row=selected49()
        if not row: raise ValueError('신청을 먼저 선택하세요.')
        msg=row['name']+'  /  '+row['char']+'\n'+row['stage']+'  '+row['item']+'\n'
        msg+=('게임에서 실제로 전달한 것이 맞습니까? 지급 이력에 등록됩니다.' if state=='지급 완료' else state+' 상태로 변경할까요?')
        if messagebox.askyesno('신청 처리',msg+'\n신청자에게 결과 DM을 보냅니다.',default='no'):
            meta=None
            if state=='지급 완료':
                meta=details492(row['char'])
                if not meta: return
            request(('process49',row['id'],state,meta))
    actions49=ttk.Frame(queue49)
    actions49.pack(fill='x')
    for label49,state49 in [('지급 완료','지급 완료'),('승인','지급 예정'),('검토 시작','검토 중'),('반려','반려')]:
        opbutton(actions49,label49,lambda state=state49:guarded(lambda:process49(state)))
    caption(queue49,'게임에서 물품을 직접 전달한 후 지급 완료를 누르세요. 승인은 지급 예정으로 표시됩니다.')
    totals49=text4(tab('지원 통계'))
    def refresh49():
        from collections import Counter
        d=guild.desk49()
        rows=d['records']
        paid=guild.aid4()
        sel=tickets.selection()
        tickets.delete(*tickets.get_children())
        for row in reversed(rows):
            if only49.get() and row['status'] not in guild.OPEN49: continue
            tickets.insert('','end',iid=row['id'],values=(row['date'].replace('T',' '),row['name'],row['char'],row['stage'],row['item'],row['status']))
        if sel and tickets.exists(sel[0]): tickets.selection_set(sel[0])
        detail49()
        n=sum(r['status'] in guild.OPEN49 for r in rows)
        count49.set(f'신청 {len(rows)}건    진행 중 {n}건    누적 지급 {len(paid)}건    게시 대기 {len(guild.pending492())}건')
        lines=[count49.get(),'']
        for title,counts49 in [('신청 상태',Counter(r['status'] for r in rows)),('월별 지급',Counter(r['date'][:7] for r in paid)),('품목별 지급',Counter(r['item'] for r in paid))]:
            lines+=[title]+[str(k)+'   '+str(v)+'건' for k,v in sorted(counts49.items(),reverse=True)]+['']
        fill4(totals49,'\n'.join(lines))
        product.configure(values=[v for r in d['rules'] for v in r['items']])
    def watch49():
        try:
            sig=(tuple(p.stat().st_mtime_ns if p.exists() else None for p in (guild.DESK,guild.AID4)),only49.get())
            if getattr(watch49,'sig',None)!=sig:
                refresh49()
                watch49.sig=sig
        except Exception: count49.set('지원 데이터 읽기 오류 • 작업 기록 확인')
        root.after(3000,watch49)
    guarded(restore49)
    watch49()

    def dashboard4():
        notes=list(health4)+[support491.get()]
        state4.set('이 PC 자동 게시  '+(('켜짐' if online4.get() else '연결 대기') if guild.LOG4.exists() else '꺼짐'))
        due=[u for u,p in profiles.items() if p[3]]
        kpi[0].set(str(len(profiles))+'명' if online4.get() else '—')
        kpi[1].set(str(len(due))+'명' if online4.get() else '—')
        kpi[2].set(str(sum(len(rows) for _,rows in snapshot))+'개' if snapshot else '—')
        if not online4.get(): notes.append('멤버 정보 대기 중 • 봇 연결과 Server Members Intent를 확인하세요.')
        seniors=[p[0] for uid,p in profiles.items() if p[2]!=None and roster.get(uid,('','','',''))[3]==guild.STAFF[6] and guild.months4(p[1])]
        if seniors: notes.append('가입 3개월 이상 · 기여도 검토  '+', '.join(seniors))
        if due: notes.append('승급 검토  ·  '+', '.join(profiles[u][0] for u in due))
        selected4=candidates.selection()
        candidates.delete(*candidates.get_children())
        for u in sorted(due,key=lambda uid:-profiles[uid][2]):
            candidates.insert('','end',iid=u,values=profiles[u][:3])
        if selected4 and selected4[0] in due: candidates.selection_set(selected4[0])
        recipients.clear()
        recipients.update({p[0]+' · '+u:u for u,p in profiles.items()})
        recipient.configure(values=list(recipients))
        if recipient.get() not in recipients: recipient.set('')
        try:
            notes.append('지원 관리  ·  '+count49.get())
            rows=guild.aid4()
            fill4(ledger,'\n'.join(r['date'].replace('T',' ')+'   '+profiles.get(r['uid'],[r['uid']])[0]+'   '+r['stage']+'   '+r['item'] for r in reversed(rows)) or '아직 기록된 지급 내역이 없습니다.')
            notes.append('누적 지원 기록  '+str(len(rows))+'건   ·   운영 직책 '+(str(sum(p[4] for p in profiles.values()))+'명' if online4.get() else '미조회'))
        except Exception: notes.append('지원 기록 파일을 확인하세요.')
        try:
            current=[s for s in guild.surveys().values() if not s.get('removed') and not guild.expired(s)]
            kpi[3].set(str(len(current))+'건')
            notes.extend('24시간 내 마감  ·  '+s['title'] for s in current if s['end']-time.time()<=86400)
            chart4()
        except Exception: notes.append('설문 파일을 확인하세요.')
        if latest.get() not in ('—',version,'') and latest.get()[0].isdigit(): notes.append('저장소 버전  '+latest.get()+'  ·  환경설정 → 업데이트')
        fill4(alerts,'\n'.join(notes+[state4.get(),state38.get()]))
    def refresh4():
        dashboard4()
        root.after(60000,refresh4)
    refresh4()

    root.after(3500,tick)
    def poll():
        nonlocal pending,active,checking,attempted491
        while not events.empty():
            kind,x=events.get()
            if kind=='close38':
                if not x: messagebox.showwarning('동기화 확인','종료 시 저장을 확인하지 못했습니다. 이 PC의 파일은 유지되며 다른 PC에서 최대 12분 대기가 필요할 수 있습니다.')
                root.destroy()
                return
            elif kind=='sync38': syncresult(*x)
            elif kind=='github':
                checking=False
                guarded(lambda:received(x))
            elif kind=='confirm36': preview36(*x)
            elif kind=='loaded36':
                k,val=x
                if k==selected[0]: replace36(val)
                else: log('채널이 변경되어 불러오기를 취소했습니다.')
            elif kind=='role_error39': messagebox.showwarning('서버 적용 확인',x,parent=root)
            elif kind=='invite310':
                win310=tk.Toplevel(root)
                win310.title('초대 권한 점검')
                report310=ScrolledText(win310,width=86,height=29,wrap='word',bg=surface,fg=fg,font=('Malgun Gothic',10),padx=14,pady=10)
                report310.pack(fill='both',expand=True)
                report310.insert('end',x)
                report310.configure(state='disabled')
                log('초대 권한 점검 완료')
            elif kind=='notice398':
                log(x)
                messagebox.showinfo('채널 권한',x,parent=root)
            elif kind=='audit398':
                total,complete,rows=x
                w=tk.Toplevel(root,bg=bg)
                w.title('전체 채널 권한 점검')
                w.geometry(f'{min(1080,w.winfo_screenwidth()-50)}x{min(760,w.winfo_screenheight()-100)}')
                w.minsize(650,480)
                ttk.Label(w,text=f'조회된 멤버 {total}명  ·  봇 제외  ·  '+('전체 목록' if complete else '일부 멤버만 조회됨')+'  ·  읽기 전용',foreground=accent if complete else '#ffbe72').pack(anchor='w',padx=16,pady=10)
                ttk.Label(w,text='채널을 선택하면 아래에서 가능한 멤버와 역할별 권한을 확인할 수 있습니다.').pack(anchor='w',padx=16)
                book=ttk.Notebook(w)
                book.pack(fill='both',expand=True,padx=12,pady=10)
                def audit_page(voice,title,headers):
                    items=[r for r in rows if r[0]==voice]
                    box=ttk.Frame(book)
                    book.add(box,text=f'{title}  {len(items)}개')
                    detail=ScrolledText(box,height=10,wrap='word',bg=surface,fg=fg,font=('Malgun Gothic',10),padx=12,pady=8,relief='flat')
                    detail.pack(side='bottom',fill='both',expand=True,pady=(8,0))
                    area=ttk.Frame(box)
                    area.pack(fill='both',expand=True)
                    cols=['카테고리','채널',*headers,'접속 기준' if voice else '작성 기준']
                    grid=ttk.Treeview(area,show='headings',columns=cols,height=9,selectmode='browse')
                    for i,h in enumerate(cols):
                        grid.heading(h,text=h)
                        grid.column(h,width=190 if i<2 else 108,minwidth=130 if i<2 else 94,anchor='w' if i<2 else 'center')
                    for axis,side,fill in [('x','bottom','x'),('y','right','y')]:
                        bar=ttk.Scrollbar(area,orient='horizontal' if axis=='x' else 'vertical',command=getattr(grid,axis+'view'))
                        bar.pack(side=side,fill=fill)
                        grid.configure(**{axis+'scrollcommand':bar.set})
                    grid.pack(fill='both',expand=True)
                    grid.tag_configure('확인 필요',foreground='#ffbe72')
                    grid.tag_configure('봇 전용·공개',foreground='#ffbe72')
                    grid.tag_configure('직책 제한',foreground=accent)
                    for idx,(_,cat,name,counts,verdict,info) in enumerate(items):
                        grid.insert('','end',iid=str(idx),values=(cat,name,*counts,verdict),tags=(verdict,))
                    def show_detail(event):
                        if not grid.selection(): return
                        _,cat,name,_,_,info=items[int(grid.selection()[0])]
                        detail.configure(state='normal')
                        detail.delete('1.0','end')
                        detail.insert('end',cat+'  /  '+name+'\n'+info)
                        detail.yview_moveto(0)
                        detail.configure(state='disabled')
                    grid.bind('<<TreeviewSelect>>',show_detail)
                    if items:
                        first=next((str(i) for i,r in enumerate(items) if r[4]=='확인 필요'),'0')
                        grid.selection_set(first)
                        grid.see(first)
                    else:
                        detail.insert('end','조회된 채널이 없습니다.')
                        detail.configure(state='disabled')
                audit_page(False,'글 채널',['채널 보기','기존 글 읽기','글쓰기','답글'])
                audit_page(True,'음성 채널',['채널 보기','접속','발언'])
                log('채널별 권한 점검 완료')
            elif kind=='pollResult':
                log(x)
                messagebox.showinfo('Discord 투표',x,parent=root)
            elif kind=='diaryResult':
                log(x)
                messagebox.showinfo('공개 개인일지',x,parent=root)
            elif kind=='view35': receive_roles(x)
            elif kind=='bank493':
                bankstate.set(x)
                log(x)
            elif kind=='support49':
                support491.set(x)
                log(x)
                guarded(refresh49)
                dashboard4()
            elif kind=='profile4':
                profiles.clear()
                profiles.update(x or {})
                online4.set(x is not None)
                dashboard4()
            elif kind=='health4':
                health4[:]=x
                dashboard4()
            elif kind=='native4':
                native_text4.set(x)
                chart4()
            elif kind=='members': populate(x); dashboard4()
            elif kind=='audit': history34()
            elif kind=='snapshot': display(x); dashboard4()
            elif kind=='open':
                root.deiconify()
                root.lift()
            elif kind=='exit': leave()
            elif kind=='confirm':
                prompt,q=x
                if len(prompt.splitlines())>12 or len(prompt)>650: preview36(prompt,q)
                else: q.put(messagebox.askyesno('__LOCAL_4__ • 변경 미리보기',prompt+'\n\n위 내용을 실제 서버에 적용할까요?',default='no'))
            elif kind=='done':
                active=False
                history34()
                enable(busy)
                if leased and flag38.exists(): root.after(1000,lambda:sync38("auto"))
            elif kind=='end':
                active=False
                enable(False)
                while not commands.empty(): commands.get()
                pending=None
                display(([],['연결 대기']*4,'게시 기록 확인 대기'))
                counts.set('서버 연결 대기 중')
                receive_roles(([],None,True))
                populate([])
                profiles.clear()
                online4.set(False)
                health4.clear()
                dashboard4()
                memberstate.set('연결 대기')
                lock(False)
                status.set(x)
            elif kind=='ready' and not stop.is_set():
                enable(x and not active)
                if x and not attempted491:
                    attempted491=True
                    try:
                        import hashlib
                        if guild.desk49().get('channels491') and '지원내역' in guild.desk49()['ids'] and not guild.pending492():
                            support491.set('지원센터 설치 기록 있음 • 누락 시 채널 생성·복구를 누르세요.')
                        elif hashlib.sha256(str(guild.ID).encode()).hexdigest()=='99ec076e8ce8d53dd8dea85fc46426028a538f55a5da88a647e29a2cc20d326c':
                            support491.set('지원센터 채널 확인 중')
                            request('channels491')
                    except Exception: support491.set('지원센터 설정 파일 확인 필요')
                status.set('온라인  ·  __LOCAL_4__' if x else '__LOCAL_4__ 접근 불가')
                if pending:
                    try:
                        save(pending)
                        log('Windows 자격 증명 관리자에 저장했습니다.')
                    except Exception:
                        log('토큰 저장 실패 • 이번 연결은 유지됩니다.')
                    pending=None
            elif kind=='log': log(x)
            elif kind=='status':
                enable(False)
                status.set(x)
        root.after(150,poll)
    entry.bind('<Return>',lambda e:begin())

    log('확인 후에만 적용됩니다. 선택 버튼은 프로그램 실행 중에 작동합니다.\n저장된 토큰을 바꾸려면 연결 종료 후 저장 토큰 삭제를 누르세요.')
    if flag38.exists():
        root.after(300,lambda:sync38('boot'))
    else:
        try:
            saved=load()
        except Exception as e:
            navigate(box)
            entry.focus_set()
            if getattr(e,'winerror',0)!=1168: log('저장된 토큰을 불러올 수 없습니다. 직접 입력하세요.')
        else:
            remember.set(True)
            begin(saved)
            del saved
    poll()
    root.mainloop()
    if getattr(root,"restart",False): sys.exit(42)

if __name__=='__main__':
    main()
