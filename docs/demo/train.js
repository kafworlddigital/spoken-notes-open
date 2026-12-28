"use strict";

// Both cameras use the same train position and moving reference frame.
function railway(canvas, overhead, ms) {
  const g = canvas.getContext("2d");
  g.setTransform(canvas.width / 800, 0, 0, canvas.height / 420, 0, 0);
  const t = ms / 1000, distance = t * 74;
  const engine = 592 + Math.sin(t * .34) * 61;
  const scroll = distance + 592 - engine;
  const mod = (x,n) => ((x%n)+n)%n;
  const box = (x,y,w,h,c) => { g.fillStyle=c; g.fillRect(x,y,w,h); };
  function poly(c,...p) {
    g.fillStyle=c;
    g.beginPath();
    for(let i=0;i<p.length;i+=2) g.lineTo(p[i],p[i+1]);
    g.closePath(); g.fill();
  }
  function dot(x,y,r,c) {
    g.beginPath();g.arc(x,y,r,0,2*Math.PI);g.fillStyle=c;g.fill();
  }
  function wash(y,h,...colors) {
    const gradient=g.createLinearGradient(0,y,0,y+h);
    colors.forEach((c,i)=>gradient.addColorStop(i/(colors.length-1),c));
    box(0,y,800,h,gradient);
  }
  let seed=1357;
  function rand(){seed=seed*16807%2147483647;return seed/2147483647;}
  function pine(x,y,h,c,shade) {
    box(x-h*.025,y-h*.35,h*.05,h*.36,shade);
    for(let n=0;n<3;n++) {
      const a=y-h+n*h*.19,b=a+h*.51,r=h*(.145+.046*n);
      poly(c,x,a,x-r,b,x+r,b);
      poly(shade,x,a,x+.02*h,b,x+r,b);
    }
  }
  if(!overhead) {
    wash(0,290,"#497ba5","#e49788","#ffd486","#fff2bf");
    for(let i=0;i<25;i++) {
      const x=mod(rand()*1000-scroll*.055,1000)-150,y=rand()*122+22;
      poly("#ffe9be48",x,y,x+35,y-4,x+70,y-4,x+156,y);
    }
    for(const [r,c] of [[80,"#fff2ba22"],[60,"#fff2ba33"],[42,"#fff6c5"]]) dot(589,97,r,c);
    for(let i=0;i<7;i++) {
      const x=mod(i*155-scroll*.11,1085)-115,y=65+Math.sin(i*14)*38;
      poly("#6775a0",x-190,242,x-51,y+46,x,y,x+87,y+89,x+181,242);
      poly("#a68393",x-190,242,x-51,y+46,x,y,x-18,y+55,x+36,242);
      poly("#ffe2be",x-51,y+46,x,y,x+46,y+47,x+12,y+28,x+5,y+39,x-8,y+24,x-33,y+48,x-28,y+36);
    }
    for(let n=0;n<3;n++) {
      const color=["#545c84","#334e6c","#234454"][n];
      const step=10, shift=scroll*(.17+n*.11);
      const ridge=a=>162+n*39+28*Math.sin(a)+14*Math.cos(a*1.8)+16*Math.sin(a*.35);
      for(let i=-2;i<83;i++) {
        const x=i*step-mod(shift,step);
        const a=(x+shift)/80,y=ridge(a);
        poly(color,x,y,x+step+1,ridge(a+(step+1)/80),x+step+1,420,x,420);
        if(n) pine(x,y+12,25+7*Math.sin(a*121),color,color);
      }
    }
    wash(302,118,"#477a90","#194756");
    for(let i=0;i<65;i++) box(mod(rand()*850-scroll*.8,850)-35,304+rand()*115,rand()*46,2,"#b5e0d838");
    // Viaduct, with illuminated stone edges and deep arch shadows.
    for(let i=0;i<7;i++) {
      const x=mod(i*156-scroll,1092)-160;
      g.strokeStyle="#26343f";g.lineWidth=26;g.beginPath();g.arc(x+78,356,78,Math.PI,Math.PI*2);g.stroke();
      g.strokeStyle="#c27d58";g.lineWidth=8;g.stroke();
      box(x-13,350,26,78,"#273943");box(x-13,350,9,78,"#b37454");
      box(x-19,348,38,9,"#543f41");
    }
    box(0,260,800,23,"#263743");box(0,265,800,6,"#d9925e");
    for(let x=-mod(scroll,14);x<800;x+=14) box(x,258,8,6,"#463036");
    box(0,255,800,4,"#182d3c");
  } else {
    wash(0,420,"#33878b","#4eada1","#216979");
    for(let i=0;i<162;i++){
      const x=mod(rand()*850-scroll+28*Math.sin(t+rand()*10),850)-25;
      const y=mod(rand()*450+t*17,450)-16;
      poly("#e4f8d755",x,y,x+4,y+8,x+1,y+rand()*31);
    }
    for(let b=0;b<3;b++){
      const x=mod(130+b*820-scroll+420,2460)-420;
      for(let j=0;j<3;j++) {
        const w=[315,295,262][j];
        poly(["#98c8ad","#dcb582","#426b55"][j],x-w,0,x+w*.68,0,x+w*.8,105,x+w,270,x+w*.75,420,x-w*.73,420,x-w*.87,268,x-w*.72,110);
      }
      const visible = x>-300 && x<1100;
      for(let i=0;i<160;i++) {
        const y=rand()*460-20,a=x+(rand()-.5)*411+55*Math.sin(y/155-1);
        const r=12+rand()*28;
        const colors=[["#134846","#29715a"],["#1a594b","#589452"],["#ad5636","#efa13b"],["#305e44","#92ab50"]][Math.floor(rand()*4)];
        if(!visible || a < -50 || a > 850) continue;
        dot(a+7,y+12,r,"#16363370");
        for(let layer=0;layer<3;layer++) {
          const s=r*(1-layer*.26);
          for(let k=0;k<10;k++) {
            const u=k*Math.PI/5+layer*.22;
            poly(Math.cos(u+.7)<0?colors[1]:colors[0],a,y,a+s*Math.cos(u),y+s*Math.sin(u),a+s*.69*Math.cos(u+.66),y+s*.69*Math.sin(u+.66));
          }
        }
      }
    }
    box(0,187,800,109,"#0f2f3980");
    box(0,163,800,94,"#333843");box(0,168,800,84,"#a7785c");
    for(let x=-mod(scroll,14);x<800;x+=14) box(x,177,9,66,"#574443");
    for(const y of [166,188,228,250]) {box(0,y,800,4,"#303c46");box(0,y,800,2,"#ddcab2");}
  }

  const dark="#202d3a", orange="#f05a2e", gold="#ffb844", cream="#ffe9b4";
  for(let i=3;i>=0;i--) {
    const x=engine-132*i-118, c=i===0?orange:i===2?"#247372":"#ec9a3c";
    if(overhead) {
      box(x-14,204,23,12,dark);box(x+9,191,120,62,"#101f2d99");
      box(x,181,119,58,dark);box(x+2,182,115,55,c);
      box(x+4,187,110,45,cream);
      box(x+6,190,106,39,i?"#d99660":"#ee663f");
      for(let j=0;j<4;j++) {
        box(x+11+j*23,194,16,31,i?"#bb724e":"#a93724");
        box(x+12+j*23,195,14,28,i?"#ffe3a2":"#fa994a");
      }
      if(!i) {
        box(x+7,182,40,55,dark);box(x+10,185,34,48,"#38525d");
        dot(x+92,209,15,dark);dot(x+92,209,10,"#19232b");
        box(x+115,200,6,19,gold);
      }
    } else {
      box(x-16,235,135,7,dark);
      for(const a of [16,40,79,103]) {
        const angle=distance/12;
        dot(x+a,243,13,dark);dot(x+a,243,9,"#ba482c");dot(x+a,243,4,cream);
        dot(x+a+6*Math.sin(angle),243-6*Math.cos(angle),2,dark);
      }
      box(x,227,119,10,"#b43928");
      if(i) {
        box(x+2,182,115,47,c);box(x+2,187,115,28,cream);
        for(let j=0;j<6;j++) {
          box(x+7+j*18,191,13,18,dark);
          box(x+8+j*18,192,11,12,"#477886");
          box(x+8+j*18,192,4,12,"#91b6b2");
        }
        box(x,175,119,9,dark);box(x+3,174,113,3,"#5e6c71");box(x+2,223,115,4,gold);
      } else {
        box(x+2,168,46,61,orange);box(x,160,52,10,dark);
        box(x+8,175,32,26,cream);box(x+11,178,26,20,"#2e5663");
        box(x+23,178,3,20,cream);box(x+48,191,62,37,orange);
        for(const a of [52,74,99]) box(x+a,191,5,37,"#ad382a");
        box(x+46,193,60,6,gold);box(x+106,188,10,41,dark);
        box(x+86,170,15,21,dark);box(x+82,165,23,8,dark);
        dot(x+118,205,7,gold);dot(x+118,205,4,"#fff7bd");
        poly(orange,x+110,231,x+128,251,x+112,251);
        box(x+4,217,103,4,cream);
      }
    }
  }
  for(let i=0;i<16;i++){
    const age=mod(t*4+i,16);
    dot(engine-26-age*10,(overhead?210:162)+(overhead?Math.sin(age)*5:-age*5),5+age*1.15,
      "rgba(255,247,213,"+(.66-age*.04)+")");
  }
  if(!overhead) for(let i=0;i<30;i++) {
    const x=mod(i*39-scroll*1.26,1170)-100;
    pine(x,465,80+Math.sin(i*57)*36+rand()*88,"#173e41","#0e2e38");
  }
}
