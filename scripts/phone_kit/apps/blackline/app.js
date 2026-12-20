(() => {
'use strict';
if(window.blackline133Started)return;
const started=Date.now();
let problem='';
const errors={
 PK01:['Phone Kit unavailable','Close the phone and reopen Blackline. Check that Phone Kit is running.'],
 BL01:['Driver not responding','Load your story save. If this continues, check the Blackline entry in vise.log.'],
 BL02:['Driver update needed','Install the matching Blackline scripts and restart the game.'],
 UI02:['Dashboard unavailable','Check phone_kit_host.log for a Blackline error.']
};
function loading(){
 const [title,hint]=errors[problem]||['Starting Blackline','Reading your driver record…'];
 return '<div class="prompt"><span class="tile">'+icon('car')+'</span><h1>'+title+'</h1><p>'+hint+'</p>'+
 btn('retry','Retry','secondary')+'<small>Blackline 1.3.4'+(problem?' · '+problem+' · Retrying automatically':'')+'</small></div>';
}
const $=id=>document.getElementById(id), view=$('screen'), nav=$('tabs'), status=$('status'), notice=$('notice');
const paths = {
  home:'M3 10 12 3l9 7v10a1 1 0 0 1-1 1h-5v-7H9v7H4a1 1 0 0 1-1-1Z',
  trips:'M4 5v5h5 M4 10a8.5 8.5 0 1 1 .7 6 M12 7v5l3 2',
  earnings:'M4 20v-7h3v7zM10.5 20V9h3v11zM17 20V4h3v16z',
  power:'M12 3v9 M6.7 5.9a8.5 8.5 0 1 0 10.6 0',
  star:'M12 1.2l3.35 6.86 7.58 1.1-5.48 5.36 1.29 7.57L12 18.54l-6.74 3.55 1.29-7.57-5.48-5.36 7.58-1.1Z',
  pin:'M20 10c0 5-8 12-8 12S4 15 4 10a8 8 0 1 1 16 0ZM15 10a3 3 0 1 1-6 0 3 3 0 1 1 6 0Z',
  right:'m9 6 6 6-6 6', left:'m15 6-6 6 6 6',
  car:'M4 10l2-5h12l2 5M4 10h16l2 3v5H2v-5zM5 18v2m14-2v2M5 14h2m10 0h2'
};
const icon = k => '<svg class="'+k+'" viewBox="0 0 24 24" aria-hidden="true"><path d="'+paths[k]+'"/></svg>';
const esc = str => String(str || '').replace(/[&<>"']/g, c => '&#'+c.charCodeAt(0)+';');
const num = n => Math.round(n || 0).toLocaleString('en-US');
const cash = n => '$'+num(n);
const miles = m => ((m || 0)/1609.344).toLocaleString('en-US',{minimumFractionDigits:1,maximumFractionDigits:1})+' mi';
const time = s => Math.floor(s/60)+':'+String(Math.floor(s%60)).padStart(2,'0');
const dot = '<span class="dot">·</span>';
const names = ['Home','Trips','Earnings'];
const reasons = {driver:'Get in the driver’s seat to start.',seat:'You need a free passenger seat.',vehicle:'Switch to an eligible road vehicle.',mission:'Finish your mission to start a shift.'};
const stages = {waiting:'Close the phone to receive trips.',away:'Return to your vehicle.',searching:'Looking for your next passenger…',offer:'Check the ride offer on your HUD.',pickup:'Drive to pickup',find:'Finding your passenger',wait:'Wait for your passenger',board:'Passenger boarding',choose_dest:'Setting the route',ride:'Drop off',leave:'Passenger leaving'};
let data, tab=0, index=0, returnIndex=0, modal='', receipt, working=false, polling=false, sequence=0, timer, api;
const records = () => data && Array.isArray(data.recent) ? data.recent : [];
// Up and down traverse this screen only. Tabs form a separate horizontal row.
function actions(){
  const enabled=Array.from(view.querySelectorAll('button:not(:disabled)'));
  if(enabled.length || modal || !data)return enabled;
  return Array.from(nav.querySelectorAll('button.active'));
}
function currentKey(){
  const item=actions()[index];
  return item ? item.dataset.key : '';
}
let returnKey='';
const levels=[65,50,40,100,80];
let brightness=40;
try{
  const stored=Number(localStorage.getItem('blackline.brightness'));
  if(levels.includes(stored))brightness=stored;
}catch(_){}
function setBrightness(value){
  brightness=value;
  $('driver').style.setProperty('--display',value+'%');
}
setBrightness(brightness);
function notify(s){
  clearTimeout(timer);notice.textContent=s;notice.hidden=false;
  timer=setTimeout(()=>{notice.hidden=true},2600);
}
function btn(key,body,cls='',disabled=false){
  return '<button type="button" data-key="'+key+'" class="'+cls+'"'+(disabled?' disabled':'')+'>'+body+'</button>';
}
function history(limit){
  const trips=records().slice(0,limit);
  if(!trips.length)return '<div class="blank"><strong>No trips yet</strong><p>Your first receipt will appear here.</p></div>';
  return '<div class="list">'+trips.map((trip,i)=>{
    const meta=[miles(trip.meters)];
    if(trip.seconds>0)meta.push(time(trip.seconds));
    if(limit>2 && trip.stars>0)meta.push(icon('star')+num(trip.stars));
    return btn('trip'+i,'<span class="tile">'+icon('pin')+'</span><span class="copy"><span class="place">'+esc(trip.place||'Private trip')+'</span><span class="sub">'+meta.join(dot)+'</span></span><strong>'+cash(trip.money)+'</strong>'+icon('right'),'row');
  }).join('')+'</div>';
}
function metric(label,value,small){
  return '<div class="metric">'+label+'<strong class="'+(small?'tight':'')+'">'+value+'</strong></div>';
}
function dashboard(){
  let hint = reasons[data.blocked]||'Ready to take trips.';
  if(data.ready){
    hint=stages[data.phase]||'On shift';
    if(['pickup','ride'].includes(data.phase))hint+=data.place?' · '+data.place:' · Follow GPS';
  }
  return '<div class="coast"></div><div class="metrics">'+
    metric('Earned today',cash(data.today),data.today>=100000)+metric('Trips today',num(data.trips))+
    metric('Rating',icon('star')+(data.rating?data.rating.toFixed(2):'—'))+'</div>'+
    btn('shift',icon('power')+(working?'Updating…':data.ready?'End shift':'Start shift'),'primary'+(data.ready?' end':''),!!data.blocked)+
    '<div class="hint'+(data.ready?' live':'')+'"><span class="place">'+esc(hint)+'</span></div>'+
    '<div class="line"><h2>Recent trips</h2>'+(records().length?btn('all','View all'+icon('right'),'link'):'')+'</div>'+history(2);
}
const heading = (h,p) => '<div class="heading"><h1>'+h+'</h1><p>'+p+'</p></div>';
const facts = rows => '<div class="facts">'+rows.map(([k,v])=>'<div class="fact">'+k+'<strong>'+v+'</strong></div>').join('')+'</div>';
function earnings(){
  return heading('Earnings','Your driving record on this save.')+
    '<div class="summary"><div class="kicker">Total earned</div><strong>'+cash(data.total)+'</strong>'+num(data.rides)+(data.rides===1?' trip':' trips')+dot+miles(data.meters)+'</div>'+
    facts([['Earned today',cash(data.today)],['Average fare',data.rides?cash(data.total/data.rides):'—'],
      ['Driver rating',data.rating?icon('star')+data.rating.toFixed(2)+' / 5':'Unrated'],
      ['Best streak',num(data.best)+(data.best===1?' trip':' trips')],
      ['Top area','<span class="place">'+esc(data.area||'—')+'</span>']])+
    btn('light','<span>App brightness</span><strong>'+brightness+'% '+icon('right')+'</strong>','light');
}
function details(){
  const r=receipt;
  return btn('back',icon('left')+'Back','back')+
    '<div class="receipt"><div class="kicker">Trip receipt</div><h1>'+esc(r.place||'Private trip')+'</h1>'+
    facts([['Trip distance',miles(r.meters)],['Duration (min:sec)',r.seconds?time(r.seconds):'—'],
      ['Passenger rating',r.stars?icon('star')+num(r.stars)+' / 5':'Unrated']])+
    '<div class="payout">Total received<strong>'+cash(r.money)+'</strong></div></div>';
}
function confirmEnd(){
  const live=['pickup','find','wait','board','choose_dest','ride'].includes(data.phase);
  return '<div class="prompt"><span class="tile">'+icon('car')+'</span><h1>End your shift?</h1><p>'+
    (live?'Your current trip will be cancelled. You won’t earn a fare for it.':'You’ll stop receiving ride offers. Your completed trips will stay on record.')+
    '</p>'+btn('back','Keep driving','secondary')+btn('end',working?'Ending…':'End shift','primary end')+'</div>';
}
function cursor(restore){
  const list=actions();
  if(restore){
    const pos=list.findIndex(b=>b.dataset.key===restore);
    if(pos>=0)index=pos;
  }
  $('driver').querySelectorAll('.sel').forEach(el=>el.classList.remove('sel'));
  index=Math.max(0,Math.min(index,list.length-1));
  list.forEach((b,i)=>b.classList.toggle('sel',i===index));
  const button=list[index];
  if(button){
    try{button.focus({preventScroll:true})}catch(_){}
    if(view.contains(button))try{button.scrollIntoView({block:'nearest'})}catch(_){}
  }
}
function draw(restore){
  const old=view.scrollTop;
  status.className=data&&data.ready?(data.phase==='waiting'?'ready':'on'):'';
  status.textContent=!data?(problem?'Retrying':'Starting'):!data.ready?'Offline':data.phase==='waiting'?'Ready':'On shift';
  nav.innerHTML=names.map((n,i)=>btn('tab'+i,icon(n.toLowerCase())+n,i===tab?'active':'')).join('');
  if(!data){
    nav.innerHTML='';
    view.innerHTML=loading();
  }
  else if(modal==='confirm')view.innerHTML=confirmEnd();
  else if(modal==='receipt')view.innerHTML=details();
  else if(tab===0)view.innerHTML=dashboard();
  else if(tab===1)view.innerHTML=heading('Trip history','Last five trips, newest first.')+'<div class="history">'+history(5)+'</div>';
  else view.innerHTML=earnings();
  view.scrollTop=old;
  cursor(restore);
}
function switchTab(i){
  if(i<0 || i>=names.length || modal || (tab===i && data))return;
  tab=i;index=0;view.scrollTop=0;draw();
}
function back(){
  if(working)return;
  if(modal){modal='';index=returnIndex;draw(returnKey)}
  else if(tab!==0)switchTab(0);
  else if(api && typeof api.close==='function')api.close();
}
function activate(key){
  if(working)return;
  if(key==='back')return back();
  if(key==='retry'){if(polling)notify('Waiting for the driver…');else sync();return}
  if(data && key.startsWith('tab'))return switchTab(Number(key.slice(3)));
  if(!data)return;
  if(modal){
    if(key==='end'&&modal==='confirm'&&data.ready)change(false);
    return;
  }
  if(key==='light'){
    setBrightness(levels[(levels.indexOf(brightness)+1)%levels.length]);
    try{localStorage.setItem('blackline.brightness',String(brightness))}catch(_){}
    draw();return;
  }
  if(key==='all')return switchTab(1);
  if(key.startsWith('trip')){
    receipt=records()[Number(key.slice(4))];
    if(!receipt)return;
    modal='receipt';
  }else if(key==='shift'&&!data.blocked){
    if(!data.ready)return change(true);
    modal='confirm';
  }else return;
  returnKey=key;returnIndex=index;index=0;view.scrollTop=0;draw();
}
// Choose exactly one producer of directions for the lifetime of this page.
// The backup may arrive late or in a different order. Never merge two streams.
let directionSource='', heldKey='', nextRepeat=0;
function receive(source,value,repeat){
  const obj = value && typeof value === 'object' ? value : {};
  let key=String(obj.b||obj.button||obj.key||obj.direction||value||'').toLowerCase()
    .replace(/^(dpad|arrow)[_ -]?/,'');
  key=({accept:'a',enter:'a',back:'b',escape:'b',backspace:'b'})[key] || key;
  const held=repeat===true || repeat===1 || obj.repeat===true || obj.r===true || obj.r===1;
  if(key==='a'||key==='b'){
    // Standard mode already clicks focused buttons and sends phone-back.
    if(source==='sdk' && rawMode && !held){heldKey='';pad(key,false)}
    return;
  }
  if(!['up','down','left','right'].includes(key) || working || !data)return;
  if(!directionSource){
    if(held)return;
    directionSource=source;
    $('driver').classList.add('ordered');
    log('Direction input: '+source);
  }
  if(directionSource!==source)return;
  const now=performance.now();
  if(held){
    if(key!==heldKey || now<nextRepeat || (key!=='up' && key!=='down'))return;
    nextRepeat=now+150;
  }else{
    // Limit held repeats only. Two distinct taps must always move two rows.
    heldKey=key;
    nextRepeat=now+400;
  }
  pad(key,held);
}
// Input is optional. Even a host that only supplies phone.call can load driver data.
let bound=null, rawMode=false;
function log(text){
  try{if(api && typeof api.log==='function')api.log('Blackline 1.3.4 | '+text)}catch(_){}
}
function installInput(p){
  if(bound===p || typeof p.on!=='function')return;
  bound=p;
  try{
    // Subscribe first. Never switch off native navigation without a listener.
    p.on('pad',(v,r)=>{if(api===p)receive('sdk',v,r)});
    p.raw=true;
    rawMode=p.raw===true;
  }catch(e){
    rawMode=false;
    log('Using standard phone focus. '+String(e));
  }
  $('driver').classList.toggle('native-focus',!rawMode);
  try{
    p.on('blackline.direction',v=>{if(api===p)receive('driver',v,false)});
  }catch(e){log('Extra direction callback unavailable. '+String(e))}
}
window.addEventListener('phone-back',e=>{
  if(!rawMode && (modal || tab!==0 || working)){e.preventDefault();back()}
});
$('driver').addEventListener('focusin',e=>{
  if(rawMode || directionSource)return;
  const list=actions(), n=list.indexOf(e.target);
  if(n<0)return;
  index=n;
  list.forEach((el,i)=>el.classList.toggle('sel',i===index));
});
function pad(k,repeat){
  if(working || (repeat && k!=='up' && k!=='down'))return;
  if(k==='b')return back();
  if(k==='left'||k==='right'){
    if(!modal && data)switchTab(tab+(k==='left'?-1:1));

    return;
  }
  const list=actions();
  if(!list.length)return;
  if(k==='up'||k==='down'){
    const next=index+(k==='up'?-1:1);
    if(next<0 || next>=list.length)return;
    index=next;
    cursor();
  }
  else if(k==='a')activate(list[index].dataset.key);
}
$('driver').addEventListener('click',e=>{
  const b=e.target.closest('button');
  if(!b||b.disabled||working)return;
  // Older Phone Kit builds can also move spatial focus. Route synthetic
  // controller clicks to the highlighted row, leaving touch/clicks alone.
  if(!rawMode && directionSource && e.detail===0 && currentKey()){
    heldKey='';activate(currentKey());return;
  }
  const i=actions().indexOf(b);if(i>=0)index=i;
  activate(b.dataset.key);
});
function apply(s){
  if(!s||typeof s.ready!=='boolean'||typeof s.revision!=='number')throw Error('Invalid driver state');
  if(data && JSON.stringify(data)===JSON.stringify(s))return;
  let restore=currentKey();
  if(!data || s.revision!==data.revision){
    modal='';index=0;restore='';heldKey='';
  }else if(s.rides>data.rides){
    // A new trip was inserted at the top while reading the history.
    const shiftKey=k=>k.startsWith('trip')?'trip'+(Number(k.slice(4))+s.rides-data.rides):k;
    if(modal==='receipt')returnKey=shiftKey(returnKey);
    else restore=shiftKey(restore);
  }
  data=s;draw(restore);
}
async function change(want){
  if(working||!api||!data)return;
  working=true;++sequence;draw();
  try{
    const next=await callDriver('blackline.shift',want,data.revision);
    apply(next);
    if(next.ready!==want)notify(reasons[next.blocked]||'Shift unavailable.');
  }catch(e){notify(e.message||'Could not update shift.')}
  finally{working=false;modal='';index=0;draw();sync()}
}
let lastError='', firstState=false;
function offline(code,detail){
  const changed=problem!==code || !!data;
  problem=code;
  data=null;modal='';index=0;tab=0;
  if(changed)draw();
  if(lastError!==code){lastError=code;log(code+' '+String(detail||''))}
}
async function callDriver(fn,...args){
  let timerId;
  try{
    return await Promise.race([
      api.call(fn,...args),
      new Promise((_,reject)=>{timerId=setTimeout(()=>reject(Error('No response')),5600)})
    ]);
  }finally{clearTimeout(timerId)}
}
async function sync(){
  if(working||polling)return;
  polling=true;
  const ticket=++sequence;
  try{
    const p=window.phone;
    if(!p || typeof p.call!=='function'){
      if(Date.now()-started>1800)offline('PK01');
      return;
    }
    if(api!==p){
      api=p;
      directionSource='';heldKey='';
      rawMode=false;
      log('Page connected');
    }
    // Dispatch the request before any optional controller feature is accessed.
    const state=callDriver('blackline.state');
    try{installInput(p)}catch(e){log('Standard input fallback. '+String(e))}
    const next=await state;
    if(ticket!==sequence)return;
    if(!next || typeof next.ready!=='boolean'||typeof next.revision!=='number'){
      offline('BL02','Invalid driver response');
      return;
    }
    problem='';lastError='';
    try{
      apply(next);
      if(!firstState){log('Dashboard ready');firstState=true}
    }catch(e){offline('UI02',e)}
  }catch(err){
    if(ticket===sequence)offline(api?'BL01':'PK01',err);
  }finally{polling=false}
}
// Render and schedule retries even when Phone Kit is still loading.
setInterval(sync,1200);
document.addEventListener('visibilitychange',()=>{if(!document.hidden)sync()});
draw();
window.blackline133Started=true;
sync();
})();
