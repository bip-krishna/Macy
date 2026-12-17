import {valley} from './scenes.js?v=3'

const origin='https://infinitemac.org'
// Infinite Mac mounts remote disks by byte range. Pin the two original Macy
// disk images so a deploy cannot replace bytes midway through a guest session.
const macDisks={
  guide:'https://raw.githubusercontent.com/bip-krishna/Macy/6be59d1f656c8afca1f67a4554355442ac1dc3c5/docs/assets/Macy-Guide.dsk',
  extras:'https://raw.githubusercontent.com/bip-krishna/Macy/01286fd038e36813467bcac58eac3cb8d0492e63/docs/assets/Macy-Extras.dsk'
}

export function setupReader({movable,resetPosition,still,chime,animate,pet,wallpaper}) {
  const shortcut=document.querySelector('.manual')
  const reader=document.querySelector('#guide-mac')
  const $=s=>reader.querySelector(s)
  const machine=$('.machine'), desk=$('.finder'), sheet=$('.document')
  const paper=$('.doc-paper'), bar=$('.doc-bar'), turn=$('#turn-page')
  const menus=Array.from(reader.querySelectorAll('.finder-bar details'))
  const pages={
    install:'Read Me.txt',launch:'First launch',disk:'Macy HD',about:'About Macy',
    lost:'Lost & Found',sock:'one-sock.txt',meow:'unsent-meow.txt',
    receipt:'treat-receipt.txt',profiler:'Macy System Profiler'
  }
  const foundFiles=new Set(['sock','meow','receipt'])
  const claimPet=$('.receipt-claim .sprite')
  let claimMotion
  const guest=$('.guest'), boot=$('#boot'), message=$('.boot-message')
  const guideCaption=$('[data-guest=guide]'), extrasCaption=$('[data-guest=extras]')
  const extrasFloppy=$('.finder-icons [data-action=extras]')
  let opening, closing=false, frame, startupTimer, guestLauncher

  // Reuse the release links, instructions, and safety notes from the inline guide.
  const source=document.querySelector('#install')
  const copy=(selector,to)=>source.querySelectorAll(selector).forEach(el=>$(to).append(el.cloneNode(true)))
  copy('.copy ol','.steps')
  copy('.checks a','.volume-links')
  $('.volume-links a').after(' · ')
  const heading=document.createElement('h2')
  heading.textContent=source.querySelector('#guide-title').textContent
  $('[data-doc=launch]').append(heading)
  copy('.guide-body>div>:is(p,ol,details,a)','[data-doc=launch]')
  for(const link of reader.querySelectorAll('[data-download]')) link.href=source.querySelector('.download').href
  for(const link of paper.querySelectorAll('a')) {
    link.target='_blank'
    link.rel='noopener'
  }

  function closeMenus(except=null) {
    for(const menu of menus) if(menu!==except) menu.open=false
  }
  for(const menu of menus) {
    menu.ontoggle=()=>{if(menu.open) closeMenus(menu)}
    menu.onfocusout=e=>{if(!menu.contains(e.relatedTarget) && e.relatedTarget) menu.open=false}
  }
  reader.onpointerdown=e=>closeMenus(e.target.closest('.finder-bar details'))

  function zoom(on) {
    resetPosition(sheet)
    sheet.classList.toggle('zoomed',on)
    bar.querySelector('[data-action=zoom]').setAttribute('aria-pressed',String(on))
  }
  function show(page) {
    for(const article of paper.children) article.hidden=article.dataset.doc!==page
    $('#document-name').textContent=pages[page]
    turn.dataset.page=foundFiles.has(page)?'lost':page==='install'?'launch':'install'
    turn.textContent=foundFiles.has(page)?'← Lost & Found':page==='install'?'First launch →':'← Installation'
    if(sheet.hidden) zoom(false)
    sheet.hidden=false
    paper.scrollTop=0
    paper.focus({preventScroll:true})
    claimMotion?.cancel()
    if(page==='receipt') {
      claimPet.className='sprite '+pet()
      if(!still()) {
        claimMotion=claimPet.animate([
          {transform:'translate(-72px,10px)',opacity:0},
          {transform:'translate(-42px,-4px)',opacity:1},
          {transform:'translate(-20px,4px)',opacity:1},
          {transform:'translate(0,0)',opacity:1}
        ],{duration:460,easing:'ease-out'})
      }
      chime(620)
    }
  }
  function hide() {
    sheet.hidden=true
    $('.finder-icons [data-page=install]').focus({preventScroll:true})
  }
  function paint() {
    const layer=$('.finder canvas')
    layer.width=Math.max(150,Math.round(desk.clientWidth/2))
    layer.height=Math.max(100,Math.round(desk.clientHeight/2))
    valley(layer,wallpaper())(7)
  }
  movable(sheet,bar)
  bar.ondblclick=e=>{if(!e.target.closest('button')) zoom(!sheet.classList.contains('zoomed'))}
  new ResizeObserver(()=>{
    if(!desk.clientWidth) return
    resetPosition(sheet)
    paint()
  }).observe(desk)

  // Preserve the guest resolution during a resize. Rebooting on rotation would
  // close the document in the emulated machine.
  function fitGuest() {
    if(!frame) return
    frame.style.scale=String(Math.min(guest.clientWidth/frame.width,guest.clientHeight/frame.height))
  }
  new ResizeObserver(fitGuest).observe(guest)
  function stopGuest(error) {
    clearTimeout(startupTimer)
    frame?.remove()
    frame=null
    message.textContent=error||''
    $('.emulation').hidden=!error
    $('.classic').hidden=!!error
    if(!error) {
      boot.title='Start Mac OS 8 via Infinite Mac'
      $('#boot span').textContent='Boot Mac OS 8'
      $('#boot small').textContent='via Infinite Mac'
      if(reader.open) guestLauncher?.focus({preventScroll:true})
      guestLauncher=null
    }
  }
  function bootGuest(mode, launcher) {
    const extras=mode==='extras'
    guestLauncher=launcher
    $('.classic').hidden=true
    $('.emulation').hidden=false
    guideCaption.hidden=extras
    extrasCaption.hidden=!extras
    boot.title='Stop Mac OS 8 and return to the desktop'
    $('#boot span').textContent='Back to desktop'
    $('#boot small').textContent='Stop Mac OS 8'
    boot.focus({preventScroll:true})
    message.textContent=extras?'Starting Mac OS 8 with Macy Extras…':'Starting Infinite Mac…'
    frame=document.createElement('iframe')
    frame.title=extras?'Mac OS 8 with Macy Extras and Infinite HD':'Mac OS 8 with the Macy Guide disk'
    frame.referrerPolicy='no-referrer'
    frame.width=Math.max(640,guest.clientWidth)
    frame.height=Math.max(480,guest.clientHeight)
    const url=new URL('/embed',origin)
    url.search=new URLSearchParams({disk:'Mac OS 8.0',library:'false',disk_url:macDisks[mode]})
    if(extras) url.searchParams.set('infinite_hd','true')
    frame.src=url
    guest.append(frame)
    fitGuest()
    startupTimer=setTimeout(()=>stopGuest('Infinite Mac didn’t respond. Use Back to desktop to try again.'),extras?75000:45000)
  }
  window.addEventListener('message',e=>{
    if(!frame || e.source!==frame.contentWindow || e.origin!==origin) return
    switch(e.data?.type) {
      case 'emulator_loaded':
        clearTimeout(startupTimer)
        message.textContent=''
        break
      case 'emulator_exited': stopGuest(); break
      case 'emulator_error': stopGuest('Mac OS 8 couldn’t start. Use Back to desktop to try again.'); break
    }
  })
  boot.onclick=()=>{
    if($('.emulation').hidden) bootGuest('guide',boot)
    else stopGuest()
  }

  // Expand the computer already sitting beside the download button.
  function fly(reverse) {
    const small=document.querySelector('.computer').getBoundingClientRect()
    const big=machine.getBoundingClientRect()
    const dx=small.left+small.width/2-big.left-big.width/2
    const dy=small.top+small.height*.39-big.top-big.height/2
    const transform='translate('+dx+'px,'+dy+'px) scale('+(small.width*.8/big.width)+')'
    return machine.animate([{transform,opacity:0},{transform:'none',opacity:1}],
      {duration:reverse?190:310,direction:reverse?'reverse':'normal',easing:'cubic-bezier(.22,.82,.25,1)'})
  }
  function exit() {
    if(closing || !reader.open) return
    closing=true
    const finish=()=>{
      reader.close()
      stopGuest()
      shortcut.focus({preventScroll:true})
      closing=false
      opening=null
      animate()
    }
    if(still() || frame) return finish()
    if(opening?.playState==='running') opening.reverse()
    else opening=fly(true)
    opening.onfinish=finish
  }
  shortcut.onclick=e=>{
    if(e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || !reader.showModal) return
    e.preventDefault()
    if(reader.open) return
    $('.finder-pet .sprite').className='sprite '+pet()
    reader.showModal()
    zoom(false)
    show('install')
    paint()
    chime(392)
    animate()
    if(!still()) opening=fly(false)
  }
  reader.oncancel=e=>{
    e.preventDefault()
    const open=menus.find(menu=>menu.open)
    if(open) {
      closeMenus()
      open.querySelector('summary').focus()
    } else if(!$('.emulation').hidden) stopGuest()
    else exit()
  }
  reader.onclick=e=>{
    if(e.target===reader) return exit()
    const target=e.target.closest('a,button')
    if(!target) return
    closeMenus()
    const {page,action}=target.dataset
    if(target.matches('.about-macy') && e.altKey) show('profiler')
    else if(page) show(page)
    if(action==='exit') exit()
    if(action==='hide') hide()
    if(action==='extras') bootGuest('extras',extrasFloppy)
    if(action==='zoom' || action==='center') {
      sheet.hidden=false
      zoom(action==='zoom' && !sheet.classList.contains('zoomed'))
    }
    if(action==='wallpaper') desk.classList.toggle('platinum')
  }
}
