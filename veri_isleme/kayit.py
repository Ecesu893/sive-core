import json, hashlib, wave, array, sys, re, subprocess, shutil, os
from pathlib import Path
os.chdir(Path(__file__).resolve().parent)
db=Path("kayitlar.json")
def load():
    return json.loads(db.read_text(encoding="utf8")) if db.exists() else {}
def save(rows):
    temp=db.with_suffix(".tmp")
    temp.write_text(json.dumps(rows,ensure_ascii=False,indent=1),encoding="utf8")
    if db.exists(): shutil.copyfile(db,"onceki.json")
    temp.replace(db)
def digest(b):return hashlib.sha256(b).hexdigest()
def scan():
    rows=load()
    exe=shutil.which("ffmpeg")
    if not exe:
        import imageio_ffmpeg
        exe=imageio_ffmpeg.get_ffmpeg_exe()
    Path("wav").mkdir(exist_ok=True)
    known={v["sha"]:k for k,v in rows.items()}
    log=[]
    for f in sorted(Path("raw").glob("*/*")):
        if not f.is_file():continue
        sp=f.parent.name
        if not re.fullmatch(r"SPK\d{3}",sp) or f.suffix.lower() not in ".wav .mp3 .opus .ogg .m4a .mp4 .aac .flac .webm .amr .oga".split():
            log.append("Atlandı: "+str(f));continue
        sha=digest(f.read_bytes())
        if sha in known and Path(rows[known[sha]]["wav"]).exists():
            if rows[known[sha]]["src"]!=str(f):log.append("Aynı dosya: "+str(f))
            continue
        tmp=Path("wav/temp.wav")
        try:
            res=subprocess.run([exe,"-nostdin","-loglevel","error","-xerror","-y","-i",str(f),"-vn","-ac","1","-ar","16000","-c:a","pcm_s16le",str(tmp)],capture_output=True,timeout=90)
            if res.returncode:raise ValueError(res.stderr.decode(errors="replace")[:160])
            with wave.open(str(tmp)) as w:
                seconds=w.getnframes()/16000
                if not .5<=seconds<=30:raise ValueError(f"{seconds:.2f} sn, kısa veya uzun. Uzunsa cümle sınırında böl.")
                audio=w.readframes(w.getnframes())
            if max(map(abs,array.array("h",audio)))==0:raise ValueError("Sessiz")
            key=digest(audio)[:20]
            if key in rows and Path(rows[key]["wav"]).exists():
                log.append("Aynı ses: "+str(f));continue
            path="wav/"+key+".wav"
            tmp.replace(path)
            rows.setdefault(key,dict(src=str(f),speaker=sp,wav=path,sec=round(seconds,3),sha=sha,
                prompt="",text="",standard="",critical="",split="bekle",allowed=False,ok=False))
            known[sha]=key
        except Exception as e:log.append(f"{f} | {e}")
        finally:tmp.unlink(missing_ok=True)
    save(rows)
    Path("kontrol.txt").write_text("\n".join(log) or "Teknik taramada uyarı yok. Kayıtları dinle.",encoding="utf8")
    print(len(rows),"benzersiz kayıt,",len(log),"uyarı. Ayrıntılar kontrol.txt içinde.")
def select(rows):
    sets={s:[] for s in ("train","dev","test")}
    speakers={};groups={}
    for r in rows.values():
        s=r["split"]
        if s not in sets or not r["ok"] or not r["allowed"]:continue
        if not r["text"].strip() or not r["prompt"].strip():raise ValueError("Eksik etiket: "+r["src"])
        for code in ["p:"+r["prompt"].strip().lower(),"t:"+re.sub(r"\W+","",r["text"].lower())]:
            if groups.setdefault(code,s)!=s:raise ValueError("Gruplar arasında ortak cümle: "+r["src"])
        speakers.setdefault(r["speaker"],set()).add(s)
        if not Path(r["wav"]).exists():raise ValueError("WAV eksik: "+r["src"])
        sets[s].append(r)
    for sp,parts in speakers.items():
        if "test" in parts and len(parts)>1:raise ValueError("Test konuşmacısı başka grupta: "+sp)
        if len(parts)>1:print("Uyarı: dev ve train konuşmacısı ortak",sp)
    for s,rs in sets.items():print(s,len(rs),"kayıt, dakika",round(sum(r["sec"] for r in rs)/60,1))
    return sets
def gui():
    import tkinter as tk, winsound
    from tkinter import ttk,messagebox
    rows=load()
    if not rows:sys.exit("Önce raw/SPK001 içine sesleri kopyalayıp tarama yap.")
    prompts={r["prompt_id"]:r["prompt"] for r in map(json.loads,Path("sorular.jsonl").read_text(encoding="utf8").splitlines())}
    root=tk.Tk();root.title("ŞİVE-CORE | Kayıt kontrolü")
    box=ttk.Frame(root,padding=16);box.pack(fill="both",expand=True)
    items=list(rows.values())
    i=next((j for j,r in enumerate(items) if not r["ok"]),0)
    hdr=ttk.Label(box,wraplength=720);hdr.pack(anchor="w")
    def play():winsound.PlaySound(items[i]["wav"],winsound.SND_FILENAME|winsound.SND_ASYNC)
    ttk.Button(box,text="Dinle   F5",command=play).pack(anchor="w",pady=6)
    fields={}
    for k,t in [("prompt","Cümle kimliği (001–400 veya ayrı bir kod)"),("text","Duyduğun sözler • eğitim hedefi"),("standard","Standart Türkçe karşılığı"),("critical","Korunacak bilgiler • kod, sayı, olumsuzluk, verilen söz")]:
        ttk.Label(box,text=t).pack(anchor="w",pady=(7,1))
        fields[k]=tk.StringVar()
        ttk.Entry(box,textvariable=fields[k],width=90).pack(fill="x")
        if k=="prompt":
            hint=ttk.Label(box,wraplength=700,foreground="#00675c");hint.pack(anchor="w")
            def show(*a):hint.config(text=prompts.get(fields["prompt"].get().strip().zfill(3),""))
            fields[k].trace_add("write",show)
    fields["split"]=tk.StringVar()
    ttk.Combobox(box,values=["bekle","train","dev","test","demo","disla"],textvariable=fields["split"],state="readonly").pack(anchor="w",pady=10)
    for k,t in [("allowed","Seçtiğim kullanım için izin doğrulandı"),("ok","Dinledim ve metni doğruladım")]:
        fields[k]=tk.BooleanVar()
        ttk.Checkbutton(box,text=t,variable=fields[k]).pack(anchor="w")
    def display():
        r=items[i];hdr.config(text=f"{i+1}/{len(items)}    {r['src']}    {r['sec']} sn")
        for k,v in fields.items():v.set(r[k])
    def move(d):
        nonlocal i
        r=items[i]
        for k,v in fields.items():r[k]=v.get()
        if r["prompt"].strip().isdigit():r["prompt"]=r["prompt"].strip().zfill(3)
        save(rows)
        i=max(0,min(i+d,len(items)-1));display()
    for t,d in [("Kaydet ve geri",-1),("Kaydet",0),("Kaydet ve ilerle   Enter",1)]:
        ttk.Button(box,text=t,command=lambda d=d:move(d)).pack(side="left",pady=10,padx=3)
    root.bind("<Return>",lambda e:move(1));root.bind("<F5>",lambda e:play())
    root.protocol("WM_DELETE_WINDOW",lambda:(move(0),root.destroy()))
    display();root.mainloop()
if __name__=="__main__":
    {"tara":scan,"etiket":gui,"kontrol":lambda:select(load())}[sys.argv[1]]()
