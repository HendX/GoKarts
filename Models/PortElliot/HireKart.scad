// Rigid bodywork for the Port Elliot Pits hire kart, in millimetres.
// From the period pit-lane and track photos, fitted to the game's existing axles.
// +Y is the nose. Apex supplies the seat, driver, wheels, pedals and petrol engine.

/* [Bodywork] */
// Width across the moulded front bumper (estimate)
bumper_w = 1340; // [1300:10:1380]
// Height of the protective hoop behind the seat (estimate)
hoop_h = 752; // [690:2:810]
// Width of the red column cover at its shoulder (estimate)
cover_w = 235; // [200:5:255]
// Typeface on the fleet's rear sticker
label_font = "Arial:style=Bold";

/* [Hidden] */
design_kind = "scene";
black = "#26282A";
yellow = "#D5A32D";
red = "#CC5545";
silver = "#B7C1C2";
ivory = "#E9E6D2";
$fn = 10;

function unit3(v) = v/norm(v);

// ---- Formed panels ----
// Consecutive closed sections have the same vertex count. Clockwise faces face out in OpenSCAD.
module skin(rows) {
    n = len(rows[0]);
    m = len(rows);
    polyhedron(points=[for(row=rows) each row], faces=concat(
        [[for(k=[0:n-1]) k]],
        [for(j=[0:m-2],k=[0:n-1]) each
            let(a=j*n+k,b=j*n+(k+1)%n)
            [[a,a+n,b+n],[a,b+n,b]]],
        [[for(k=[n-1:-1:0]) (m-1)*n+k]]),convexity=8);
}

// A radiused rectangular moulding. The same section follows the nose and side pods.
function profile() = [[-0.79,-1],[0.77,-1],[0.95,-0.82],[1,-0.50],
                      [1,0.57],[0.92,0.85],[0.73,1],[-0.70,1],
                      [-0.91,0.85],[-1,0.55],[-1,-0.58],[-0.94,-0.84]];

// Each station is [x,y,z, half-depth, half-height]. X increases along the bumper.
module front_bumper(w=bumper_w) {
    half = [[0,863,163,67,77],[0.44,859,163,67,76],[0.70,848,166,67,74],
            [0.83,818,173,62,73],[0.91,780,181,53,72],[0.96,736,191,43,65],
            [0.99,706,200,29,52],[1,695,204,16,34]];
    stations = [for(i=[len(half)-1:-1:1]) let(p=half[i]) [-p[0],p[1],p[2],p[3],p[4]]];
    // Central nose bows forward. Both tips sweep back around the front slicks.
    skin([for(p=concat(stations,half))
        [for(v=profile()) [p[0]*w/2,p[1]+v[0]*p[3],p[2]+v[1]*p[4]]]]);
}

module side_pod() {
    // The rear rises toward the guard. The nose drops away before the front wheel.
    sections = [[-403,534,211,62,74],[-378,535,216,95,102],[-305,536,219,109,110],
                [-125,535,218,112,110],[160,533,210,112,104],[278,531,202,107,100],
                [333,522,193,97,88],[357,511,184,78,67]];
    skin([for(p=sections) [for(i=[len(profile())-1:-1:0]) let(v=profile()[i])
        [p[1]+v[0]*p[3],p[0],p[2]+v[1]*p[4]]]]);
}

module column_cover(w=cover_w) {
    sections = [[267,519,0.62,19],[278,522,0.86,22],[303,514,1,26],
                [355,476,0.95,25],[490,365,0.80,20],[648,235,0.55,16],[697,192,0.43,13]];
    skin([for(p=sections) [for(i=[len(profile())-1:-1:0]) let(v=profile()[i])
        [v[0]*w*p[2]/2,p[0]+v[1]*p[3]*0.60,p[1]+v[1]*p[3]]]]);
}

module rear_board(h=hoop_h) {
    // Black high-backed panel inside the polished hoop, with a pale name strip.
    sections = [[320,-392,210],[365,-434,248],[h-112,-512,260],
                [h-49,-530,250],[h-34,-533,212]];
    skin([for(p=sections) [for(v=profile()) [v[0]*p[2],p[1]+v[1]*18,p[0]]]]);
}

// ---- Tubular guards and chassis ----
module rail(path,r,guide=[0,1,0],sides=8) {
    rings = [for(i=[0:len(path)-1])
        let(t=unit3(path[min(i+1,len(path)-1)]-path[max(i-1,0)]),
            a=unit3(cross(guide,t)),b=cross(t,a))
        [for(k=[0:sides-1]) path[i]+r*(a*cos(360*k/sides)+b*sin(360*k/sides))]];
    skin(rings);
}

module rear_guard(h=hoop_h) {
    hoop = [[325,-382,158],[322,-442,365],[304,-505,h-131],[295,-535,h-66],
            [285,-545,h-32],[268,-551,h-13],[245,-554,h-3],[216,-555,h]];
    rail(concat(hoop,[for(i=[len(hoop)-1:-1:0]) let(p=hoop[i]) [-p[0],p[1],p[2]]]),14);
    for(z=[124,315])
        rail([[-574,-698,z],[-572,-810,z],[-558,-851,z],[-529,-875,z],[-488,-883,z],
              [488,-883,z],[529,-875,z],[558,-851,z],[572,-810,z],[574,-698,z]],15,[0,0,1]);
    for(x=[-474,-301,-124,124,301,474])
        rail([[x,-882,125],[x,-882,314]],10);
    for(side=[-1,1])
        rail([[side*573,-703,124],[side*573,-703,314]],14);
    // The rear board bolts to a crossbar between the two legs of the hoop.
    rail([[-315,-470,h-267],[315,-470,h-267]],12,[0,0,1]);
}

module underframe() {
    for(s=[-1,1]) {
        rail([[s*310,-735,157],[s*356,-575,127],[s*365,305,119],
              [s*311,526,130],[s*334,827,146]],21,[0,0,1]);
        rail([[s*300,-320,118],[s*489,-288,145]],16,[0,0,1]);
        rail([[s*331,227,123],[s*494,229,141]],16,[0,0,1]);
        rail([[s*92,305,485],[s*149,535,146]],11,[1,0,0]);
        rail([[s*310,-726,155],[s*301,-879,124]],16,[0,0,1]);
        rail([[s*354,-390,126],[s*325,-382,166]],17,[0,1,0]);
    }
    rail([[-321,531,132],[321,531,132]],17,[0,0,1]);
    rail([[-339,805,145],[339,805,145]],18,[0,0,1]);
}

// ---- Fleet livery ----
module name_strip(h=hoop_h,font=label_font) {
    translate([0,-538,h-89]) rotate([16,0,0]) {
        color(ivory) cube([336,3,43],center=true);
        color(black) translate([0,-1.3,0]) rotate([90,0,0])
            linear_extrude(height=0.8)
                text("PORT ELLIOT PITS",size=23,font=font,halign="center",valign="center");
    }
}
module hire_body() {
    color(yellow) { front_bumper(); underframe(); }
    color(black) {
        for(s=[-1,1]) scale([s,1,1]) side_pod();
        rear_board();
        translate([0,-5,92]) cube([747,1250,24],center=true);
    }
    color(red) column_cover();
    color(silver) rear_guard();
    name_strip();
}

hire_body();
echo(bumper_width_mm=bumper_w, rear_hoop_height_mm=hoop_h);
