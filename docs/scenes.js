// The valley is painted at pixel scale. Cache all terrain and cloud layers so
// animation only needs a few small moving details and two drifting cloud banks.
const {sin, cos, PI, round, floor, abs} = Math

function random(seed) {
  return n => {
    seed = seed * 16807 % 2147483647
    return floor(n * seed / 2147483647)
  }
}

function surface(w, h) {
  const canvas = document.createElement('canvas')
  canvas.width = w
  canvas.height = h
  const ctx = canvas.getContext('2d')
  function box(x,y,width,height,c) {
    ctx.fillStyle = c
    ctx.fillRect(round(x),round(y),width,height)
  }
  function oval(x,y,rx,ry,c) {
    for (let i = -ry; i <= ry; i++) {
      const r = round(rx * Math.sqrt(1 - i*i/(ry*ry+.01)))
      box(x-r,y+i,2*r+1,1,c)
    }
  }
  function line(x,y,u,v,c,size=1) {
    const n = Math.max(1,abs(u-x),abs(v-y))
    for(let i=0;i<=n;i++) box(x+(u-x)*i/n,y+(v-y)*i/n,size,size,c)
  }
  function shade(y0,y1,colors) {
    const gradient = ctx.createLinearGradient(0,y0,0,y1)
    colors.forEach((c,i)=>gradient.addColorStop(i/(colors.length-1),c))
    box(0,y0,w,y1-y0,gradient)
  }
  return {canvas,ctx,box,oval,line,shade}
}

const palettes = {
  day: {
    sky:['#55a7f4','#85c9ff','#afdeff','#d2f2ff','#fffddc'],
    cloud:['#88c5f6','#a9dafa','#d2eeff','#ecfaff','#fffff3'],
    ridge:['#93cfee','#74b7df','#62aace','#4e96b6','#4c9f9e','#57b28c'],
    lake:['#c2fbff','#6bcfea','#3da2ce'], glint:'#eeffff',
    grass:['#176566','#25836a','#439951','#62b64b','#8dce4b','#afe563','#d6f476','#fff69b'],
    flowers:['#fffcea','#ff9493','#ffce48','#fffdf9','#dfa5fc'],
    roof:'#bd5a49', wall:'#fff2c3', window:'#654956'
  },
  sunset: {
    sky:['#907cd8','#e39ad8','#ffa4ac','#ffcca2','#fff4ad'],
    cloud:['#c081bf','#df8daf','#f5a8ab','#ffcaad','#ffe8bb'],
    ridge:['#d48ca5','#bd80a0','#9f76a2','#7865a0','#66629a','#646789'],
    lake:['#fff09c','#ff9983','#ac78a1'], glint:'#fff5c7',
    grass:['#3d4164','#535278','#856070','#a77966','#cd9458','#f1b452','#ffdc78','#ffed9c'],
    flowers:['#fff2bb','#fa8378','#ffd844','#fff4ed','#db9aff'],
    roof:'#ad465b', wall:'#ffe6b9', window:'#ff9e54'
  },
  midnight: {
    sky:['#090b2b','#151a46','#2d3469','#5261aa','#b09cce'],
    cloud:['#1e2050','#272f65','#384c80','#4d6293','#697ab0'],
    ridge:['#8486b7','#6d72a2','#565d8e','#3d506f','#354d60','#34565e'],
    lake:['#ccc4f0','#779dcc','#4c6fa4'], glint:'#e9e2ff',
    grass:['#0c1d28','#163039','#224449','#285754','#438277','#67aa93','#89c7aa','#c2e5b7'],
    flowers:['#d5bcff','#dc92bb','#ffe09a','#b8d6fb','#aecadd'],
    roof:'#413055', wall:'#b8a8c5', window:'#ffe8a5'
  },
  night: {
    sky:['#0d173c','#162b60','#224683','#465b99','#af8ebb'],
    cloud:['#2a4985','#395893','#466197','#5c78ae','#758ac1'],
    ridge:['#53649b','#46578c','#354c83','#2b4372','#25396d','#263967'],
    lake:['#b8ccee','#5584bc','#2e549c'], glint:'#cfe6ff',
    grass:['#0d1936','#162648','#1c3453','#1e4863','#205d6f','#337789','#62a69a','#92cbb6'],
    flowers:['#b4ddfa','#cd93bd','#ffde8d','#adc4fc','#a2a2fd'],
    roof:'#35264c', wall:'#8d89ac', window:'#ffdb6a'
  }
}

function skyLayer(w,h,mode,p,desktop) {
  const sky = surface(w,h), rand=random(625), {shade,box,oval}=sky
  shade(0,round(h*(desktop ? .90:.78)),p.sky)
  if(mode==='night') {
    for(let i=0;i<w*.65;i++) {
      const x=rand(w), y=rand(h*.66)
      if(desktop && y<h*.45 && (w<h || (x>w*.32 && x<w*.68))) continue
      box(x,y,1,1,['#f2f4ff','#6a8ec1','#99c7f0'][rand(3)])
      if(i%19===0) {
        box(x-1,y,3,1,'#ffeac8')
        box(x,y-1,1,3,'#fffbd9')
      }
    }
    const x=w*(desktop ? .95:.88), y=h*(desktop ? .08:.15)
    oval(x,y,15,15,'#ecf6ff23')
    oval(x,y,11,11,'#fcf7c4')
    oval(x+3,y-4,9,9,'#182d5e')
  } else if(mode==='sunset') {
    oval(.5*w,.6*h,25,25,'#ffe59a55')
    oval(.5*w,.6*h,18,18,'#fff8c3')
  }
  return sky.canvas
}

// Rounded, stepped masses, with a sunlit cap and a long flat underbelly.
function clouds(w,h,p,near,desktop) {
  const layer=surface(w+28,h), rand=random(near?267:39), {box,oval}=layer
  const [base,mid,light,white,top] = p.cloud
  function bank(center,baseline,size) {
    const x=14+round(center*w), bottom=round(baseline*h), s=round(size*Math.min(w/520,h/282))
    const puffs=[]
    for(let i=-s*1.45;i<s*1.45;i+=Math.max(2,rand(6))) {
      const peak = Math.exp(-Math.pow(i/s,2)*1.45)
      const r = Math.max(3, round((.09+rand(13)/100+peak*.15)*s))
      const lift = peak*s*.52 + sin(i/s*6)*peak*s*.1
      puffs.push([x+round(i),bottom-round(lift)-rand(6),r])
    }
    for (const [dx,dy,c] of [[0,3,base],[1,1,mid],[3,-2,light],[4,-4,white],[5,-5,top]]) {
      for(const [u,v,r] of puffs) {
        const radius = Math.max(2,r - Math.max(0,dx-2))
        const end=Math.min(bottom+dy, v+dy+radius)
        const ry=round(radius*.95)
        for(let i=-ry;i<=end-v-dy;i++) {
          const width=round(radius*Math.sqrt(Math.max(0,1-i*i/(ry*ry+.1))))
          box(u+dx-width,v+dy+i,width*2+1,1,c)
        }
      }
    }
    for(let i=0;i<s*1.3;i++) {
      const u=rand(s*4)-s*2, y=rand(9)
      box(x+u,bottom+y-4,rand(s*.46)+1,1,y>5?light:white)
    }
    for(let i=0;i<s/4;i++) {
      const u=rand(s*2.6)-s*1.3, y=rand(s*.29)
      oval(x+u,bottom-y,rand(5)+2,rand(2)+1,rand(2)?light:white)
    }
  }
  if(desktop && near) {
    bank(-.02,.72,66)
    bank(.955,.7,49)
    bank(.28,.765,32)
    bank(.65,.815,28)
  } else if(desktop) {
    bank(.033,.38,17)
    bank(.97,.27,23)
    bank(.83,.57,18)
    bank(.375,.785,20)
  } else if(near) {
    bank(-.028,.54,72)
    bank(1.024,.49,86)
    bank(.52,.67,37)
    bank(.915,.615,50)
    bank(.076,.653,40)
  } else {
    bank(.095,.158,21)
    bank(.559,.235,24)
    bank(.77,.55,33)
    bank(.41,.591,12)
    bank(.71,.11,11)
    bank(.951,.281,20)
    for(let i=0;i<42;i++) {
      const y=rand(h*.4)+h*.225
      box(rand(w),y,rand(17)+3,1,'#ffffff26')
    }
  }
  return layer.canvas
}

function terrain(w,h,p,desktop) {
  const land=surface(w,h), {box,oval,line,shade}=land, rand=random(3927)
  const [deep,pine,leaf,green,grass,lime,sun,tip]=p.grass
  const horizon=round((desktop ? .855:.735)*h), ridge=p.ridge
  function hill(x) {
    const u=x/w
    return (desktop ? .823:.7)*h - (Math.pow(Math.abs(.46-u),1.75)*h*(desktop ? .35:.64)) + sin(x/33)*5+sin(x/19)*3
  }
  for(let x=0;x<w;x++) {
    const edge=hill(x)
    const peak = edge-7+sin(x/5)*2+cos(x/12)*6+sin(x/2)*.7
    box(x,peak,1,h,ridge[0])
    if(cos(x/12)<-.36) box(x,peak,1,rand(4)+2,p.cloud[2])
    box(x,edge+5+sin(x/20)*4+rand(2),1,h,ridge[1])
    box(x,(desktop ? .845:.716)*h+sin(x/27+2)*5+rand(3)-Math.pow(Math.abs(.49-x/w),2)*h*(desktop ? .24:.47),1,h,ridge[2])
  }
  shade(horizon,h,p.lake)
  for(let i=0;i<w*.64;i++) box(rand(w),horizon+rand(h*.14),1+rand(13),1,i%8?'#ffffff47':p.glint)
  const dune=x=>horizon + h*(.24-abs(.46-x/w)*.72)+cos(x/19)*1.6
  for(let x=0;x<w;x++) {
    const y=dune(x)
    const coast=round(y+4+sin(x/25)*3)
    if(coast<h) {
      box(x,coast,1,h,ridge[3])
      box(x,coast+3,1,5,ridge[4])
    }
  }
  // Meadow slopes with channels of reflected water in the middle distance.
  const slope=x=>round(h*(desktop ? .924-.044*cos((x/w)*2*PI):.842-.081*cos((x/w)*2*PI)) + 3*sin(x/21) + 2*cos(x/8))
  for(let x=0;x<w;x++) {
    const y=slope(x)
    box(x,y-5-rand(5),1,h,ridge[4])
    box(x,y-rand(4),1,h,ridge[5])
    box(x,y,1,h,grass)
    box(x,y,1,3,lime)
    if(rand(2)) box(x,y+4+rand(5),rand(5)+1,1,leaf)
  }
  function fir(x,y,size,color) {
    box(x,y-size,1,size,color)
    for(let i=0;i<size-2;i++) {
      const r=floor(i*.22+(i%4)*.35)
      box(x-r,y-size+i,r*2+1,1,color)
    }
  }
  for(let x=0;x<w;x+=rand(4)+3) {
    if (x/w>.22 && x/w<.56) continue
    fir(x,slope(x)+2,7+rand(15),rand(2)?pine:leaf)
  }
  function cottage(x,y,size) {
    const {wall,roof,window}=p
    box(x-size,y-size,2*size,size,wall)
    box(x+2,y-size,size-2,size,p.cloud[1])
    box(x-4,y-size-4,2,5,window)
    for(let i=0;i<5;i++) box(x-size-i+3,y-size-4+i,size*2-6+2*i,1,roof)
    box(x+2,y-3,2,3,window)
    box(x-4,y-4,2,2,window)
  }
  const mx=round(w*(desktop ? .09:.109)), my=slope(mx)-15
  cottage(mx+16,my+16,6)
  cottage(mx-17,my+12,5)
  // The sails are painted over this stone tower on each animation frame.
  for(let i=0;i<19;i++) {
    const r=4+floor(i/7)
    box(mx-r,my-3+i,2*r+1,1,p.wall)
    box(mx+r-2,my-3+i,3,1,p.cloud[1])
  }
  box(mx-1,my+10,3,6,p.window)
  for(let i=0;i<6;i++) box(mx-i,my-7+i,2*i+1,1,p.roof)

  // Layers of low shrubs outline the far edge of the field.
  function bush(x,y,r) {
    oval(x,y,r,r,pine)
    oval(x-1,y-2,r-1,r-1,leaf)
    for(let i=0;i<r*4;i++){
      const dx=rand(r*2-2)-r+1
      const dy=-round(Math.sqrt(r*r-dx*dx))
      const a=rand(r*.85)
      oval(x+dx,y+dy+a,rand(3)+1,rand(2)+1,a<2?lime:a<5?grass:green)
    }
  }
  const field=x=>round(h*((desktop ? .943:.862)-.039*Math.pow(x/w*2-1,2)) + sin(x/33)*2)
  for(let i=0;i<w;i+=rand(5)+4) {
    if (i>w*.22 && i<w*.49) continue
    const size=4+rand(5)+round((desktop?7:15)*Math.pow(abs(i/w*2-1),7))
    bush(i,field(i)-rand(4),size)
  }
  for(let x=0;x<w;x++) {
    const y=field(x)
    box(x,y,1,h,grass)
    box(x,y,1,3,lime)
    box(x,y-1,1,rand(3)+1,sun)
    if(rand(2)) box(x,y-2,1,2,lime)
  }
  for(let i=0;i<w*2.6;i++) {
    const x=rand(w), y=field(x)+rand(h*.15)
    const l=rand(7)+1
    const color=[leaf,green,lime,grass,sun,lime][rand(6)]
    box(x,y,l,1,color)
    if(rand(2)) box(x+l,y-1,1,1,color)
  }
  function flower(x,y,size,color) {
    const n=size, m=y+n*4
    line(x,m,x,y,leaf,n)
    box(x-2*n,y+n*2,2*n,n,pine)
    box(x+n,y+n*2+1,2*n,n,green)
    box(x-n,y,3*n,n,color)
    box(x,y-n,n,3*n,color)
    box(x,y,n,n,p.flowers[2])
  }
  for(let i=0;i<w*.14;i++) {
    const x=rand(w)
    flower(x,field(x)+rand(h*.13),1,p.flowers[rand(5)])
  }
  for(let x=0;x<w;x+=1) {
    const y=h-1-Math.pow(abs(x/w*2-1),4)*h*(desktop ? .028:.054)-Math.sin(x/17)*2
    box(x,y-rand(6),1,26,green)
    box(x,y-rand(3),1,26,leaf)
    if(rand(2)===0) {
      line(x,y,x+2,y-2-rand(6),grass,1)
      line(x,y+2,x-2,y-2,pine,1)
    }
    if(!rand(8)) flower(x,y-rand(8),rand(2)+1,p.flowers[rand(5)])
  }
  return {canvas:land.canvas,mx,my,cottage:{x:mx+16,y:my+11}}
}

export function valley(canvas, mode, desktop=false, onLandmarks) {
  const w=canvas.width, h=canvas.height, ctx=canvas.getContext('2d')
  const p={...palettes[mode]}
  if(desktop && mode==='day') {
    p.sky=['#b8dffb','#d1ecff','#e2f6ff','#f0faff','#fffce7']
    p.cloud=['#c0e1f8','#c7e9ff','#dbf3ff','#f3fdff','#ffffff']
  }
  if(desktop && mode==='sunset') p.sky=['#ceaef4','#ffbfd6','#ffcfaf','#ffe2b2','#fffabe']
  const night=mode==='night'||mode==='midnight'
  const star={x:round(w*.56),y:round(h*.075)}
  const sky=skyLayer(w,h,night?'night':mode,p,desktop), back=clouds(w,h,p,false,desktop), front=clouds(w,h,p,true,desktop)
  const {canvas:field,mx,my,cottage}=terrain(w,h,p,desktop)
  onLandmarks?.({cottage,star})
  function dot(x,y,c,width=1,height=1) {
    ctx.fillStyle=c
    ctx.fillRect(round(x),round(y),width,height)
  }
  return time => {
    ctx.drawImage(sky,0,0)
    ctx.drawImage(back,-14+round(10*sin(time*.094)),0)
    ctx.drawImage(front,-14+round(6*sin(time*.125)),0)
    ctx.drawImage(field,0,0)
    if(desktop && night) {
      dot(star.x-5,star.y,'#fff2be',11,1)
      dot(star.x,star.y-5,'#fff2be',1,11)
      dot(star.x-1,star.y-1,'#fffdf4',3,3)
      if(mode==='midnight') dot(star.x-2,star.y-2,'#fff7dc66',5,5)
    }
    for(let j=0;j<4;j++) {
      const a=PI*(.24+j/2)+time*.43, dx=cos(a), dy=sin(a)
      for(let i=0;i<14;i+=.5) {
        dot(mx+i*dx,my+i*dy,p.window)
        if(i>4) dot(mx+i*dx-dy,my+i*dy+dx,p.wall,2,2)
      }
    }
    dot(mx-1,my-1,p.window,3,3)
    for(let i=0;i<9;i++) {
      const x=w*(.31+.016*i), y=h*((desktop ? .86:.745)+((i*13)%8)*.008)
      if(sin(time*1.6+i*33)>.55) dot(x,y,p.glint,4,1)
    }
    for(let i=0;i<5;i++) {
      const x=((time*4+w*.433+1000-8*i)%(w+36))-10
      const y=h*(desktop ? .73:.188)+sin(time*.8+i)*2+abs(i-2)*3
      for(let k=-2;k<=2;k++) dot(x+k,y-abs(k)*sin(time*4+i)*.72,p.ridge[3])
    }
    // Butterflies in the wildflowers become fireflies after dark.
    for(let i=0;i<10;i++) {
      const x=w*((i*37+5)%100)/100+sin(time*.62+i*7)*10
      const y=h*((desktop ? .89:.82)+.04*sin(time*.44+i))+sin(time*3+i)*1.5
      if (night) {
        const r=1+round(1+cos(time*2+i))
        dot(x-r,y-r,'#dfff8033',2*r+1,2*r+1)
        dot(x,y,'#fffcb5')
      } else {
        const c=p.flowers[i%3], r=sin(time*8+i)>0 ? 2:1
        dot(x-r,y-1,c,r,2)
        dot(x+1,y-1,c,r,2)
        dot(x,y,p.window,1,2)
      }
    }
  }
}
