// Draw each landscape once at pixel scale. Only the short effects layers change.
function painter(canvas) {
  const ctx = canvas.getContext('2d')
  const W = canvas.width, H = canvas.height
  const rect = (x, y, w, h, color) => {
    ctx.fillStyle = color
    ctx.fillRect(Math.round(x), Math.round(y), w, h)
  }
  function oval(x, y, a, b, color) {
    for (let i = -b; i <= b; i++) {
      const r = Math.round(a * Math.sqrt(1 - i * i / (b * b + .5)))
      rect(x - r, y + i, 2 * r + 1, 1, color)
    }
  }
  function sky(...colors) {
    const g = ctx.createLinearGradient(0, 0, 0, H * .8)
    colors.forEach((c, i) => g.addColorStop(i / (colors.length - 1), c))
    rect(0, 0, W, H, g)
  }
  function ridge(ground, hue, edge, line = 1) {
    for (let x = 0; x < W; x++) {
      const y = Math.round(ground(x))
      rect(x, y, 1, H - y, hue)
      if (edge) rect(x, y, 1, line, edge)
    }
  }
  function cloud(x, y, color, shade) {
    rect(x - 14, y, 30, 2, shade)
    rect(x - 10, y + 2, 20, 1, shade)
    rect(x - 11, y - 1, 23, 2, color)
    rect(x - 9, y - 3, 7, 2, color)
    rect(x - 5, y - 5, 10, 5, color)
    rect(x - 3, y - 6, 6, 2, color)
    rect(x + 4, y - 2, 5, 2, color)
    rect(x + 17, y + 1, 3, 1, color)
  }
  function star(x, y, c) {
    rect(x, y - 1, 1, 3, c)
    rect(x - 1, y, 3, 1, c)
  }
  function flower(x, y, color, stem) {
    rect(x, y, 1, 4, stem)
    rect(x - 1, y + 2, 1, 1, stem)
    star(x, y, color)
    rect(x, y, 1, 1, '#ffb835')
  }
  function bush(x, y, r, [dark, mid, light]) {
    oval(x, y, r, r, dark)
    oval(x - 1, y - 2, r - 1, r - 1, mid)
    oval(x - 2, y - 3, r - 3, r - 3, light)
    rect(x, y - r + 1, 2, 2, light)
    rect(x - r + 2, y, 2, 1, light)
    rect(x + 2, y - 1, 2, 2, mid)
    rect(x + r - 3, y + 1, 2, 2, mid)
  }
  return {ctx, W, H, rect, oval, sky, ridge, cloud, star, flower, bush}
}

function rng(seed) {
  return n => {
    seed = (seed * 16807) % 2147483647
    return Math.floor(seed / 2147483647 * n)
  }
}

function garden(p, spring) {
  const {sky, cloud, ridge, rect, bush, flower, oval} = p
  const random = rng(27)
  const green = ['#388f66','#64b853','#a1d951']
  const pink = ['#de729d','#ff99ba','#ffc5d0']
  const foliage = spring ? pink : green
  if (spring) sky('#e6b6ec','#ffd2ce','#fff8dc')
  else sky('#73ccff','#9be2ff','#ffffe2')
  oval(spring ? 24 : 75, 14, 7, 7, spring ? '#fffbe7' : '#fff9b3')
  cloud(14, 16, '#fffef6', spring ? '#f7daf0' : '#e2f9ff')
  cloud(74, 23, '#fffef6', spring ? '#f7daf0' : '#e2f9ff')
  ridge(x => 35 + 4 * Math.sin(x / 9) - 3 * Math.cos(x / 8),
    spring ? '#deb4dd' : '#79d3c1', spring ? '#f4cade' : '#90e2c7', 2)
  ridge(x => 42 + 4 * Math.sin(x / 12 + 4), spring ? '#c597ca' : '#4ab4a2')
  rect(0, 43, 96, 9, spring ? '#f7c4dc' : '#a7eee6')
  for (let i=0;i<18;i++) rect(random(96), 43 + random(6), random(9), 1,'#fff9db')
  // Staggered canopy and branches wrap around the window edge.
  const tx = spring ? 87 : 6
  rect(tx-2, 22, 5, 30, '#915160')
  rect(tx-2, 26, 2, 25, '#ba7060')
  for (let i=0;i<11;i++) rect(tx-i, 36-i, 3, 3,'#915160')
  for (const [x, y, r] of [[0,24,11],[-12,21,9],[11,20,10],[-7,12,9],[6,10,10],[0,8,8]]) {
    bush(tx+x, y, r, foliage)
  }
  for (let i=0;i<6;i++) {
    bush(i*6-3,50+random(5),random(5)+5, spring ? pink : green)
    bush(96-i*5,49+random(6),random(6)+5,foliage)
  }
  ridge(x => 50 + 2 * Math.sin(x / 19), spring ? '#a5cb79' : '#82c952', '#d8ee79', 3)
  for (let i=0;i<94;i++) {
    const x=random(96), y=52+random(14)
    rect(x,y,random(3)+1,1,['#c1e95d','#71b149','#ddf984'][i%3])
  }
  for (const x of [2,8,13,17,25,32,65,73,79,82,90,94]) {
    flower(x,53+random(11),['#fffdf3','#ff8591','#fff29d'][random(3)],'#408644')
  }
}

function glacier({sky,rect,oval,ridge,star}) {
  const random = rng(53)
  sky('#373776','#636acc','#dda1d7')
  for(let i=0;i<55;i++) rect(random(96),random(31),1,1,'#bfbafe')
  for(const [x,y] of [[6,8],[19,24],[77,19],[61,7],[29,12]]) star(x,y,'#fffbea')
  oval(83,11,6,6,'#ffface')
  oval(85,9,5,5,'#5456ac')
  for(const [x0,y0,slope] of [[9,24,.73],[28,31,1],[87,26,1],[72,32,.8]]) {
    for(let x=-21;x<=21;x++) {
      const y = y0 + Math.round(Math.abs(x)*slope)
      rect(x+x0,y,1,24,x>0?'#757dc7':'#a7b9ef')
      if(y-y0<7) rect(x+x0,y,1,2+random(3),x>0?'#bed5ff':'#fffaff')
    }
  }
  rect(0,43,96,22,'#5a80c7')
  for(let i=0;i<50;i++) rect(random(96),43+random(20),random(7)+2,1,'#94c7f6')
  ridge(x=>52+2*Math.sin(x/17)-Math.cos(x/6),'#b3e4fd','#faf8ff',4)
  for(let i=0;i<28;i++) rect(random(96),55+random(10),random(4)+1,1,'#e8fbff')
  for(const [x,y,h] of [[4,51,19],[13,54,15],[86,52,12],[92,50,23]]) {
    rect(x-1,y-5,3,6,'#4a4483')
    for(let i=0;i<h;i++) {
      const r = Math.floor(i/6+i%6/2.3)
      rect(x-r,y-h-4+i,r*2+1,1,i%6>3?'#42629c':'#72a6d4')
      if(i%6===0) rect(x-r-1,y-h-4+i,r*2+3,1,'#eff6ff')
    }
  }
}

function beach({sky,cloud,rect,oval,ridge,star}) {
  const random = rng(87)
  sky('#ff9d96','#ffce92','#fff4b6')
  oval(22,28,10,10,'#fff9c7')
  cloud(9,16,'#fff2d2','#ffddb6')
  cloud(61,11,'#fff2d2','#ffddb6')
  rect(0,37,96,20,'#48c6d3')
  rect(0,37,96,4,'#369bba')
  for(let i=0;i<65;i++) rect(random(96),37+random(17),random(6)+1,1,'#9debe1')
  for(let i=0;i<24;i++) rect(16+random(14),37+random(10),random(5)+2,1,'#fff4b6')
  ridge(x=>51+2*Math.sin(x/10),'#ffcf89','#fff8dc',3)
  for(let i=0;i<72;i++) rect(random(96),54+random(12),random(3)+1,1,i%2?'#eba56d':'#ffecaf')
  for(let i=0;i<31;i++) {
    const x = 86 - Math.floor(i*i / 95)
    rect(x, 53-i, 5, 1, '#94505a')
    rect(x, 53-i, i%5===0 ? 1:3, 1, '#d07e4d')
  }
  for(const [length,dx,dy] of [[18,-1,.18],[21,1,.2],[15,-1,-.65],[14,1,-.7],[13,1,.8],[13,-1,.86]]) {
    for(let i=0;i<length;i++) {
      const x=79+dx*i, y=23+i*dy-5*Math.sin(Math.PI*i/length)
      const size = i>length-4 ? 2 : 4
      rect(x,y,1,size+(i%4===0?0:2),'#19806b')
      rect(x,y,1,size-1,i%5===0?'#49a75e':'#92ce56')
    }
  }
  oval(78,26,2,2,'#9f5346')
  oval(82,27,2,2,'#793e40')
  star(11,58,'#ff795d')
  star(76,61,'#fff3dd')
}

export function landscape(canvas, pet) {
  const base = document.createElement('canvas')
  base.width=canvas.width
  base.height=canvas.height
  const p = painter(base)
  if (pet==='penguin') glacier(p)
  else if (pet==='corgi') beach(p)
  else garden(p, pet==='rabbit')
  const {ctx,rect,star} = painter(canvas)
  return tick => {
    ctx.drawImage(base,0,0)
    if (pet==='penguin' || pet==='rabbit') {
      const snowy = pet==='penguin'
      for (let i=0;i<14;i++) {
        const x = (i*37+5*Math.sin(tick/11+i)+96)%96
        const y = (i*17+tick*(1+i%3)/4)%60
        rect(x,y,snowy?1:2,1,snowy?'#fff':'#fff4f9')
        if(!snowy) rect(x+1,y-1,1,1,'#ff8fb8')
      }
    } else if (pet==='corgi') {
      for (let i=0;i<5;i++) rect((i*21+tick/2)%96,39+i*2,4,1,'#f1fffc')
      for(let i=0;i<2;i++) {
        const x = 105-(tick/2+12*i)%120, y=19+i*4+Math.sin(tick/12)
        rect(x,y,1,1,'#88495c')
        for (const dx of [-1,1]) rect(x+dx,y-(tick%10<5?1:0),1,1,'#88495c')
      }
    } else {
      const x = 75+9*Math.sin(tick/17), y = 31+6*Math.cos(tick/9)
      rect(x-1,y,3,2,'#6d4754')
      rect(x,y,1,2,'#ffbe30')
      rect(x-1,y-(tick%4<2?2:1),2,1,'#fff')
      if(tick%42<7) star(20,35,'#fffaf0')
    }
  }
}

// A flexible strip of meadow grows across the full width of the desktop.
export function drawHills(canvas, night) {
  const pixel = canvas.clientWidth < 600 ? 2 : 3
  canvas.width = Math.ceil(canvas.clientWidth / pixel)
  canvas.height = Math.ceil(canvas.clientHeight / pixel)
  const {W,H,bush,rect,flower,ridge,cloud,star}=painter(canvas)
  const random = rng(173)
  const colors = night ? ['#29536a','#37718a','#6095aa'] : ['#479859','#76bb52','#a6d957']
  const valley = x => 1 - Math.abs(2*x/W-1)**1.2
  const roll = x => H*(.57+.33*valley(x)) + Math.sin(x/14)*1.6
  if(night) {
    for(let i=0;i<W/16;i++) star(random(W),random(H),'#f9de99')
  } else {
    for(const x of [W*.07,W*.31,W*.75,W*.95]) cloud(x, H*(.19+.3*valley(x)), '#fff', '#e1edf3')
  }
  ridge(x=>H*(.41+.49*valley(x))+3*Math.cos(x/20)+2*Math.sin(x/14),
    night?'#344577':'#a6dcd4',night?'#47557a':'#c4e9de',2)
  ridge(x=>roll(x)-3+2*Math.cos(x/9),night?'#2b5e7c':'#7fc687',night?'#436980':'#9cd988',2)
  for(let i=0;i<W/5;i++) {
    const x = i*5, r = 5+random(5)
    if (valley(x)<.8) bush(x,roll(x)+random(4),r,colors)
  }
  ridge(roll,night?'#265265':'#9cd55f',night?'#639d9b':'#d1ef7b',2)
  for(let x=0;x<W;x+=2+random(4)) {
    const y=roll(x)+random(6)
    rect(x,y,2,1,colors[1])
    if(random(3)===0) flower(x,y-2,['#fff9e7','#ff9596','#ffe78f'][random(3)], colors[0])
  }
  rect(0,H-2,W,2,night?'#203649':'#e9f6d7')
}
