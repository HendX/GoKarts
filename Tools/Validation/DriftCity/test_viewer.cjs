// Test the generated inline code with a simulated clock and file selection.
// This does not exercise a browser decoder, graphics driver or file picker.
const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path"), vm = require("node:vm");
const html = fs.readFileSync(path.resolve(__dirname, "../../../Validation/Rentals/drift-viewer.html"),"utf8");
const fields = {};
for (const [,id] of html.matchAll(/ id="(\w+)"/g)){
    fields[id] = {options:[], selectedIndex:0, add(v){this.options.push(v)}};
}
for(const [,text] of html.matchAll(/<option[^>]*>([^<]+)<\/option>/g)){
    fields.landmark.options.push({text});
}
const {play,lap,landmark,clock,scrub,traces,cloud,paths,cursor,film,video} = fields;
Object.assign(film,{play:async()=>{},pause:()=>{},videoWidth:1920,videoHeight:1080,duration:485.5});
const env = {
    document:{getElementById:id=>fields[id],addEventListener(){}},
    URL:{createObjectURL:()=>"blob:local",revokeObjectURL(){}},
    Option:class{constructor(text,value){Object.assign(this,{text,value})}},
    requestAnimationFrame:fn=>{env.advance=fn}, cancelAnimationFrame(){},
    performance:{now:()=>0}
};
vm.runInNewContext(html.split("<script>")[1].split("</script>")[0],env);
assert.equal(lap.options.length,7);
assert.equal(clock.value,"00:18.80");
traces.checked=cloud.checked=true;
for(let i=0;i<7;i++){
    lap.selectedIndex=i;
    lap.onchange();
    assert.equal(paths.innerHTML.match(/<polyline/g).length,7);
    assert(paths.innerHTML.includes("<circle"));
    for(let j=0;j<7;j++){
        landmark.selectedIndex=j;
        landmark.onchange();
        assert.equal(landmark.selectedIndex,j);
        assert(!cursor.innerHTML.includes("NaN"));
        if(i===0 && j===5)assert.equal(clock.value,"00:35.20");
    }
    play.onclick();env.advance(60*1000);
    assert.equal(play.textContent,"Play");
    assert.equal(+scrub.value,+scrub.max);
    play.onclick();env.advance(500);
    assert.equal(+scrub.value,.5);
    play.onclick();
}
video.onchange({target:{files:[{size:5}]}});
assert.match(fields.note.textContent,/Different file/);
video.onchange({target:{files:[{size:371686043}]}});
film.onloadedmetadata();
assert.equal(film.hidden,false);
lap.selectedIndex=0;
lap.onchange();
landmark.selectedIndex=5;
landmark.onchange();
assert.equal(film.currentTime,35.2);
lap.selectedIndex=1;
lap.onchange();
assert.equal(film.currentTime,72);
play.onclick();
film.currentTime=73;env.advance(60);
assert.equal(clock.value,"01:13.00");
console.log("Seven laps, six view jumps per lap, overlays, playback, scrub clock and mock video sync passed.");
