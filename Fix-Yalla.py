# fix_yalla.py — شغّله جنب ملف app.js الأصلي اللي لصقته:  python fix_yalla.py
# بيعمل نسخة app_fixed.js من غير ما يمسح الأصلي
import pathlib
p = pathlib.Path("app.js"); s = p.read_text(encoding="utf-8")
def rep(a,b):
    global s
    assert a in s, "NOT FOUND: "+a[:110]
    s = s.replace(a,b,1)

# 1) التخزين الحقيقي: localStorage كاش + Supabase مصدر الحقيقة
rep("const read=(k,d)=>d; const write=(k,v)=>{void 0;};",
"const read=(k,d)=>{try{let v=localStorage.getItem(k);return v==null?d:JSON.parse(v)}catch{return d}};\nconst write=(k,v)=>{try{localStorage.setItem(k,JSON.stringify(v))}catch{}};")
rep("const save=()=>{scheduleAutoSync();};",
"const save=()=>{try{write('yt_requests',state.requests);write('yt_offers',state.offers);write('yt_users',state.users);write('yt_ratings',state.ratings);write('yt_expenses',state.expenses);write('yt_topups',state.topups);write('yt_user',state.user);write('yt_db',state.db)}catch{} scheduleAutoSync();};")
# استرجاع إعدادات قاعدة البيانات المحفوظة
rep("if(state.user)state.screen=",
"try{let c=read('yt_db',null);if(c&&typeof c==='object'){state.db={...state.db,...c,wallets:{...state.db.wallets,...(c.wallets||{})}}}}catch{}\nif(state.user)state.screen=")
rep("if(__oldDev){state.users=state.users.filter(u=>u!==__oldDev);void 0;if(state.user&&state.user.id==='yt-dev-'){state.user=null;void 0}}",
"if(__oldDev){state.users=state.users.filter(u=>u!==__oldDev);if(state.user&&state.user.id==='yt-dev-'){state.user=null} save();}")
rep("if(a==='logout'){state.user=null;void 0;go('auth')}",
"if(a==='logout'){state.user=null;write('yt_user',null);go('auth')}")

# 2) التقييمات: توحيد على score + رفعها لـ Supabase
s = s.replace("stars:Number(c.stars||c.rating||0)","score:Number(c.score ?? c.stars ?? c.rating ?? 0)")
rep("    let cloudReqs=await sbGet('requests');",
"    for(let x of state.ratings){ if(x.forUser||x.driverId) await sbUpsert('ratings',{local_id:x.id||(x.requestId+'-'+(x.forUser||x.driverId)),request_local_id:x.requestId||null,driver_local_id:x.forUser||x.driverId||null,from_local_id:x.by||null,score:Number(x.score||0),comment:x.note||x.comment||''}); }\n    let cloudReqs=await sbGet('requests');")

# 3) حفظ إعدادات المطور فعلاً (URL + Key)
rep("void 0;state.db.emergency=$('#emergency').value;",
"state.db.url=$('#dbUrl').value.trim();state.db.key=$('#dbKey').value.trim();write('yt_db',state.db);state.db.emergency=$('#emergency').value;")
rep("state.db.commission=Number($('#commission').value);void 0;",
"state.db.commission=Number($('#commission').value);write('yt_db',state.db);")
rep("for(let m of PAY_METHODS)state.db.wallets[m.key]=(d['wallet_'+m.key]||'').trim();void 0;save();",
"for(let m of PAY_METHODS)state.db.wallets[m.key]=(d['wallet_'+m.key]||'').trim();write('yt_db',state.db);save();")

# 4) حذف التكرار الثاني من driver-start (كان بيلغي مشاركة الموقع)
rep("if(a==='accept'){acceptOffer(el.dataset.offer);render()}if(a==='driver-start'){let r=state.requests.find(x=>x.id===el.dataset.id);if(r){r.status='in_progress';save();render()}}",
"if(a==='accept'){acceptOffer(el.dataset.offer);render()}")

# 5) ربط التسجيل بـ OTP فعلاً بدل إنشاء الحساب مباشرة
rep("""  let u={id:uid(),name:d.name,phone,role,passwordHash,balance:0,totalRecharged:0};
  if(role==='driver'){u.driverStatus='pending';u.driverDocs=docs;u.toktokNumber=toktokNumber}
  state.users.push(u);save();state.authMode='login';render();
  toast(role==='driver'?'تم إنشاء حسابك ✅ — طلبك قيد المراجعة، استنى موافقة الأدمن قبل الدخول':'تم إنشاء حسابك ✅ — سجّل دخولك دلوقتي');return""",
"""  state.pendingSignup={name:d.name,phone,role,passwordHash,docs,toktokNumber};
  state.otpStep='verify';
  try{ let msg=await sendRealOtp(phone); render(); toast(msg); }
  catch(err){ state.pendingSignup=null; state.otpStep=null; toast(err.message); }
  return""")
rep("سجّل برقم هاتفك وكلمة مرورك — من غير أي كود تحقق.",
"سجّل برقم هاتفك وكلمة مرورك — وهيوصلك كود OTP للتأكيد قبل إنشاء الحساب.")

# 6) تصغير صور المستندات قبل Base64 (900px / JPEG 0.72) بدل ما تكسر المزامنة
rep("async function readFileDataURL(f){return new Promise((res,rej)=>{let rd=new FileReader();rd.onload=()=>res(rd.result);rd.onerror=()=>rej(Error('فشل قراءة الملف'));rd.readAsDataURL(f)})}",
"async function readFileDataURL(f){let bmp=await createImageBitmap(f).catch(()=>null);if(!bmp){return new Promise((res,rej)=>{let rd=new FileReader();rd.onload=()=>res(rd.result);rd.onerror=()=>rej(Error('فشل قراءة الملف'));rd.readAsDataURL(f)})}let scale=Math.min(1,900/Math.max(bmp.width,bmp.height));let c=document.createElement('canvas');c.width=Math.max(1,Math.round(bmp.width*scale));c.height=Math.max(1,Math.round(bmp.height*scale));c.getContext('2d').drawImage(bmp,0,0,c.width,c.height);return c.toDataURL('image/jpeg',0.72)}")

pathlib.Path("app_fixed.js").write_text(s,encoding="utf-8")
print("OK -> app_fixed.js", len(s))
