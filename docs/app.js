import {landscape, drawHills} from './scenes.js'

const $ = query => document.querySelector(query)
const all = query => Array.from(document.querySelectorAll(query))
const stage = $('.stage')
const windows = all('.window')
const choices = all('[data-choice]')
const actor = $('#actor')
const reduce = matchMedia('(prefers-reduced-motion: reduce)')
const night = () => document.documentElement.classList.contains('night')
const clock = new Intl.DateTimeFormat(undefined, {hour:'numeric',minute:'2-digit'})
const setClock = () => { $('time').textContent = clock.format(new Date()) }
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
$('#theme').onclick = e => {
  const on = document.documentElement.classList.toggle('night')
  toggle(e.currentTarget,on,on?'sun':'moon')
  drawHills($('#hills'), on)
  chime(on ? 330:660)
}

// Each mood matches one row in the app's exported sprite sheet.
const happy=0, worried=1, sleepy=2, searching=3, cheering=4
const scenes = windows.map((el, i) => ({
  el, sprite:el.querySelector('.sprite'), draw:landscape(el.querySelector('canvas'),el.dataset.pet),
  phase:i*1450, timer:null
}))
let scanMood=worried, celebration
let desktopOn=true, demoOn=false
let tick=0, timer
function pose(sprite, mood, elapsed) {
  // A single short frame is the blink in the two idle animations.
  let frame=0
  if (!reduce.matches) {
    if (mood === happy || mood === worried) {
      const time=elapsed % 7300
      frame=Math.floor((time+(time>=3400?500:0))/650)
    } else frame=Math.floor(elapsed/(mood===sleepy?900:240))%12
  }
  const pos = (frame/11*100)+'% '+(mood*25)+'%'
  if (sprite.style.backgroundPosition!==pos) sprite.style.backgroundPosition=pos
}
function draw() {
  const now=performance.now()
  if(desktopOn) {
    for (const {el, sprite, draw, phase} of scenes) {
      draw(tick)
      const mood = el.classList.contains('speaking') ? cheering :
        el.classList.contains('dragging') ? searching : night() ? sleepy : happy
      pose(sprite,mood,now+phase)
    }
    tick++
  }
  if(demoOn) pose(actor, scanMood, now)
}
function animate() {
  clearInterval(timer)
  draw()
  if(!document.hidden && !reduce.matches && (desktopOn||demoOn)) timer=setInterval(draw,100)
}
const observer = new IntersectionObserver(entries => {
  for (const entry of entries) {
    if(entry.target===stage) desktopOn=entry.isIntersecting
    else demoOn=entry.isIntersecting
  }
  animate()
})
observer.observe(stage)
observer.observe($('.panel'))
document.addEventListener('visibilitychange',animate)
reduce.addEventListener('change',animate)
$('#theme').addEventListener('click',draw)
animate()

const greetings = {
  kitten:'Purrfect pick!',
  rabbit:'Hop to it!',
  corgi:'Ready to sniff!',
  penguin:'Ice to meet you!'
}
function choose(pet) {
  for(const choice of choices) choice.setAttribute('aria-pressed',String(choice.dataset.choice===pet))
  for(const {el, timer} of scenes) {
    clearTimeout(timer)
    el.classList.remove('speaking')
    el.setAttribute('aria-pressed',String(el.dataset.pet===pet))
  }
  actor.className='sprite '+pet
  const scene=scenes.find(item => item.el.dataset.pet===pet)
  const bubble = scene.el.querySelector('.bubble')
  bubble.textContent=greetings[pet]
  const tooHigh = scene.el.getBoundingClientRect().top < $('header').offsetHeight+56
  bubble.classList.toggle('below',tooHigh)
  scene.el.classList.add('speaking')
  $('#message').textContent='Selected '+pet+' for the sample scan.'
  scene.timer=setTimeout(() => {scene.el.classList.remove('speaking');draw()},1900)
  chime([530,660,440,590][scenes.indexOf(scene)])
  draw()
}
for (const button of choices) button.onclick=()=>choose(button.dataset.choice)

// Drag only within this desktop. A simple tap still picks the demo pet.
const clamp=(v,min,max)=>Math.max(min, Math.min(max,v))
function elevate(el) {
  const rest=windows.filter(item=>item!==el).sort((a,b)=>Number(a.style.zIndex)-Number(b.style.zIndex))
  rest.forEach((item,i)=>item.style.zIndex=String(i+3))
  el.style.zIndex='7'
}
for (const el of windows) {
  let drag, moved=false
  el.onpointerdown = e => {
    if(!e.isPrimary || e.button!==0) return
    const r=el.getBoundingClientRect(), box=stage.getBoundingClientRect()
    drag={x:e.clientX, y:e.clientY, left:r.left-box.left, top:r.top-box.top,
      width:r.width, height:r.height, dx:parseFloat(el.style.getPropertyValue('--x'))||0,
      dy:parseFloat(el.style.getPropertyValue('--y'))||0}
    moved=false
    el.setPointerCapture(e.pointerId)
    elevate(el)
  }
  el.onpointermove = e => {
    if(!drag || !el.hasPointerCapture(e.pointerId)) return
    const dx=e.clientX-drag.x, dy=e.clientY-drag.y
    if(!moved && Math.hypot(dx,dy)<5) return
    moved=true
    el.classList.add('dragging')
    $('#restore').hidden=false
    $('.hint').hidden=true
    const x=clamp(dx,6-drag.left,stage.clientWidth-drag.width-6-drag.left)
    const y=clamp(dy,6-drag.top,stage.clientHeight-drag.height-6-drag.top)
    el.style.setProperty('--x',Math.round(drag.dx+x)+'px')
    el.style.setProperty('--y',Math.round(drag.dy+y)+'px')
  }
  el.onlostpointercapture=el.onpointercancel=()=>{
    drag=null
    el.classList.remove('dragging')
  }
  el.onclick=e=>{
    if (!moved || e.detail===0) {
      elevate(el)
      choose(el.dataset.pet)
    }
  }
}
function reset() {
  for(const el of windows) {
    for(const p of ['--x','--y','z-index']) el.style.removeProperty(p)
  }
  $('#restore').hidden=true
  $('.hint').hidden=false
}
$('#restore').onclick=()=>{reset();chime(392)}
document.addEventListener('keydown',e=>{if(e.key==='Escape')reset()})
new ResizeObserver(()=>{reset();drawHills($('#hills'),night())}).observe(stage)

// These are invented example sizes. The site never asks for access to a disk.
const samples=[
  ['Unindexed npm files','Quick cleanup','1.4 GB','These cache files are over 30 days old and have no matching index entry. Macy asks for confirmation before moving the batch to Trash.'],
  ['Homebrew downloads','Review first','640 MB','Choose which old package downloads to keep. Save any you still need for offline installs.'],
  ['Chrome cache','Guidance only','970 MB','Macy shows you where to review cached files in Chrome. It leaves site data and passwords alone.'],
  ['Xcode simulators','Protected','8.2 GB','Macy reports the size of your simulators and leaves them in place.']
]
const scan=$('#scan'), results=$('#samples')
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
  setTimeout(()=>{
    scanMood=cheering
    scan.disabled=false
    scan.querySelector('span').textContent='Scan again'
    results.innerHTML=samples.map(([name,kind,size,description])=>
      '<details name="sample"><summary><span>'+name+'<small>'+kind+'</small></span><b>'+size+
      '</b></summary><p>'+description+'</p></details>').join('')
    $('#status').textContent='Sample scan complete. Select a row to see how Macy handles those files.'
    draw()
    chime(784)
    celebration=setTimeout(()=>{scanMood=happy;draw()},2400)
  },reduce.matches ? 0 : 1900)
}
