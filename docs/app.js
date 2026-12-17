import {landscape} from './windows.js'
import {valley} from './scenes.js?v=3'
import {setupReader} from './reader.js?v=3'
import {setupPostcards} from './postcards.js'

const $ = query => document.querySelector(query)
const all = query => Array.from(document.querySelectorAll(query))
const stage = $('.stage')
const workspace = $('.workspace')
const folder = $('.saver')
const customizer = $('#customizer')
const reader = $('#guide-mac')
const readerPet = $('.finder-pet .sprite')
const popup = $('.custom-window')
const mini = $('.mini-desktop')
let paintMini
const floating = $('.sandbox-pet')
const sprout = $('#wanderer')
const pet = $('.pet')
const scenes = all('.window').map(el=>({
  el, sprite:el.querySelector('.sprite'),
  draw:landscape(el.querySelector('canvas'),el.dataset.window)
}))
const buddy = $('#buddy')
const choices = all('[data-choice]')
const actor = $('#actor')
const canvas = $('#valley')
const cottage = $('.post-office')
const star = $('.bright-star')
const nightVisitor = $('.night-visitor')
const menu = $('.wallpapers')
const modes = all('[data-mode]')
const reduce = matchMedia('(prefers-reduced-motion: reduce)')
const html = document.documentElement
let mode='day', selected='kitten', paused=false, midnight=false
const activeWallpaper=()=>midnight?'midnight':mode
const still = () => paused || reduce.matches

const clock = new Intl.DateTimeFormat(undefined, {hour:'numeric',minute:'2-digit'})
const setClock = () => {
  const value=clock.format(new Date())
  for(const time of all('time')) time.textContent=value
}
setClock()
setInterval(setClock, 10000)

let audio
function chime(pitch=660) {
  if ($('#sound').getAttribute('aria-pressed') !== 'true' || !audio) return
  const t = audio.currentTime
  for(const [time, freq] of [[t,pitch],[t+.085,pitch*1.5]]) {
    const wave=audio.createOscillator(), gain=audio.createGain()
    wave.frequency.value=freq
    gain.gain.setValueAtTime(0, time)
    gain.gain.linearRampToValueAtTime(.045,time+.012)
    gain.gain.exponentialRampToValueAtTime(.0001,time+.16)
    wave.connect(gain).connect(audio.destination)
    wave.start(time)
    wave.stop(time+.17)
  }
}
function toggle(button, on, icon) {
  button.setAttribute('aria-pressed', String(on))
  button.querySelector('use').setAttribute('href', 'assets/icons.svg#'+icon)
}
$('#sound').hidden = !window.AudioContext
$('#sound').onclick = e => {
  const on = e.currentTarget.getAttribute('aria-pressed') !== 'true'
  if(on) {
    audio ??= new AudioContext()
    audio.resume()
  }
  toggle(e.currentTarget, on, on ? 'volume':'volume-3')
  chime(440)
}

// Each mood matches one row in the app's exported sprite sheet.
const happy=0, worried=1, sleepy=2, searching=3, cheering=4

let scanMood=worried, celebration, greeting, drag
let desktopOn=true, demoOn=false, paint, timer, elapsed=0, lastFrame
function pose(sprite, mood, elapsed, animate=true) {
  // A single short frame is the blink in the two idle animations.
  let frame=0
  if (animate && !still()) {
    if (mood === happy || mood === worried) {
      const time=elapsed % 7300
      frame=Math.floor((time+(time>=3400?500:0))/650)
    } else frame=Math.floor(elapsed/(mood===sleepy?900:240))%12
  }
  const pos = (frame/11*100)+'% '+(mood*25)+'%'
  if (sprite.style.backgroundPosition!==pos) sprite.style.backgroundPosition=pos
}

function resizeDesktop() {
  // Bound the render size even on wide, high-density displays.
  const pitch=Math.max(2,canvas.clientHeight/350,canvas.clientWidth/820)
  canvas.width=Math.round(canvas.clientWidth/pitch)
  canvas.height=Math.round(canvas.clientHeight/pitch)
  paint=valley(canvas,activeWallpaper(),true,({star:light,cottage:house})=>{
    for(const [el,{x,y}] of [[star,light],[cottage,house],[nightVisitor,{x:house.x+30,y:house.y+10}]]) {
      el.style.left=x/canvas.width*100+'%'
      el.style.top=y/canvas.height*100+'%'
    }
  })
  cottage.hidden=false
  star.hidden=mode!=='night'
  nightVisitor.hidden=!midnight
  star.setAttribute('aria-pressed',String(midnight))
  paint(elapsed/1000)
}
function resizePreview() {
  const backdrop=$('#backdrop')
  backdrop.width=Math.max(150,Math.round(workspace.clientWidth/2))
  backdrop.height=Math.max(200,Math.round(workspace.clientHeight/2))
  valley(backdrop,activeWallpaper())(6)
}
function draw() {
  if(reader.open) {
    pose(readerPet,happy,elapsed)
    return
  }
  if(desktopOn) {
    paint(elapsed/1000)
    if(midnight) pose(nightVisitor.querySelector('.sprite'),happy,elapsed)
    const mood=drag ? searching : pet.classList.contains('greet') ? cheering : mode==='night' ? sleepy : happy
    pose(buddy,mood,elapsed)
    scenes.forEach(({el,sprite,draw},index)=>{
      draw(elapsed/100)
      const resting=mode==='night'?sleepy:happy
      pose(sprite,el.classList.contains('dragging')?searching:resting,elapsed+1520*(index+1))
    })
  }
  if(customizer.open) paintMini(elapsed/1000)
  if(demoOn || customizer.open) {
    const moving=$('#animate-pet').checked
    pose(actor, scanMood, elapsed, moving)
    pose(sprout, scanMood, elapsed, moving)
  }
}
function animate() {
  clearInterval(timer)
  lastFrame=performance.now()
  draw()
  if(!document.hidden && !still() && (desktopOn||demoOn||customizer.open)) {
    timer=setInterval(()=>{
      const now=performance.now()
      elapsed+=now-lastFrame
      lastFrame=now
      draw()
    },desktopOn?100:160)
  }
}
resizeDesktop()
new ResizeObserver(resizeDesktop).observe(canvas)
const observer = new IntersectionObserver(entries => {
  for (const entry of entries) {
    if(entry.target===stage) desktopOn=entry.isIntersecting
    else demoOn=entry.isIntersecting
  }
  animate()
})
observer.observe(stage)
observer.observe(workspace)
document.addEventListener('visibilitychange',animate)

function setMotion() {
  $('#motion').hidden=reduce.matches
  html.classList.toggle('paused',paused)
  toggle($('#motion'),paused,paused?'player-play':'player-pause')
  $('#motion span').textContent=paused?'Resume motion':'Pause motion'
  animate()
}
reduce.addEventListener('change',setMotion)
$('#motion').onclick=()=>{paused=!paused;setMotion()}
setMotion()

star.onclick=()=>{
  midnight=!midnight
  $('#meadow-message').textContent=midnight?'Midnight wallpaper. Penguin has lit the lantern.':'Moonlight wallpaper.'
  resizeDesktop()
  resizePreview()
  draw()
  chime(midnight?520:330)
}

function setMode(next) {
  mode=next
  if(mode!=='night') midnight=false
  const night=mode==='night'
  html.classList.toggle('night',night)
  html.dataset.time=mode
  toggle($('#theme'),night,night?'sun':'moon')
  for(const button of modes) button.setAttribute('aria-pressed',String(button.dataset.mode===mode))
  $('#saved').textContent=''
  resizeDesktop()
  resizePreview()
  draw()
  chime(night?330:660)
}
$('#theme').onclick=()=>setMode(mode==='night'?'day':'night')
for (const button of modes) button.onclick=()=>setMode(button.dataset.mode)
document.addEventListener('pointerdown', e=>{if(!menu.contains(e.target)) menu.open=false})
document.addEventListener('focusin', e=>{if(!menu.contains(e.target)) menu.open=false})
document.addEventListener('keydown', e=>{
  if(e.key==='Escape' && menu.open) {
    menu.open=false
    menu.querySelector('summary').focus()
  }
})

// Render a separate 16:9 landscape, without the controls or any personal data.
$('#save').onclick=()=>{
  const small=document.createElement('canvas'), png=document.createElement('canvas')
  small.width=640
  small.height=360
  valley(small,activeWallpaper())(elapsed/1000)
  png.width=2560
  png.height=1440
  const ctx=png.getContext('2d')
  ctx.imageSmoothingEnabled=false
  ctx.drawImage(small,0,0,png.width,png.height)
  const file=document.createElement('a')
  file.download='Macy-'+activeWallpaper()+'.png'
  file.href=png.toDataURL('image/png')
  file.click()
  $('#saved').textContent='2560 × 1440 · PNG'
  chime(880)
}

const greetings = {
  kitten:'Purrfect pick!',
  rabbit:'Hop to it!',
  corgi:'Ready to sniff!',
  penguin:'Ice to meet you!'
}

function greet(text) {
  clearTimeout(greeting)
  $('#greeting').textContent=text
  pet.classList.add('greet')
  chime({kitten:530,corgi:440,rabbit:660,penguin:590}[selected])
  draw()
  greeting=setTimeout(()=>{pet.classList.remove('greet');draw()},1600)
}
function choose(kind) {
  const slot=scenes.find(item=>item.el.dataset.window===kind)
  if(slot) {
    // Swap places so the selected pet moves into the computer.
    const {el}=slot
    el.classList.replace(kind,selected)
    el.dataset.window=selected
    el.querySelector('.filename').textContent=selected+'.pet'
    el.setAttribute('aria-label','Choose '+selected+' for the demo')
    slot.draw=landscape(el.querySelector('canvas'),selected)
    if (!still()) el.querySelector('.scene').animate([{opacity:.4},{opacity:1}],{duration:220})
  }
  selected=kind
  for(const button of choices) button.setAttribute('aria-pressed',String(button.dataset.choice===kind))
  buddy.className=actor.className=sprout.className='sprite '+kind
  $('.computer').dataset.pet=kind
  pet.setAttribute('aria-label','Pet the '+kind)
  $('#message').textContent='Selected '+kind+' for the sample scan.'
  greet(kind[0].toUpperCase()+kind.slice(1))
}
for (const button of choices) button.onclick=()=>choose(button.dataset.choice)

// The pet stays within the glass and springs back when released.
pet.onpointerdown=e=>{
  if(!e.isPrimary || e.button!==0) return
  pet.setPointerCapture(e.pointerId)
  drag={x:e.clientX, y:e.clientY, moved:false}
}
pet.onpointermove=e=>{
  if(!drag || !pet.hasPointerCapture(e.pointerId)) return
  const dx=e.clientX-drag.x, dy=e.clientY-drag.y
  if(!drag.moved && Math.hypot(dx,dy)<4) return
  drag.moved=true
  const limit=pet.clientWidth*.36
  pet.style.translate=Math.max(-limit,Math.min(limit,dx))+'px '+Math.max(-limit*.25,Math.min(limit*.25,dy))+'px'
}
pet.onlostpointercapture=pet.onpointercancel=()=>{
  if(!drag) return
  const from=pet.style.translate
  pet.style.translate=''
  if(from && !still()) pet.animate([{translate:from},{translate:'0 0'}],{duration:280,easing:'cubic-bezier(.2,1.48,.42,1)'})
  drag=null
}
pet.onclick=()=>greet(greetings[selected])

// These are invented example sizes. The site never asks for access to a disk.
const samples=[
  ['Unindexed npm files','Quick cleanup','1.4 GB','These cache files are over 30 days old and have no matching index entry. Macy asks for confirmation before moving the batch to Trash.'],
  ['Homebrew downloads','Review first','640 MB','Choose which old package downloads to keep. Save any you still need for offline installs.'],
  ['Chrome cache','Guidance only','970 MB','Macy shows you where to review cached files in Chrome. It leaves site data and passwords alone.'],
  ['Xcode simulators','Protected','8.2 GB','Macy reports the size of your simulators and leaves them in place.']
]
const threshold=$('#threshold'), automatic=$('#daily'), visible=$('#show-pet'), animated=$('#animate-pet')
const idleMood=()=>18<Number(threshold.value) ? worried:happy
const scan=$('#scan'), results=$('#samples')
let scanJob
scan.onclick=()=>{
  if(scan.disabled) return
  clearTimeout(celebration)
  scan.disabled=true
  scanMood=searching
  scan.querySelector('span').textContent='Scanning…'
  $('#status').textContent='Checking sample caches'
  results.innerHTML='<div class="greeting"><strong>Checking sample caches…</strong><div class="progress"></div></div>'
  chime(392)
  draw()
  scanJob=setTimeout(()=>{
    scanMood=cheering
    scan.disabled=false
    scan.querySelector('span').textContent='Scan again'
    results.innerHTML=samples.map(([name,kind,size,description])=>
      '<details name="sample"><summary><span>'+name+'<small>'+kind+'</small></span><b>'+size+
      '</b></summary><p>'+description+'</p></details>').join('')
    $('#status').textContent='Sample scan complete. Select a row to see how Macy handles those files.'
    draw()
    chime(784)
    celebration=setTimeout(()=>{scanMood=idleMood();draw()},2400)
  },still() ? 0 : 1900)
}

const initial=results.innerHTML
function configure() {
  floating.hidden=!visible.checked
  $('#home').disabled=!visible.checked
  $('#schedule').textContent=automatic.checked
    ? 'Macy checks free space every 30 minutes and scans caches daily while running.'
    : 'Macy still checks free space every 30 minutes. Start a cache scan whenever you like.'
  const low=idleMood()===worried
  $('.visual').classList.toggle('roomy',!low)
  const message=low?'Running low on space':'Plenty of room'
  if($('#verdict')) $('#verdict').textContent=message
  $('#custom-status').textContent=message
  if(!scan.disabled) {
    clearTimeout(celebration)
    scanMood=idleMood()
  }
  draw()
}
for(const control of [threshold,automatic,visible,animated]) control.onchange=configure

// One drag implementation for the desktop windows, preview panels and pet.
const clamp=(value,min,max)=>Math.max(min,Math.min(max,value))
function move(el,dx,dy,bounds) {
  const r=el.getBoundingClientRect(), area=bounds.getBoundingClientRect()
  const x=clamp(dx,area.left-r.left,area.right-r.right)
  const y=clamp(dy,area.top-r.top,area.bottom-r.bottom)
  const offset=name=>parseFloat(el.style.getPropertyValue(name))||0
  el.style.setProperty('--x',(offset('--x')+x)+'px')
  el.style.setProperty('--y',(offset('--y')+y)+'px')
}
function movable(el,handle,click) {
  let start, bounds, moved=false
  handle.onpointerdown=e=>{
    if(el.classList.contains('zoomed') || e.target.closest('#close-customizer,.doc-bar button')) return
    if(!e.isPrimary || e.button!==0 || (el.matches('.panel') && matchMedia('(max-width:787px)').matches)) return
    bounds=el.parentElement
    start={x:e.clientX,y:e.clientY}
    moved=false
    handle.setPointerCapture(e.pointerId)
    if(el!==floating){
      const others=Array.from(bounds.children).filter(item=>item.matches('.panel,.movable') && item!==el)
      others.sort((a,b)=>Number(a.style.zIndex)-Number(b.style.zIndex))
      others.forEach((item,i)=>item.style.zIndex=String(i+3))
      el.style.zIndex=String(3+others.length)
    }
  }
  handle.onpointermove=e=>{
    if(!start || !handle.hasPointerCapture(e.pointerId)) return
    const dx=e.clientX-start.x, dy=e.clientY-start.y
    if(!moved && Math.hypot(dx,dy)<5) return
    moved=true
    el.classList.add('dragging')
    if(bounds===stage) {
      $('#restore').hidden=false
      $('.hint').hidden=true
    } else if(el===floating) {
      el.classList.add('moved')
    }
    move(el,dx,dy,bounds)
    start={x:e.clientX,y:e.clientY}
  }
  handle.onlostpointercapture=handle.onpointercancel=()=>{
    start=null
    el.classList.remove('dragging')
  }
  if(click) handle.onclick=e=>{if(!moved || e.detail===0)click()}
}
for(const {el} of scenes) movable(el,el,()=>choose(el.dataset.window))
movable($('.computer'),$('.case'))
movable(popup,popup.querySelector('.titlebar'))
for(const panel of all('.workspace .panel')) movable(panel,panel.querySelector('.titlebar'))
const mover=floating.querySelector('button')
movable(floating,mover,()=>{
  if(!scan.disabled) {
    clearTimeout(celebration)
    scanMood=cheering
    draw()
    chime()
    celebration=setTimeout(()=>{scanMood=idleMood();draw()},1300)
  }
})
function resetPosition(el) {
  for(const p of ['--x','--y','z-index']) el.style.removeProperty(p)
  el.classList.remove('moved')
}
mover.onkeydown=e=>{
  if(e.key==='Home') {
    e.preventDefault()
    resetPosition(floating)
    return
  }
  const step={ArrowUp:[0,-14],ArrowRight:[14,0],ArrowDown:[0,14],ArrowLeft:[-14,0]}[e.key]
  if(!step) return
  e.preventDefault()
  floating.classList.add('moved')
  move(floating,...step,floating.parentElement)
}
function arrange() {
  all('.movable').forEach(resetPosition)
  $('#restore').hidden=true
  $('.hint').hidden=false
}
function arrangeDemo() {
  if(!customizer.open) resetPosition(floating)
  all('.workspace .panel').forEach(resetPosition)
}
$('#arrange').onclick=$('#restore').onclick=()=>{arrange();menu.open=false;chime(392)}
document.addEventListener('keydown',e=>{if(e.key==='Escape' && !customizer.open && !reader.open)arrange()})
new ResizeObserver(arrange).observe(stage)
let previewWidth
new ResizeObserver(()=>{
  // Opening a result can change the height. Preserve the visitor's layout.
  if(previewWidth!==workspace.clientWidth) {
    arrangeDemo()
    previewWidth=workspace.clientWidth
  } else {
    for(const item of workspace.querySelectorAll('.panel, .sandbox-pet:not([hidden])')) move(item,0,0,workspace)
  }
  resizePreview()
}).observe(workspace)
$('#home').onclick=()=>resetPosition(floating)
$('#restart').onclick=()=>{
  visible.checked=animated.checked=automatic.checked=true
  threshold.value='20'
  choose('kitten')
  clearTimeout(scanJob)
  scan.disabled=false
  scan.querySelector('span').textContent='Run sample scan'
  results.innerHTML=initial
  $('#status').textContent='Preview reset'
  configure()
  arrangeDemo()
}
configure()

// Share one set of controls and one draggable pet between both previews.
const settings=$('#settings'), inlinePrefs=settings.parentElement
function placePet(desktop) {
  const old=floating.parentElement.getBoundingClientRect()
  const before=floating.getBoundingClientRect()
  desktop.append(floating)
  if(!floating.classList.contains('moved')) return
  resetPosition(floating)
  if(floating.hidden) return
  const area=desktop.getBoundingClientRect(), after=floating.getBoundingClientRect()
  const x=(before.left-old.left)/Math.max(1,old.width-before.width)
  const y=(before.top-old.top)/Math.max(1,old.height-before.height)
  floating.classList.add('moved')
  move(floating,area.left+x*(area.width-after.width)-after.left,
    area.top+y*(area.height-after.height)-after.top,desktop)
}

// Animate from the actual folder, and back to it even after a window drag.
let flight, closing=false
function flyToFolder(reverse) {
  const icon=folder.getBoundingClientRect(), box=popup.getBoundingClientRect()
  const x=icon.left+icon.width/2-box.left-box.width/2
  const y=icon.top+icon.height/2-box.top-box.height/2
  return popup.animate([
    {transform:'translate('+x+'px,'+y+'px) scale(.12)',opacity:.25},
    {transform:'none',opacity:1}
  ],{duration:reverse?170:250,easing:'cubic-bezier(.22,.85,.28,1)',direction:reverse?'reverse':'normal'})
}
folder.onclick=()=>{
  if(customizer.open) return
  resetPosition(popup)
  inlinePrefs.style.minHeight=inlinePrefs.offsetHeight+'px'
  $('.custom-body').append(settings)
  paintMini=valley(mini.querySelector('canvas'),activeWallpaper())
  customizer.showModal()
  $('.custom-body').scrollTop=0
  placePet(mini)
  animate()
  chime(554)
  if(!still()) flight=flyToFolder(false)
}
function closeCustomizer() {
  if(closing || !customizer.open) return
  closing=true
  const finish=()=>{
    inlinePrefs.append(settings)
    inlinePrefs.style.minHeight=''
    placePet(workspace)
    customizer.close()
    folder.focus({preventScroll:true})
    closing=false
    flight=paintMini=null
    animate()
  }
  if(still() || !folder.offsetWidth) return finish()
  if(flight?.playState==='running') flight.reverse()
  else flight=flyToFolder(true)
  flight.onfinish=finish
}
$('#close-customizer').onclick=closeCustomizer
customizer.oncancel=e=>{e.preventDefault();closeCustomizer()}
customizer.onclick=e=>{if(e.target===customizer) closeCustomizer()}
new ResizeObserver(()=>{
  if(!customizer.open || closing) return
  resetPosition(popup)
  if(!floating.hidden && floating.classList.contains('moved')) move(floating,0,0,mini)
}).observe(customizer)

setupReader({movable,resetPosition,still,chime,animate,pet:()=>selected,wallpaper:activeWallpaper})
setupPostcards({opener:cottage,currentPet:()=>selected,chime})
