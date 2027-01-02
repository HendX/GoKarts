'use strict'
const $ = id => document.getElementById(id)
const profiles = {
  mac: ['Mac · HD','1920 × 1080 · offscreen'],
  small: ['Mac · window','1000 × 700 · offscreen'],
  phone: ['iPhone layout','844 × 390 · host preview'],
  tablet: ['iPad layout','1194 × 834 · host preview'],
  tele: ['Apple TV layout','1920 × 1080 · host preview'],
  port: ['Windows renderer','960 × 540 · Mac adapter']
}
const pairs = [
 ['Custom · switch group','small','custom','small','rules'],
 ["Underglow · night","small","pre177radarnight","small","radarnight"],
 ["Underglow · indoor","small","pre177radarday","small","radarday"],
 ["Traffic · closing bearings","small","pre177move","small","radarmove50"],
 ["Traffic · rear crossing","small","radarmove0","small","radarmove240"],
 ["Grid · compact fit","phone","beforetinygrid","phone","tinygrid"],
 ["Grid · phone","phone","pre177pitcount","phone","pitcount"],
 ["Grid · TV","tele","pre177pitcount","tele","pitcount"],
 ["Grid · portable","port","pre177pitcount","port","pitcount"],
 ["Pack · before and after","small","pre176pack","small","radarpack"],
 ["Same bearing · nearest only","small","pre176train","small","radartrain"],
 ["Qualifying · counting returns","small","pitcount","port","pitcount"],
 ["Qualifying · handheld and TV","phone","pitcount","tele","pitcount"],
 ["Time Trial · S3 clearance", "small", "pre175pause", "small", "pause"],
 ["Alongside · before and after", "small", "pre175radarside", "small", "radarside"],
 ["Right rear · before and after", "small", "pre175radarquarter", "small", "radarquarter"],
 ["Behind · before and after", "small", "pre175radarfollowing", "small", "radarfollowing"],
 ["Indoor · Ice · before and after", "small", "pre175radarday", "small", "radarday"],
 ["Night · Ice · before and after", "small", "pre175radarnight", "small", "radarnight"],
 ["Look back · nearest rival", "small", "radarstraight", "small", "radartargeted"],
 ["Bearings · alongside to behind", "small", "radarside", "small", "radarfollowing"],
 ["Port Elliot · traffic clears", "small", "porthold", "small", "portmerge"],
 ["Port Elliot · exit and entry", "small", "portmerge", "small", "portreturn"],
 ["Nuriootpa · traffic clears", "small", "gridhold", "small", "gridmerge"],
 ["Nuriootpa · exit and entry", "small", "gridmerge", "small", "gridreturn"],
 ["Monarto A · traffic clears", "small", "monartohold", "small", "monartomerge"],
 ["Monarto A · exit and entry", "small", "monartomerge", "small", "monartoreturn"],

 ['Qualifying · return or penalty','small','pitreturned','small','missed'],
 ['Pit release · before and after','port','pre174releasehold','port','releasehold'],
 ['Pit lane · hold and depart','port','releasehold','port','pitdeparture'],
 ['Pit return · flag to approach','port','inlap','port','pitapproach'],
 ['Intro · pass to title','phone','pass','phone','title'],
 ['Intro · input unlock','small','settling','small','title'],
 ['Trial · pause before and after','small','pre173pause','small','pause'],
 ['Trial · lap data','phone','pause','mac','pause'],
 ['Trial · no laps yet','tele','emptytrial','tele','pause'],
 ['Trial · portable timing','port','pre173pause','port','pause'],
 ['Qualifying · duration','small','rules','port','qualclock'],
 ['Qualifying · hold to flag','port','releasehold','port','qualflag'],
 ['Helmet · visor added','port','pre172helmetpaint','port','helmetpaint'],
 ['Visor · camera','port','pre172helmet','port','visor'],
 ['Visor · two profiles','phone','visor','port','visor'],
 ['Wheel marker','phone','binding','port','binding'],
 ['Plate colours','phone','plate','port','plate'],
 ['Length · touch to pad','phone','race','phone','handoff'],
 ['Length · small and large','phone','tinyhandoff','tablet','handoff'],
 ['TV preview · rules','tele','focusfirstrule','tele','focusrulesreturn'],
 ['TV preview · pause','tele','pause','tele','focuspause'],
 ['Compact · row height','phone','pre171garage','phone','garage'],
 ['Compact · focus','phone','pre171helmet','phone','helmet'],
 ['568 · wrap up','phone','tinyfirst','phone','tinylast'],
 ['568 · Done','phone','tinydone','phone','tinyreturned'],
 ['Kart · groups','port','pre171kart','port','kart'],
 ['Helmet · groups','port','pre171helmetpaint','port','helmetpaint'],
 ['Wrap · shared order','phone','wrap','port','wrap'],
 ['Graphics · shared order','phone','helmet','port','helmet'],
 ['Suit · shared order','phone','suit','port','suit'],
 ['Done · portable','port','editordone','port','editorreturned'],
 ['Custom · same grid','port','pre170event','port','customsetup'],
 ['Final · same rules','port','pre170rules','port','customrules'],
 ['Cup · portable','port','pre170event','port','event'],
 ['Cup · Mac and portable','mac','event','port','event'],
 ['Event · tablet','tablet','pre170event','tablet','event'],
 ['Rules · TV and portable','tele','rules','port','rules'],
 ['Sector shading','mac','tracks','mac','elevation'],
 ['Race settings','port','rules','port','rulesreturn'],
 ['Double points','port','customsetup','port','customrules'],
 ['Preview · Infield','port','pre169layout','port','layout'],
 ['Circuit · cancel','port','editpreview','port','editcancel'],
 ['Setup · portable','port','pre169timed','port','timed'],
 ['Length · touch','phone','pre169timed','phone','timed'],
 ['Length · TV','tele','pre169timed','tele','timed'],
 ['Event · TV','tele','pre169event','tele','event'],
 ['Event · portable','port','pre169event','port','event'],
 ['4K · scale','tele','oldbounds','tele','newbounds'],
 ['568 pt · spacing','phone','oldbounds','phone','newbounds'],
 ['Portable · layouts','port','oldbounds','port','layout'],
 ['Portable · return','port','filtered','port','returned'],
 ['Infield · focus','tele','filterfocus','port','filterfocus'],
 ['Browser · TV','tele','beforetracks','tele','tracks'],
 ['Browser · phone','phone','beforetracks','phone','tracks'],
 ['Layout · Mac','mac','beforelayout','mac','layout'],
 ['Infield · controller','tele','layout','port','layout'],
 ['Layout · top edge','phone','layout','phone','filterfocus'],
 ['NSW → return','tele','filtered','tele','returned'],
 ['Title · touch','phone','beforetitle','phone','title'],
 ['Loading · TV','tele','beforeloading','tele','loading'],
 ['Recovery · phone','phone','beforefailure','phone','failure'],
 ['Map arrival','tablet','emptyload','tablet','loading'],
 ['Long message','phone','longerror','tele','longerror'],
 ['Event pending → order','tele','classifying','tele','heat'],
 ["Setup · Apple TV", "tele", "pre165race", "tele", "race"],
 ["Setup · Phone", "phone", "pre165race", "phone", "race"],
 ["Setup · Desktop", "mac", "pre165race", "mac", "race"],
 ["Setup · Portable", "port", "pre165race", "port", "race"],
 ["Timed · TV and phone", "tele", "timed", "phone", "timed"],
 ["Seat · Side profile", "mac", "seatoldside", "mac", "seatnewside"],
 ["Seat · Front quarter", "mac", "fleetnewfront", "mac", "seatnewfront"],
 ["Seat · Seat supports", "mac", "fleetnewrear", "mac", "seatnewrear"],
 ["Fleet · Front quarter", "mac", "fleetoldfront", "mac", "fleetnewfront"],
 ["Fleet · Overhead", "mac", "fleetoldtop", "mac", "fleetnewtop"],
 ["Fleet · Rear housing", "mac", "fleetoldrear", "mac", "fleetnewrear"],
 ["Fleet · Cockpit", "mac", "fleetolddriver", "mac", "fleetnewdriver"],
 ["Fleet · Reef wrap", "mac", "fleetoldequipped", "mac", "fleetnewequipped"],
 ['Hindmarsh · 161 → 162','mac','oldfork','mac','fork'],
 ['Hindmarsh · T6 → T7','mac','six','mac','seven'],
 ['Kart paint · Mac and portable','mac','kart','port','kart'],
 ['Helmet stripe','tablet','stripe','port','stripe'],
 ['Glove camera','mac','gloves','port','gloves'],
 ['Garage · 160 → 161','port','wasgarage','port','garage'],
 ['Discard · 160 → 161','port','wasdiscard','port','discard'],
 ['Phone results · 160 → 161','phone','wasclassified','phone','classified'],
 ['First lap · Mac and TV','mac','lap','tele','lap'],
 ['Phone · last lap → first','phone','classified','phone','lap'],
 ['Phone finish · 159 → 160','phone','prevclassified','phone','wasclassified'],
 ['Event actions · 159 → 160','tele','prevheat','tele','heat'],
 ['Standings · 159 → 160','port','prevpoints','port','points'],
 ['Race setup after finish','port','classified','port','returnsetup'],
 ['Garage · 159 → 160','port','prevgarage','port','wasgarage'],
 ['Discard focus','phone','discard','port','discard'],
 ['Final actions','mac','final','port','standings'],
 ['Mac settings · before → after','mac','oldsettings','mac','settings'],
 ['Phone settings · before → after','phone','oldsettings','phone','settings'],
 ['Mac controls · before → after','mac','oldcontrols','mac','controls'],
 ['Tablet results · before → after','tablet','oldresults','tablet','results'],
 ['TV heat · before → after','tele','oldheat','tele','heat'],
 ['Portable heat · before → after','port','oldheat','port','heat'],
 ['Settings · Mac and portable','mac','settings','port','settings'],
 ['Steering options','phone','controls','port','controls'],
 ['Provisional → classified','port','results','port','classified'],
 ['Garage → Customise','mac','garage','mac','helmet'],
 ['Race setup → Settings','mac','trial','mac','settings'],
 ['Settings → Controls','mac','settings','mac','controls'],
 ['Pause before → after','port','prior','port','racepause'],
 ['Pause order','mac','racepause','port','racepause'],
 ['Quick Race on phone','mac','race','phone','race'],
 ['Circuit cards','tablet','tracks','port','tracks'],
 ['Results on TV','mac','results','tele','results'],
 ['Heat points','mac','heat','port','points'],
 ['Tablet scale','phone','final','tablet','final'],
 ['Garage depth','mac','garage','port','garage'],
 ['Number editing','mac','number','port','number'],
 ['Handheld HUD','phone','racehud','tele','racehud']
]
const notes = {
 pre165race:'Prior host captures. The mobile map was still loading. Compare controls and spacing independently of the preview.',
 editpreview:'Changing the circuit from Quick Race setup. The scene follows Port Melbourne while Hindmarsh remains saved.',
 editcancel:'Back restores Hindmarsh and returns focus to Circuit. Compare with the fresh Start focus on Quick Race setup.',
 'Focus preview':'Requested highlights projected in the Mac host. Native tvOS focus transitions and remote buttons are unverified.',
 handoff:'Host setup actions. Touch + takes three laps to four. Controller Right changes Length to five without moving to Start.',
 tinyhandoff:'568 × 320 host. Controller focus stays on Length after a touch adjustment.',
 visor:'The portable preview turns to face the visor. Apple uses a closer camera. Different outfits are deliberate.',
 pre170event:'Earlier setup. The portable example used a custom eight-kart race. Compare Cup across profiles for the same field and distance.',
 rulesreturn:'Edit toggles the rows in place. Start stays available.',
 customrules:'Wins scoring and double points on the final. Check both the points summary and the final row.',
 pre169layout:'Before the fix the map changed to Infield while the background still showed the previous track.',
 timed:'Five minutes at Hindmarsh. Check the finish rule on all six profiles.',
 race:'Compare the venue heading, format, length, skill, grid and Start. TV and mobile use a preloaded map in this projection.',
 oldfork:'161 · The outside barrier turns across the approach before pit entry.',
 fork:'162 · Continue ahead for the pits or follow the left bend onto the grid. Same camera and lap station as 161.',
 six:'Six metres before the model apex. The right sets up the left. Local width remains unmeasured.',
 seven:'Five metres before the model apex. Follow the left island into turn eight. The illustration suggests more room here.',
 'Build 160':'Prior classification, Garage and discard states. Compare with the current views.',
 lap:'Apple reviews lap one with invalid sectors one and three. The best clean lap remains lap three. Portable shows an independent timed run.',
 'Build 159':'Earlier build. Compare the post-race actions, retry path and explicit Garage exit.',
 classified:'Race again, Race setup and Main Menu use the same order. Compare lap three with lap one using the review shortcut.',
 returnsetup:'Race setup keeps Hindmarsh and the one-minute timed format after a completed Quick Race.',
 discard:'Keep editing has initial focus. Back preserves the draft. Equip and exit saves it. Discard changes restores the equipped kit.',
 points:'Start the next heat, retry the original grid or leave. Retry does not add the previous finish to your starting score.',

 Start:'Compare the wordmark, title position, action order and where the primary action sits. Showroom backgrounds are omitted on the mobile host. Layouts and selected venues can vary.',
 Garage:'Apple keeps the same angled list from Garage into Customise. The portable editor groups eleven colour regions and three kit style choices by category. The 568 × 320 stops are compact Mac host windows with controller hints. It lacks the Apple equipment library and locked paint catalogue. Apple size studies use the Mac preview renderer, including its input hints.',
 Settings:'Settings and Controls use the same masthead as Garage. Compare device bindings and input options. Portable uses the shared categories and omits Assists until those features work.',
 'Build 158':'Earlier host reference. Compare the title, action order, table width and position of the selected driver.',
 'Quick Race':'Look for the same position, venue and status hierarchy. Mobile puts actions on the left. Compare the timer, invalid sectors and best clean lap across sizes.',
 'Race Event':'Compare structure and actions. Mobile and TV now show both order and points. Portable shows your points and next grid slot alongside the finish, with the complete standings one step away.',
 pause:'Settings now follows Resume on both paths. The Windows adapter returns focus to Settings on Back. Compare the prior capture to see the restart risk.',
 prior:'The old Windows menu put Restart second, where Apple players expected Settings.',
 oldbounds:'Previous foreground at 568 × 320 and 3840 × 2160. Portable shows its previous layout selector.',
 newbounds:'Compact phone and logical UHD with the new foreground. Compare the gap after Select and the size of the card rail.',
 filterfocus:'Up at the first row stays on the layout. Infield stays checked.',
 filtered:'Down returns to the card rail, keeping Infield and all venues.',
 returned:'After setup, check for card focus, NSW and Infield. Apple reducer replay and portable scripted input.',
 tracks:'Hindmarsh. Apple Time Trial and portable Quick Race. The card rail and map are shared design anchors. Check selected card and map contrast. Phone omits the rail caption at this size.',
 hud:'Compare the lap and timing anchors. Touch needs clearance for pedals and steering. Grey is an isolated overlay. The Mac scene is a static preview and the portable scene is a rendered race.',
 unlocks:'Isolated content of the Apple Unlocks scroll area, flattened to show all milestones and Restore. No live product or purchase was supplied. The surrounding Garage is excluded.',
 title:'Continue works with the existing tap, click, remote, keyboard and controller entry points. Check input handoff on hardware.',
 'Earlier session':'Build 165 tour archive. The old mobile host could not render the native spinner.',
 loading:'Fixed map, reduced motion. Compare with the empty frame to check that Cancel stays put.',
 emptyload:'The map is pending. The right column stays reserved.',
 classifying:'Staged Heat 2. The classification has no exit action until the results arrive.',
 failure:'Staged interruption. Main Menu is the only action.',
 longerror:'Staged checkpoint failure. Check line breaks and access to Main Menu.',
 layout:'Layout choices are embedded in the browser. Moore Park Infield. Mac shows card focus, touch and TV show layout focus, portable shows the same options in Quick Race.',
 picker:'Direct Mac page fixture. Reachability from a shipping session was not verified.',
 ghosts:'Retired in 180. No consumer entry point.',
 tuning:'Retired in 180. No consumer entry point.',
 results:'Provisional Quick Race. Apple layouts use a scripted three-lap result. Check table hierarchy, actions and the prominence of the provisional label.',
 final:'Compare final race and overall results separately. Open Final standings to see the additional Windows step.'
}
notes.racepause = notes.pause
notes.pause = 'Elizabeth South, two completed laps. Apple layout projections use the Mac drive trace. The portable capture has one Hindmarsh lap and session times only.'
notes['Pit lanes'] = 'Mac software review. An opponent is staged upstream, then beyond the exit. Return shows the separate approach test. These outdoor circuits are development fixtures.'
notes['Cockpit and chase'] = 'Hindmarsh software view. Fixed rival positions, isolated warnings and a chase comparison with Ice underglow.'
notes.pitcount = 'Live count in scripted Mac and portable sessions. Phone, tablet and TV stage three returns and a no-time entry. The grid is provisional until classification.'
notes['Pack traffic'] = 'Fixed cockpit. Follow the fourth kart across the rear. The distant marker fades as the bearings converge.'
notes.releasehold = 'Hindmarsh qualifying queue. Releases are staggered by 1.5 seconds.'
notes.pitreturned = notes.missed = 'Mac EventTable at 1000 × 700. Same scripted lap, different return. Compare grid position against qualifying rank.'
notes.pass = notes.settling = 'Early confirm ignored. Wait for the settled title.'
notes.qualflag = 'The five-minute clock has expired. Finish the current lap.'
for (const key of ['trial','timed','race','event','rules']) {
  notes[key] = 'Phone, tablet and TV setup images predate build 180. ' + (notes[key] || '')
}
notes.emptytrial = 'Hindmarsh with no saved or completed laps. No coaching or empty record rows.'
notes.racehud = notes.hud
const row = id => screens.find(s => s[1] === id)
const path = (profile,id) => 'shots/'+profile+'-'+id+'.jpg'
const available = profile => screens.filter(s => s[3].includes(profile))
const selectors = ['left','right','jump','other']
function option(el,label,value) { el.add(new Option(label,value)) }
function button(parent,label,fn) {
  const b = document.createElement('button')
  b.textContent = label
  b.onclick = fn
  parent.append(b)
  return b
}
for (const [id,[name]] of Object.entries(profiles)) {
  option($('left'),name,id)
  option($('right'),name,id)
}
option($('right'),'Single view','none')
for (const [,id,name] of screens) {
  option($('jump'),name,id)
  option($('other'),name,id)
}
let grid = false
function openPair(a,k,b,l) {
  grid = false
  $('left').value = a
  $('right').value = b
  $('jump').value = k
  $('other').value = l
  $('sync').checked = k === l
  draw()
}
function go(id) {
  $('jump').value = id
  grid = false
  draw()
}
function step(dir) {
  const list = available($('left').value)
  const i = list.findIndex(s => s[1] === $('jump').value)
  go(list[(i + dir + list.length) % list.length][1])
}
function panel(p,id) {
  const [name,source] = profiles[p]
  const [,key,title,has] = row(id)
  const fig = document.createElement('figure')
  const caption = document.createElement('figcaption')
  const stress = key === 'oldbounds' || key === 'newbounds'
  const info = stress && p === 'tele' ? '3840 × 2160 · logical host preview' :
    stress && p === 'phone' ? '568 × 320 · logical host preview' :
    (key.startsWith('fleet') || key.startsWith('seat')) ? (key.endsWith('top') ? '550 × 790' : '900 × 510')+' · software preview' :
    ['oldfork','fork','six','seven'].includes(key) ? '960 × 540 · software preview' : key === 'unlocks' ? 'Shared component only' :
    ['mix','cockpit'].includes(key) && p === 'mac' ? '1280 × 720 · offscreen' : source
  caption.innerHTML = '<strong>'+name+' / '+title+'</strong><small>'+info+'</small>'
  fig.append(caption)
  if (has.includes(p)) {
    const link = document.createElement('a')
    link.href = path(p,key)
    link.target = '_blank'
    const img = new Image()
    img.src = link.href
    img.alt = name+' / '+title
    link.append(img)
    fig.append(link)
  } else {
    fig.append('No capture for this view. Available in ')
    for (const alt of has) button(fig,profiles[alt][0],()=>openPair(alt,id,'none',id))
  }
  $('panels').append(fig)
}
function draw() {
  const [a,b,k] = selectors.map(id=>$(id).value)
  const [group,,title] = row(k)
  const single = b === 'none'
  if ($('sync').checked) $('other').value = k
  const l = $('other').value
  $('other').hidden = single || grid || $('sync').checked
  $('lock').style.display = single || grid ? 'none' : ''
  $('right').hidden = grid
  $('browse').setAttribute('aria-pressed',grid)
  $('compare').setAttribute('aria-pressed',!grid)
  const list = available(a)
  const i = list.indexOf(row(k))
  $('title').textContent = grid ? profiles[a][0] : title
  $('count').textContent = (grid ? '' : (i < 0 ? '—' : i+1)+' / ')+list.length
  $('guide').textContent = grid ? 'Choose a capture to compare. All views were generated on Mac.' : '← → Step through the first view. Clear Same screen to compare different pages. Click a frame to enlarge.'
  $('panels').replaceChildren()
  $('panels').className = single ? 'single' : ''
  if (!grid) {
    panel(a,k)
    if (!single) panel(b,l)
  }
  $('note').textContent = grid ? 'Host captures only. See coverage below for runtime gaps.' :
    [...new Set((single ? [k] : [k,l]).map(id=>notes[id] || notes[row(id)[0]]))].join(' ')
  $('groups').replaceChildren()
  $('strip').replaceChildren()
  $('index').replaceChildren()
  for (const section of new Set(list.map(r=>r[0]))) {
    const first = list.find(r=>r[0] === section)
    button($('groups'),section,()=>go(first[1])).setAttribute('aria-pressed',!grid && group === section)
  }
  for (const [section,id,label] of list) {
    if (!grid && section !== group) continue
    const btn = button($(grid?'index':'strip'),label,()=>go(id))
    const img = new Image()
    img.loading = 'lazy'
    img.src = path(a,id)
    img.alt = ''
    btn.prepend(img)
    if (k === id) btn.className = 'active'
  }
  const selected = $('strip').querySelector('.active')
  if (selected) $('strip').scrollLeft = selected.offsetLeft - $('strip').clientWidth/2
  const hash = [a,k,b,l,grid?'grid':$('sync').checked?'match':'free'].join('/')
  if (location.hash !== '#'+hash) location.replace('#'+hash)
}
$('prev').onclick = ()=>step(-1)
$('next').onclick = ()=>step(1)
$('compare').onclick = ()=>{ grid=false; draw() }
$('browse').onclick = ()=>{ grid=true; draw() }
for (const id of [...selectors,'sync']) $(id).onchange = ()=> {
  if (id === 'jump') grid = false
  draw()
}
for (const [label,...args] of pairs) button($('pairs'),label,()=>openPair(...args))
document.addEventListener('keydown',e=>{
  if (e.target.tagName === 'SELECT' || e.metaKey || e.altKey || e.ctrlKey) return
  if (['ArrowLeft','ArrowRight'].includes(e.key)) {
    e.preventDefault()
    step(e.key === 'ArrowLeft' ? -1 : 1)
  }
})
$('coverage').textContent = Object.entries(profiles).map(([id,[name]])=>name+' · '+available(id).length).join('   /   ')
const [a,k,b,l,mode] = location.hash.slice(1).split('/')
if (Object.hasOwn(profiles,a) && (Object.hasOwn(profiles,b) || b === 'none') && row(k) && row(l)) {
  openPair(a,k,b,l)
  grid = mode === 'grid'
  $('sync').checked = mode === 'match'
  draw()
} else openPair('small','pre177radarnight','small','radarnight')

// Use the same manifest as the viewer and PDF. A missing image is never a pass.
const header = document.createElement('tr')
for (const label of ['Screen', ...Object.values(profiles).map(p=>p[0])]) {
  const th = document.createElement('th')
  th.textContent = label
  header.append(th)
}
$('columns').append(header)
for (const [group,key,label,has] of screens) {
  const tr = document.createElement('tr')
  const th = document.createElement('th')
  th.textContent = group+' / '+label
  tr.append(th)
  for (const p of Object.keys(profiles)) {
    const td = document.createElement('td')
    if (!has.includes(p)) td.textContent = '—'
    else {
      const peer = has.find(other=>other!==p) || 'none'
      const a = document.createElement('a')
      a.href = '#'+[p,key,peer,key,'match'].join('/')
      a.textContent = p==='port' ? 'Adapter' : p==='mac'||p==='small' ? 'Mac preview' : 'Projection'
      a.setAttribute('aria-label',label+' / '+profiles[p][0]+' / '+a.textContent)
      a.onclick = event=>{
        event.preventDefault()
        $('evidence').open = false
        openPair(p,key,peer,key)
        $('jump').focus()
      }
      td.append(a)
    }
    tr.append(td)
  }
  $('rows').append(tr)
}
