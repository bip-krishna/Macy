import {valley} from './scenes.js?v=3'

const cards={
  kitten:{
    byline:'Macy the kitten', sky:'day', color:'#447f65',
    message:['There’s a sunny patch by the lake.','I saved the warm half for you.']
  },
  corgi:{
    byline:'Corgi', sky:'sunset', color:'#ab553c',
    message:['I followed a path past the windmill.','It went exactly where the snacks are.']
  },
  rabbit:{
    byline:'Rabbit', sky:'day', color:'#765481',
    message:['The clover’s up by the front step.','Come by before I eat the address.']
  },
  penguin:{
    byline:'Penguin', sky:'midnight', color:'#485d98',
    message:['I left the lantern on by the water.','Take the long way home.']
  }
}
const spriteImages=new Map()

function petImage(kind) {
  if(!spriteImages.has(kind)) {
    const img=new Image()
    img.src=new URL('assets/'+kind+'.png',import.meta.url).href
    const pending=img.decode().then(()=>img).catch(error=>{
      spriteImages.delete(kind)
      throw error
    })
    spriteImages.set(kind,pending)
  }
  return spriteImages.get(kind)
}

function paintCard(canvas,kind,img) {
  const card=cards[kind]
  const ctx=canvas.getContext('2d'), {width,height}=canvas
  ctx.imageSmoothingEnabled=false
  ctx.fillStyle='#fbf0d9'
  ctx.fillRect(0,0,width,height)
  ctx.strokeStyle=card.color
  ctx.lineWidth=2
  ctx.strokeRect(17,17,width-34,height-34)
  ctx.strokeRect(23,23,width-46,height-46)

  const meadow=document.createElement('canvas')
  meadow.width=235
  meadow.height=247
  valley(meadow,card.sky)(7)
  ctx.drawImage(meadow,36,36,470,494)
  const tile=img.naturalWidth/12
  ctx.drawImage(img,0,0,tile,tile,154,335,172,172)
  ctx.strokeStyle='#253642'
  ctx.lineWidth=3
  ctx.strokeRect(36,36,470,494)

  ctx.fillStyle=card.color
  ctx.font='700 15px monospace'
  ctx.fillText('MEADOW POST',541,73)
  ctx.fillRect(541,86,104,2)
  ctx.fillStyle='#252d38'
  ctx.font='650 57px Fredoka, sans-serif'
  ctx.fillText('Greetings from',539,155)
  ctx.fillText('the meadow',539,214)
  ctx.strokeStyle=card.color
  ctx.lineWidth=1
  ctx.beginPath()
  ctx.moveTo(541,247)
  ctx.lineTo(916,247)
  ctx.stroke()
  ctx.font='500 22px "DM Sans", sans-serif'
  card.message.forEach((line,i)=>ctx.fillText(line,541,297+i*34,375))
  ctx.font='700 29px Caveat, cursive'
  ctx.fillText(card.byline,541,401)

  ctx.save()
  ctx.translate(845,396)
  ctx.rotate(.13)
  ctx.fillStyle='#fffaf0'
  ctx.fillRect(0,0,71,91)
  ctx.strokeStyle=card.color
  ctx.lineWidth=2
  ctx.setLineDash([2,4])
  ctx.strokeRect(4,4,63,83)
  ctx.setLineDash([])
  ctx.drawImage(img,0,0,tile,tile,7,7,57,57)
  ctx.fillStyle=card.color
  ctx.font='700 9px monospace'
  ctx.fillText('2 TREATS',13,74)
  ctx.restore()

  ctx.fillStyle=card.color
  ctx.font='700 13px monospace'
  ctx.fillText('MACY / POSTCARDS FROM THE MEADOW',37,552)
  ctx.textAlign='right'
  ctx.fillText('NO. 0'+(Object.keys(cards).indexOf(kind)+1)+' / 04',918,552)
  ctx.textAlign='left'
}

export function setupPostcards({opener,currentPet,chime}) {
  const dialog=document.querySelector('#postcards')
  const canvas=dialog.querySelector('canvas')
  const download=dialog.querySelector('.postcard-download')
  const status=dialog.querySelector('.postcard-status')
  const choices=Array.from(dialog.querySelectorAll('[data-post-pet]'))
  let selection=0

  async function select(kind) {
    const request=++selection, card=cards[kind]
    choices.forEach(btn=>btn.setAttribute('aria-pressed',String(btn.dataset.postPet===kind)))
    download.hidden=true
    status.hidden=false
    status.textContent='Getting your postcard ready…'
    canvas.hidden=true
    try {
      const [img]=await Promise.all([
        petImage(kind),
        document.fonts.ready,
        document.fonts.load('700 29px Caveat')
      ])
      if(request!==selection || !dialog.open) return
      paintCard(canvas,kind,img)
      canvas.setAttribute('aria-label',card.byline+'’s postcard. '+card.message.join(' '))
      download.href=canvas.toDataURL('image/png')
      download.download='Macy-meadow-'+kind+'.png'
      status.hidden=true
      canvas.hidden=false
      download.hidden=false
    } catch {
      if(request===selection && dialog.open) status.textContent='The postcard didn’t load. Pick a pet to try again.'
    }
  }

  opener.onclick=()=>{
    if(dialog.open) return
    dialog.showModal()
    select(currentPet())
    chime(530)
  }
  choices.forEach(btn=>btn.onclick=()=>select(btn.dataset.postPet))
  dialog.querySelector('.postcards-close').onclick=()=>dialog.close()
  dialog.addEventListener('close',()=>{
    selection++
    opener.focus({preventScroll:true})
  })
}
