// Apex Kart Lab. Millimetres, +Y towards the nose, +Z upwards.
// Kart parts share the game's axle coordinates. Scenery uses its own placement origin.
/* [Asset library] */
// Choose one piece to export at its in-game origin.
asset = "Overview"; // [Overview,ElectricDrive,RentalEngine,SprintEngine,RT8Guard,BarrierTyre,Extinguisher,ScissorLift]
// Outside radius of the reference barrier tyre (estimate)
tyre_radius = 320; // [290:5:350]
// Width across the reference tyre sidewalls (estimate)
tyre_width = 210; // [180:5:240]

/* [Hidden] */
design_kind = "scene";
alloy = "#B7C1C2";
iron = "#646F76";
black = "#26282A";
seal = "#151B1E";
red = "#C64B38";
brass = "#BA9051";
orange = "#DE742D";
blue = "#397D90";
$fn = 12;

// A cut-corner stamping with a shallow bevel on both faces.
module case_shell(p,size,corner=12,lip=3) {
    w=size.x/2; d=size.y/2; h=size.z/2;
    k=min(corner,min(w,d)*0.7);
    rim=[[-w+k,-d],[w-k,-d],[w,-d+k],[w,d-k],[w-k,d],[-w+k,d],[-w,d-k],[-w,-d+k]];
    translate(p) hull() for(row=[[-h,lip],[-h+lip,0],[h-lip,0],[h,lip]])
        translate([0,0,row.x]) scale([1-row.y/w,1-row.y/d,1])
            linear_extrude(height=0.1) polygon(rim);
}

// Truncated round tube between two mounting points.
module link(a,b,r,end_r=undef,sides=12) {
    d=b-a;
    translate(a) rotate([0,acos(d.z/norm(d)),atan2(d.y,d.x)])
        cylinder(h=norm(d),r1=r,r2=is_undef(end_r)?r:end_r,$fn=sides);
}
module hose(path,r,sides=8) {
    for(i=[0:len(path)-2]) link(path[i],path[i+1],r,sides=sides);
    for(i=[1:len(path)-2]) translate(path[i]) sphere(r=r,$fn=sides);
}
module battery() {
    color(black) case_shell([0,-546,267],[816,278,207],39,12);
    color(seal) case_shell([0,-546,369],[832,286,19],40);
    color(iron) case_shell([0,-546,383],[822,280,23],38);
    // Proud controller lid with ribs and two separate quick-release latches.
    color(black) case_shell([-42,-535,402],[355,170,27],18);
    color(alloy) for(x=[-171:29:90]) case_shell([x,-535,421],[9,144-abs(x+42)*0.22,19],3,1);
    for(s=[-1,1]) {
        color(alloy) case_shell([s*274,-684,343],[46,12,62],6,2);
        color(black) case_shell([s*274,-692,349],[25,9,31],4,1);
        color(seal) link([s*322,-416,321],[s*322,-394,332],24,end_r=17);
        color(orange) hose([[s*322,-395,332],[s*349,-363,351],[s*369,-318,344],[s*372,-189,265]],11);
    }
    color(black) case_shell([0,-687,331],[268,11,34],9);
    color("#71CBD0") for(i=[-3:3]) translate([i*31,-695,331]) cube([23,5,10],center=true);
}
module rental_engine() {
    // Recoil starter faces the right pod, with an enamel fan shroud and a top tank.
    color(iron) case_shell([350,-350,254],[210,220,142],28,9);
    color(red) {
        link([308,-356,310],[439,-356,310],97,end_r=89,sides=20);
        case_shell([355,-380,345],[153,147,122],25,10);
    }
    color(black) link([438,-356,310],[450,-356,310],70,end_r=62,sides=20);
    color(iron) link([450,-356,310],[455,-356,310],30,end_r=25);
    color(iron) for(i=[0:7]) translate([451,-356,310]) rotate([i*45,0,0])
        translate([0,45,0]) cube([4,17,5],center=true);
    color("#D7D5C7") case_shell([350,-334,431],[203,190,78],28,8);
    color(black) {
        link([403,-303,470],[403,-303,483],29,sides=12);
        case_shell([352,-156,314],[140,115,121],20,8);
    }
    color(alloy) link([351,-258,293],[351,-202,304],26);
    // Slotted hot-side cover and an outboard-facing exhaust tip.
    color(iron) case_shell([347,-492,353],[180,100,106],14,7);
    color(alloy) case_shell([347,-493,406],[181,101,9],12,2);
    color(black) for(x=[293:23:401]) case_shell([x,-493,412],[9,66,3],3,0.7);
    color(iron) link([349,-534,347],[328,-609,334],22,end_r=21);
    color(seal) link([328,-608,334],[327,-612,334],16);
}
module sprint_engine() {
    color(iron) case_shell([349,-353,251],[180,211,143],25,9);
    // Air-cooled barrel tipped aft, individual fins and plug boot.
    translate([355,-348,292]) rotate([17,3,0]) {
        color(black) cylinder(r=54,h=145,$fn=12);
        color(alloy) for(i=[0:6]) translate([0,0,12+i*16])
            cylinder(r1=75+i*2,r2=75+i*2-2,h=7,$fn=14);
        color(blue) translate([0,0,123]) cylinder(r1=86,r2=70,h=27,$fn=14);
        color("#D7D5C7") translate([0,0,150]) cylinder(r=12,h=24);
        color(black) hose([[0,0,171],[-20,0,183],[-56,8,174],[-76,33,112]],8);
    }
    color(alloy) link([350,-301,296],[354,-213,316],28);
    color(black) {
        case_shell([354,-158,325],[158,137,98],30,12);
        for(x=[322,386]) link([x,-127,355],[x,-107,398],17);
    }
    // Header, diffuser cones, welded belly, convergent cone and stinger.
    color("#896B50") hose([[361,-399,346],[389,-482,342],[350,-568,338],[282,-606,332]],24);
    translate([0,-606,332]) rotate([0,90,0]) {
        color("#70594A") rotate_extrude($fn=18)
            polygon([[0,-402],[20,-402],[22,-312],[41,-258],[67,-133],[77,-68],
                     [77,23],[65,105],[44,201],[25,283],[0,283]]);
        color("#9B8270") for(p=[[-132,67],[-68,77],[23,77],[105,65],[201,44]])
            translate([0,0,p.x]) cylinder(h=4,r=p.y+1.5,$fn=18);
        color(black) translate([0,0,-411]) cylinder(h=11,r=16);
    }
}
module seat_guard() {
    for(s=[-1,1]) {
        color(black) {
            hose([[s*295,-368,247],[s*264,-477,931],[s*233,-501,1038],
                  [s*196,-514,1091],[s*141,-517,1110],[0,-517,1110]],26,10);
            link([s*288,-715,248],[s*245,-494,1007],21,sides=10);
        }
        color(iron) {
            case_shell([s*295,-370,244],[81,84,22],10);
            link([s*288,-715,244],[s*286,-701,291],26,sides=10);
        }
    }
    color(iron) link([-217,-516,1015],[217,-516,1015],17,sides=10);
    color(black) case_shell([0,-516,1027],[292,64,99],27,12);
}
module barrier_tyre(radius=tyre_radius,width=tyre_width) {
    // One continuous hollow carcass. The slender raised rings catch side light.
    color(black) scale([radius,radius,width/2])
        rotate_extrude($fn=20) polygon([
            [0.53,-0.88],[0.62,-0.99],[0.84,-1],[0.95,-0.82],
            [1,-0.57],[1,0.57],[0.95,0.83],[0.85,0.99],
            [0.77,1],[0.74,0.96],[0.70,1],[0.60,0.99],[0.53,0.86]]);
}
module extinguisher() {
    // Origin at the base, label and hose facing -Y.
    color(red) rotate_extrude($fn=20) polygon([[0,0],[83,0],[96,15],[101,36],
        [101,484],[95,514],[80,541],[52,558],[21,563],[0,563]]);
    color(black) cylinder(r=98,h=25,$fn=20);
    color(brass) link([0,0,561],[0,0,601],18);
    color(iron) {
        link([0,0,595],[86,0,616],8,end_r=10);
        link([0,0,588],[80,0,587],8);
        link([-11,-2,582],[-22,-28,600],13);
    }
    color("#E8E3CF") link([-22,-28,600],[-25,-34,604],12);
    color(black) hose([[-16,0,587],[-69,-6,582],[-112,-11,543],[-115,-14,340],[-109,-31,272]],8);
    color(black) link([-109,-31,285],[-105,-42,224],11,end_r=16);
    color("#E8E3CF") translate([0,0,309]) rotate([0,0,-124])
        rotate_extrude(angle=68,$fn=24) translate([100,0]) square([2,131]);
}
// The parked service lift at the P1 infield. Axles run across the chassis.
module lift_arm(x,y1,z1,y2,z2) {
    hull() for(p=[[y1,z1],[y2,z2]])
        link([x-13,p.x,p.y],[x+13,p.x,p.y],37,sides=10);
}
module scissor_lift() {
    color(black) case_shell([0,0,331],[1220,2380,220],90,24);
    color(red) case_shell([0,0,592],[1290,2500,364],84,22);
    for(s=[-1,1]) {
        for(y=[-905,905]) {
            color(black) link([s*560,y,240],[s*746,y,240],240,end_r=226,sides=18);
            color(iron) link([s*744,y,240],[s*751,y,240],119,end_r=91);
        }
        color(iron) case_shell([s*644,0,602],[8,1070,223],3);
        color(black) for(y=[-342:95:323]) translate([s*649,y,613]) cube([5,52,15],center=true);
        color(iron) {
            lift_arm(s*445,-1030,780,1030,1400);
            lift_arm(s*482,1030,780,-1030,1400);
        }
        color(brass) link([s*435,0,1090],[s*507,0,1090],34);
    }
    color(black) link([0,-891,793],[0,283,1165],50);
    color(alloy) link([0,279,1164],[0,777,1321],27);
    color(red) case_shell([0,0,1425],[1360,2860,126],40,10);
    color(iron) case_shell([0,0,1492],[1290,2776,17],25,4);
    for(s=[-1,1]) {
        color(red) {
            for(y=[-1330,0,1330]) link([s*625,y,1493],[s*625,y,2378],24,sides=8);
            for(z=[1910,2378]) link([s*625,-1330,z],[s*625,1330,z],24,sides=8);
            translate([s*630,0,1562]) cube([26,2665,140],center=true);
            for(z=[1920,2378]) link([-625,s*1330,z],[625,s*1330,z],23,sides=8);
        }
    }
    color(red) link([625,965,1904],[625,965,2378],22,sides=8);
    color(iron) link([625,965,2175],[555,965,2175],17,sides=8);
    color(black) case_shell([517,965,2175],[187,270,97],20,7);
    color(iron) link([508,922,2220],[510,919,2278],12,sides=8);
    color(black) translate([510,919,2278]) sphere(r=23,$fn=10);
}
if(asset=="ElectricDrive") battery();
else if(asset=="RentalEngine") rental_engine();
else if(asset=="SprintEngine") sprint_engine();
else if(asset=="RT8Guard") seat_guard();
else if(asset=="BarrierTyre") barrier_tyre();
else if(asset=="Extinguisher") extinguisher();
else if(asset=="ScissorLift") scissor_lift();
else {
    translate([-910,1090,-163.5]) battery();
    translate([-540,920,-183]) rental_engine();
    translate([620,1000,-179.5]) sprint_engine();
    translate([-840,30,-233]) seat_guard();
    translate([0,-430,tyre_width/2]) barrier_tyre();
    translate([690,-400,0]) extinguisher();
    // Miniature in the selector overview. The individual export is full size.
    translate([1630,460,0]) scale(0.39) scissor_lift();
}
