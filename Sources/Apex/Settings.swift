import SwiftUI
import RacingCore

struct Settings: View {
    @Bindable var s: Session

    var body: some View {
        rig.id(s.tuningWheel)
    }

    @ViewBuilder private var otherBindings: some View {
        let pad = s.source == .gamepad
        VStack(alignment:.leading,spacing:14) {
            section("01",pad ? "Controller" : "Keyboard")
            if pad {
                Label(s.deviceLabel.isEmpty ? "Waiting for a gamepad" : s.deviceLabel,systemImage:"gamecontroller")
                    .lineLimit(1).foregroundStyle(Color.muted)
                StickResponsePicker(s:s)
                section("02","Live input")
                LiveAxis(name:"Left stick",value:s.reading.steering,signed:true)
                LiveAxis(name:"Steer target",value:s.stickResponse.demand(s.reading.steering),signed:true,colour:.acid)
                LiveAxis(name:"Throttle",value:s.reading.gas,colour:.acid)
                LiveAxis(name:"Brake",value:s.reading.brake,colour:.stop)
            } else {
                adjustment("Steer response",value:$s.sensitivity,range:0.55...1.7,step:0.05,
                           display:String(format:"%.2f×",s.sensitivity))
                Text("Higher response builds steering lock faster. Release the keys to unwind the steering.")
                section("02","Braking")
                Text("Tap for light braking. Hold for full pressure on a straight. Pressure eases as you steer and builds again as you straighten.")
                section("03","Demo")
                Text("Use ← or → to move one metre. Select a corner and use repeat to study it at reduced speed.")
            }
        }.frame(width:430)
        VStack(alignment:.leading,spacing:10) {
            section(pad ? "03" : "04","On track")
            let keys = pad ? [("Steer","Left stick"),("Throttle","RT"),("Brake","LT"),("Lean","LB   /   RB"),
                              ("Look behind","Hold B"),("Change camera","View"),("Pause or resume","Menu")] :
                             [("Steer","A   D    /    ←   →"),("Throttle","W   /   ↑"),("Brake","S   /   ↓"),
                              ("Lean","Q   /   E"),("Change camera","C"),("Racing line","L"),("Restart","R"),("Play or pause","Space")]
            ForEach(keys.indices,id:\.self) { i in
                HStack {
                    Text(keys[i].0)
                    Spacer()
                    Text(keys[i].1).fontWeight(.bold).foregroundStyle(Color.acid)
                }.padding(.horizontal,14).frame(height:36).background(Color.dim)
            }
            if pad {
                Text("Use the D-pad here. Move the stick to compare raw travel with the target after the centre dead zone and response curve.")
                    .foregroundStyle(Color.muted)
            }
        }.frame(maxWidth:.infinity)
    }

    @ViewBuilder private var soundControls: some View {
            HStack {
                Button { s.toggleSound() } label: {
                    MenuOption(label:"Sound effects",selected:s.soundEnabled)
                }
                if s.soundEnabled {
                    Text(s.soundError.isEmpty ? s.soundOutput : s.soundError).frame(maxWidth:158).lineLimit(1).foregroundStyle(s.soundError.isEmpty ? Color.muted : .orange).help(s.soundError.isEmpty ? s.soundOutput : s.soundError)
                    Button("Test sound") { s.testSoundOutput() }
                }
            }

    }

    private func section(_ n: String, _ label: String) -> some View {
        HStack(spacing:9) {
            Text(n).foregroundStyle(Color.acid).monospacedDigit()
            Text(label.uppercased()).tracking(1.1).fixedSize()
            Rectangle().fill(.white.opacity(0.14)).frame(height:1)
        }.font(.system(size:13,weight:.bold)).frame(height:23)
    }

    private func rigButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            HStack {
                Image(systemName:symbol)
                Text(title)
                Spacer()
                Image(systemName:"chevron.right").font(.caption)
            }.font(.system(size:15,weight:.semibold)).padding(.horizontal,12)
                .frame(height:41).background(Color.dim)
        }
    }

    private var rig: some View {
        let nav = s.nav
        let tuning = s.tuningWheel
        let accept = nav.showPadHints ? (nav.wheelHints ? "Select" : "A") : "Return"
        let back = nav.showPadHints ? (nav.wheelHints ? "Back" : "B") : "Esc"
        return VStack(alignment:.leading,spacing:14) {
            HStack(spacing:17) {
                GridMark()
                Rectangle().fill(Color.dim).frame(width:1,height:28)
                Text(tuning ? "Steering response" : "Driving controls").font(.system(size:25,weight:.bold))
                Spacer()
                CopyDiagnosticsButton(session:s)
                Button { s.backFromControls() } label: {
                    Label(tuning ? "Controls" : "Done",systemImage:tuning ? "chevron.left" : "checkmark")
                        .font(.system(size:14,weight:.bold)).padding(.horizontal,13)
                        .frame(height:35).background(Color.dim)
                }.padPreferred(!tuning)
            }
            if !tuning {
                HStack(spacing:6) {
                    ForEach(Session.Source.allCases,id:\.self) { input in
                        Button { s.chooseInput(input) } label: {
                            MenuOption(label:input.rawValue,selected:s.source == input,expand:true)
                        }
                    }
                }
            }
            HStack(alignment:.top,spacing:24) {
                if tuning { steeringPage }
                else if s.source == .usb || s.source == .wheel { wheelBindings }
                else { otherBindings }
            }.frame(maxHeight:.infinity,alignment:.top)
            Divider()
            HStack(spacing:18) {
                if nav.editing != nil {
                    Text("← →   Adjust").foregroundStyle(Color.acid)
                    Text(accept+"   Done")
                    Text(back+"   Leave adjustment")
                } else {
                    Text(nav.showPadHints ? "D-pad   Move" : "Arrows   Move")
                    Text(accept+(nav.focusedAdjustment != nil ? "   Adjust" : "   Confirm"))
                    Text(back+"   Return")
                }
                Spacer()
                if !tuning { soundControls }
            }.font(.system(size:14,weight:.semibold)).frame(height:31)
        }
        .font(.system(size:14,weight:.medium))
        .padding(.horizontal,25).padding(.vertical,19)
        .frame(width:962,height:638)
        .preferredColorScheme(.dark).padSurface(nav,active:s.settings)
    }

    @ViewBuilder private var wheelBindings: some View {
        VStack(alignment:.leading,spacing:10) {
            section("01","Input mapping")
            if s.source == .usb {
                HStack {
                    Text(s.usb.message.isEmpty ? "No mapped USB device" : s.usb.message).foregroundStyle(Color.muted).lineLimit(2)
                    Spacer()
                    Button("Rescan") { s.usb.scan() }
                }
                Text("Centre the wheel and release the pedals. Select an axis and move it to save the binding.").foregroundStyle(Color.muted)
                ForEach(USB.Axis.allCases,id:\.self) { axis in
                    Button { s.usb.learn(axis) } label: {
                        HStack {
                            Text(axis.rawValue).bold().frame(width:98,alignment:.leading)
                            Text(s.usb.label(axis)).lineLimit(1).foregroundStyle(s.usb.learning == axis ? Color.acid : Color.muted)
                            Spacer()
                            Image(systemName:"chevron.right")
                        }.padding(.horizontal,11).frame(height:36).background(Color.dim)
                    }
                }
                HStack {
                    if let prompt = s.usb.menuButtons.prompt {
                        Text(prompt).foregroundStyle(Color.acid)
                        Button("Cancel") { s.usb.menuButtons.cancelMapping() }
                    } else {
                        Button("Map menu buttons") { s.usb.menuButtons.startMapping() }.disabled(s.usb.menuDevice == nil)
                        Spacer()
                        Text("D-pad ↑   Camera").foregroundStyle(Color.muted)
                    }
                }.frame(height:23)
            } else {
                Text(s.deviceLabel)
                Button("Reconnect") { s.chooseInput(.wheel) }
                Text("Use USB axes for MOZA R3 force feedback.").foregroundStyle(Color.muted)
            }
            section("02","Live input")
            VStack(spacing:0) {
                LiveAxis(name:"Steering",value:s.reading.steering,signed:true)
                LiveAxis(name:"Throttle",value:s.reading.gas,colour:.acid)
                LiveAxis(name:"Brake",value:s.reading.brake,colour:.stop)
            }
            rigButton("Steering response",symbol:"steeringwheel") { s.tuningWheel = true }
        }.frame(width:430)
        VStack(alignment:.leading,spacing:10) {
            section("03","Brake pedal")
            adjustment("Full brake at",value:Binding(get:{ s.fullBrakeTravel },set:s.setFullBrakeTravel),
                       range:0.1...1,step:0.01,display:String(format:"%.0f%%",100*s.fullBrakeTravel))
            HStack {
                Button { s.progressiveWheelBrake.toggle() } label: { MenuOption(label:"Progressive",selected:s.progressiveWheelBrake) }
                Spacer()
                Text(String(format:"Raw %.0f%%",100*s.rawWheelBrake)).monospacedDigit()
                Button("Use pressure") { s.setFullBrakeTravel(s.rawWheelBrake) }.disabled(s.rawWheelBrake < 0.1)
            }
            Text("Hold your hardest comfortable pressure and choose Use pressure. Progressive gives finer control under light braking.").foregroundStyle(Color.muted)
            if s.source == .usb {
                section("04","MOZA R3   /   Experimental")
                feedbackPanel
            }
        }.frame(maxWidth:.infinity)
    }

    @ViewBuilder private var steeringPage: some View {
        let range = s.wheelRange
        let response = s.wheelResponse
        let lock = range*response.lockFraction
        VStack(alignment:.leading,spacing:9) {
            section("01","Rotation")
            adjustment("Wheel range",value:$s.wheelRange,range:180...2160,step:30,display:String(format:"%.0f°",range),preferred:true)
            let travel = Binding<Float>(get:{ min(s.wheelRange,s.wheelRange*s.wheelResponse.lockFraction) },
                                        set:{ s.gain = s.wheelResponse.gainForLock(fraction:$0/s.wheelRange) })
            adjustment("Kart lock",value:travel,range:(response.minimumFraction*range)...range,
                       step:5,display:s.gain < 1 ? "Partial" : String(format:"%.0f°",lock))
            Text("Match the range set on the base. Kart lock is the total rim travel for full steering. Changing it updates gain.").foregroundStyle(Color.muted)
            HStack {
                Button("Set lock from wheel") { s.captureKartLock() }
                    .disabled(!s.canCaptureKartLock)
                Spacer()
                Text(String(format:"Rim %+.1f°",s.rawWheelSteering*range/2)).monospacedDigit()
            }.frame(height:25)
            Text("Turn to your preferred maximum in either direction and hold it while selecting Set lock.").foregroundStyle(Color.muted)
            section("02","Precision")
            adjustment("Steering gain",value:$s.gain,range:0.5...6,step:0.05,display:String(format:"%.2f×",s.gain))
            adjustment("Centre dead zone",value:$s.wheelDeadZone,range:0...0.12,step:0.005,display:String(format:"%.1f%%",100*s.wheelDeadZone))
            adjustment("Steering curve",value:$s.wheelCurve,range:0...1,step:0.05,display:String(format:"%.0f%%",100*s.wheelCurve))
            Button("Use calm steering") { s.useCalmSteering() }
        }.frame(width:430)
        VStack(alignment:.leading,spacing:9) {
            SteeringPlot(session:s)
            Text("Orange marks unused travel. The dashed line shows linear response. More curve softens small corrections.").foregroundStyle(Color.muted)
            if s.source == .usb {
                let f = s.usb.feedback
                section("03","Force feedback")
                HStack {
                    ForEach([WheelFeedback.Profile.column,.classic],id:\.self) { mode in
                        Button { f.selectProfile(mode) } label: { MenuOption(label:mode.rawValue,selected:f.profile == mode) }
                    }
                    Spacer()
                    Text(f.state == .armed ? String(format:"Limit %.0f%%",100*f.strength) : "Output off")
                        .monospacedDigit().foregroundStyle(f.state == .armed ? Color.white : .orange)
                }
                if f.profile == .column {
                    adjustment("Column gain",value:Binding(get:{f.columnGain},set:{f.columnGain=$0}),
                               range:0.25...2,step:0.05,display:String(format:"%.2f×",f.columnGain))
                    Text("Start at 1.00×. Gain scales steering torque within your force limit.").foregroundStyle(Color.muted)
                    Button("Reset column gain") { f.columnGain = 1 }
                } else {
                    adjustment("Centre weight",value:Binding(get:{f.centreWeight},set:{f.centreWeight=$0}),
                               range:0...1,step:0.05,display:String(format:"%.0f%%",100*f.centreWeight))
                    adjustment("All-speed FFB",value:Binding(get:{f.allSpeedBoost},set:{f.allSpeedBoost=$0}),
                               range:0...1,step:0.05,display:String(format:"+%.0f%%",100*f.allSpeedBoost))
                    adjustment("Low-speed extra",value:Binding(get:{f.lowSpeedBoost},set:{f.lowSpeedBoost=$0}),
                               range:SteeringFeedback.lowSpeedBoostRange,step:0.05,display:String(format:"+%.0f%%",100*f.lowSpeedBoost))
                    Text("Extra weight fades from 36 to 60 km/h.").foregroundStyle(Color.muted)
                }
                if let review = f.outputReview {
                    ForceUseStrip(review:review)
                } else {
                    Text(feedbackHint(f.state)).foregroundStyle(Color.muted)
                        .fixedSize(horizontal:false,vertical:true)
                }
            }
        }.frame(maxWidth:.infinity)
    }

    private func feedbackHint(_ state: WheelFeedback.State) -> String {
        switch state {
        case .unavailable: return "Connect the R3 and map steering in Controls."
        case .ready: return "Test direction in Controls to enable feedback."
        case .testing, .direction: return "Finish the direction test in Controls."
        case .failed: return "Check the wheel connection and reset the test in Controls."
        case .armed: return "Drive a few turns to measure output at these settings."
        }
    }

    private func adjustment(_ name: String,value: Binding<Float>,range: ClosedRange<Float>,step: Float,display: String,preferred: Bool = false) -> some View {
        RigAdjustment(nav:s.nav,name:name,value:value,range:range,step:step,display:display,preferred:preferred)
    }

    private var feedbackPanel: some View {
        let f = s.usb.feedback
        return VStack(alignment:.leading,spacing:9) {
            Text(f.message).foregroundStyle(Color.white).fixedSize(horizontal:false,vertical:true)
            switch f.state {
            case .ready:
                Text("Centre the mapped wheel and release both pedals. Secure the base and keep hands clear. The test sends one short 3% pulse. Driving limit: \(Int((f.strength*100).rounded()))%.")
                    .font(.callout).fixedSize(horizontal:false,vertical:true)
                Button { f.test(atRest:s.usb.atRest) } label: {
                    MenuOption(label:"Test pulse",selected:false,expand:true)
                }.disabled(!s.usb.atRest)
            case .testing:
                Button { f.disable() } label: {
                    MenuOption(label:"Stop",selected:false,expand:true)
                }
            case .direction:
                if !s.usb.atRest { Text("Centre the wheel and release both pedals to confirm.").foregroundStyle(Color.acid) }
                HStack(spacing:6) {
                    Button { f.confirm(right:false,atRest:s.usb.atRest) } label: {
                        MenuOption(label:"← Left",selected:false,expand:true)
                    }.disabled(!s.usb.atRest)
                    Button { f.confirm(right:true,atRest:s.usb.atRest) } label: {
                        MenuOption(label:"Right →",selected:false,expand:true)
                    }.disabled(!s.usb.atRest)
                    Button { f.disable() } label: { MenuOption(label:"No pull / cancel",selected:false) }
                }
            case .armed:
                adjustment("Force limit",value:Binding(get:{f.strength},set:{f.strength=$0}),
                           range:0.01...SteeringFeedback.limit,step:0.01,display:String(format:"%.0f%%",100*f.strength))
                HStack(spacing:6) {
                    ForEach([WheelFeedback.Profile.column,.classic],id:\.self) { mode in
                        Button { f.selectProfile(mode) } label: {
                            MenuOption(label:mode.rawValue,selected:f.profile == mode,expand:true)
                        }.accessibilityAddTraits(f.profile == mode ? .isSelected : [])
                    }
                    Button { f.disable() } label: { MenuOption(label:"Switch off",selected:false) }
                }
                if let sample = f.outputUsage {
                    Text(sample).font(.callout).monospacedDigit().foregroundStyle(Color.muted)
                }
            case .failed: Button("Reset test") { f.disable() }
            case .unavailable:
                Link("R3 Xbox wheel · Switch to PC mode (S1 + S2 for 5 seconds) ↗",
                     destination:URL(string:"https://support.mozaracing.com/en/support/solutions/articles/70000663979-xbox-faq")!)
                    .font(.callout)
            }
            if !s.usb.reportDetails.isEmpty {
                Button("Copy USB details") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(s.usb.reportDetails+"\n"+f.message,forType:.string)
                }.help("Copy device IDs, HID descriptor and status. Excludes serial number.")
            }
        }.padding(13).frame(maxWidth:.infinity,alignment:.leading).background(Color.white.opacity(0.055))
    }
}

struct StickResponsePicker: View {
    let s: Session
    var body: some View {
        VStack(alignment:.leading,spacing:7) {
            Text("Gamepad steering").font(.headline)
            HStack(spacing:6) {
                ForEach(StickResponse.allCases,id:\.self) { response in
                    let selected = response == s.stickResponse
                    Button { s.stickResponse = response } label: {
                        MenuOption(label:response.rawValue,selected:selected,expand:true)
                    }.accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Text(s.stickResponse == .circuit
                 ? "Low sensitivity at centre, more turn midway and finer control near full lock."
                 : "Choose Circuit for finer corrections near full lock. All settings keep maximum steering.")
                .font(.caption).foregroundStyle(Color.muted)
            HStack {
                Text("Driving rumble")
                Spacer()
                ForEach(RumbleStrength.allCases,id:\.self) { strength in
                    Button { s.rumbleStrength = strength } label: {
                        MenuOption(label:strength.rawValue,selected:strength == s.rumbleStrength)
                    }.accessibilityAddTraits(strength == s.rumbleStrength ? .isSelected : [])
                }
            }
        }.padding(12).background(Color.panel,in:RoundedRectangle(cornerRadius:9))
    }
}


struct MenuOption: View {
    let label: String
    let selected: Bool
    var expand = false
    var body: some View {
        HStack(spacing:5) {
            if selected { Image(systemName:"checkmark").font(.caption2.bold()) }
            Text(label)
        }.font(.callout.weight(.semibold)).lineLimit(1).padding(.horizontal,9)
            .frame(maxWidth:expand ? .infinity : nil,minHeight:32)
            .foregroundStyle(selected ? Color.acid : Color.white)
            .background(Color.dim,in:RoundedRectangle(cornerRadius:6))
    }
}

/// Percentages describe nonzero USB commands, not measured motor torque.
struct ForceUseStrip: View {
    let review: FeedbackTiming.Review
    var body: some View {
        HStack(spacing:12) {
            Text("USB / limit").foregroundStyle(Color.muted)
            GeometryReader { proxy in
                ZStack(alignment:.leading) {
                    Rectangle().fill(Color.dim)
                    Rectangle().fill(Color.acid.opacity(0.4)).frame(width:proxy.size.width*CGFloat(review.high)/100)
                    Rectangle().fill(Color.acid).frame(width:proxy.size.width*CGFloat(review.typical)/100)
                }
            }.frame(height:7)
            Text("Median \(review.typical)%   P95 \(review.high)%").monospacedDigit()
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("USB force relative to limit. Median \(review.typical) percent. 95th percentile \(review.high) percent.")
        .help("From \(review.count) nonzero host writes at these settings. \(review.nearLimit)% reached at least 95% of the limit. Motor torque is not measured.")
    }
}
