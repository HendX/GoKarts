import SwiftUI
import RacingCore

struct Settings: View {
    @Bindable var s: Session
    @State private var tuningWheel = false

    var body: some View {
        if tuningWheel { steeringPage } else { controls }
    }

    private var controls: some View {
        VStack(alignment:.leading,spacing:s.source == .usb ? 8 : 23) {
            HStack {
                Text("Driving controls").font(.title2.bold())
                Spacer()
                CopyDiagnosticsButton(session:s)
                Button("Done") { s.settings = false }.keyboardShortcut(.defaultAction)
            }
            Picker("Input",selection:Binding(get:{ s.source },set:{ s.chooseInput($0) })) {
                ForEach(Session.Source.allCases,id:\.self) { input in Text(input.rawValue).tag(input) }
            }.pickerStyle(.segmented).labelsHidden()
            switch s.source {
            case .keyboard:
                Text("Steer with A and D or ← and →. Accelerate with W or ↑. Brake with S or ↓.")
                Text("Tap for light braking. Hold for full pressure on a straight. Pressure eases as you steer and builds again as you straighten.").foregroundStyle(.secondary)
                HStack {
                    Text("Steering response")
                    Slider(value:$s.sensitivity,in:0.55...1.7)
                    Text(String(format:"%.2f×",s.sensitivity)).monospacedDigit()
                }
            case .gamepad:
                StickResponsePicker(s:s)
                Text("Steer with the left stick. Use the right trigger for throttle and the left for brake.")
                Text("LB / RB lean left or right. View changes camera. Hold B to look behind. Menu pauses and resumes. In menus use the D-pad or stick, A to select and B to go back.").foregroundStyle(.secondary)
                Text(s.deviceLabel).foregroundStyle(.secondary)
            case .usb:
                HStack {
                    Text(s.usb.message).foregroundStyle(.secondary)
                    Spacer()
                    Button("Rescan") { s.usb.scan() }
                }
                Text("Centre the wheel and release both pedals. Choose a control, then move that axis. Apex remembers these bindings for the next drive.")
                ForEach(USB.Axis.allCases,id:\.self) { axis in
                    HStack {
                        Button(axis.rawValue) { s.usb.learn(axis) }.frame(width:110)
                        Text(s.usb.label(axis)).lineLimit(1)
                    }
                }
                HStack {
                    if let prompt = s.usb.menuButtons.prompt {
                        Text(prompt).foregroundStyle(Color.acid)
                        Button("Cancel") { s.usb.menuButtons.cancelMapping() }
                    } else {
                        Button("Map menu buttons") { s.usb.menuButtons.startMapping() }.disabled(s.usb.menuDevice == nil)
                        Text("D-pad ↑ changes camera while driving").foregroundStyle(.secondary)
                    }
                }
            case .wheel:
                HStack {
                    Text(s.deviceLabel).foregroundStyle(.secondary)
                    Spacer()
                    Button("Reconnect") { s.chooseInput(.wheel) }
                }
                Text("Uses wheels exposed by macOS Game Controller. For MOZA R3 force feedback, choose USB axes.")
            }
            if s.source == .wheel || s.source == .usb {
                HStack {
                    Button("Steering response…") { tuningWheel = true }
                    Text(String(format:"%.2f× gain · %.0f%% dead zone · %.0f%% curve",s.gain,100*s.wheelDeadZone,100*s.wheelCurve))
                        .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                }
                HStack {
                    Toggle("Progressive brake",isOn:$s.progressiveWheelBrake).toggleStyle(.checkbox)
                        .help("Lighter braking through the first half of the pedal, with full braking at the calibrated endpoint.")
                    Text("Full brake at")
                    Slider(value:Binding(get:{ s.fullBrakeTravel },set:s.setFullBrakeTravel),in:0.1...1,step:0.01)
                        .accessibilityLabel("Pedal travel for full braking")
                    Text("\(Int((100*s.fullBrakeTravel).rounded()))%").monospacedDigit().frame(minWidth:37)
                    Button("Use current pressure") { s.setFullBrakeTravel(s.rawWheelBrake) }
                        .disabled(s.rawWheelBrake < 0.1)
                }.help("Hold your hardest comfortable pedal pressure and choose Use current pressure.")
            }
            if s.source != .keyboard {
                HStack(spacing:24) {
                    Meter(title:"Steering · 50% centre",value:(s.reading.steering+1)/2,color:.ice)
                    Meter(title:"Throttle",value:s.reading.gas,color:.acid)
                    Meter(title:"Brake",value:s.reading.brake,color:.stop)
                }
            }
            if s.source == .usb { feedbackPanel }
            HStack {
                Toggle("Sound effects",isOn:Binding(
                    get:{ s.soundEnabled },set:{ if $0 != s.soundEnabled { s.toggleSound() } }
                )).toggleStyle(.switch)
                if s.soundEnabled {
                    Text(s.soundOutput).lineLimit(1).foregroundStyle(.secondary)
                    Button("Test sound") { s.testSoundOutput() }
                }
            }
            if !s.soundError.isEmpty { Text(s.soundError).foregroundStyle(.orange) }
            if s.source != .usb {
                Divider()
                Text("Space   Play or pause      R   Restart      C   Camera      L   Line").font(.callout.bold())
                Text("In Demo, use ← or → to move one metre. Select a corner by name and use the repeat button to study it at reduced speed.").foregroundStyle(.secondary)
            }
        }.padding(s.source == .usb ? 18 : 28).frame(width:560).preferredColorScheme(.dark).padSurface(s.nav,active:s.settings)
    }

    private var steeringPage: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text("Steering response").font(.title2.bold())
                Spacer()
                Button("Done") { tuningWheel = false }.keyboardShortcut(.defaultAction)
            }
            HStack {
                Text(String(format:"Wheel %+.0f%%   →   Kart steering %+.0f%%",s.rawWheelSteering*100,s.reading.steering*100))
                    .monospacedDigit()
                Spacer()
                Button("Use calm steering") { s.useCalmSteering() }
                    .help("Set gain to 1×, dead zone to 1% and curve to 35%.")
            }
            Divider()
            adjustment("Steering gain",value:$s.gain,range:0.5...6,step:0.05,display:String(format:"%.2f×",s.gain))
            adjustment("Centre dead zone",value:$s.wheelDeadZone,range:0...0.12,step:0.005,display:String(format:"%.1f%%",100*s.wheelDeadZone))
            adjustment("Steering curve",value:$s.wheelCurve,range:0...1,step:0.05,display:String(format:"%.0f%%",100*s.wheelCurve))
            Text("The dead zone ignores movement around centre. A higher curve gives you finer control on straights and progressively more steering as you turn.")
                .font(.callout).foregroundStyle(.secondary)
            if s.source == .usb {
                Divider()
                adjustment("FFB centre weight",value:Binding(get:{ s.usb.feedback.centreWeight },set:{ s.usb.feedback.centreWeight = $0 }),
                           range:0...1,step:0.05,display:String(format:"%.0f%%",100*s.usb.feedback.centreWeight))
                Text("Adds resistance to small rim movements at speed once R3 feedback is enabled. Your force limit still applies.")
                    .font(.callout).foregroundStyle(.secondary)
                adjustment("All-speed FFB",value:Binding(get:{ s.usb.feedback.allSpeedBoost },set:{ s.usb.feedback.allSpeedBoost = $0 }),
                           range:0...1,step:0.05,display:String(format:"+%.0f%%",100*s.usb.feedback.allSpeedBoost))
                adjustment("Low-speed extra",value:Binding(get:{ s.usb.feedback.lowSpeedBoost },set:{ s.usb.feedback.lowSpeedBoost = $0 }),
                           range:SteeringFeedback.lowSpeedBoostRange,step:0.05,display:String(format:"+%.0f%%",100*s.usb.feedback.lowSpeedBoost))
                Text("All-speed FFB adds weight while steering. Low-speed extra adds to it through 36 km/h and fades out by 60 km/h.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }.padding(24).frame(width:560).preferredColorScheme(.dark).padSurface(s.nav,active:s.settings)
    }

    private func adjustment(_ name: String,value: Binding<Float>,range: ClosedRange<Float>,step: Float,display: String) -> some View {
        HStack {
            Text(name).frame(width:125,alignment:.leading)
            Button { value.wrappedValue = max(range.lowerBound,value.wrappedValue-step) } label:{ Image(systemName:"minus") }
                .accessibilityLabel("Decrease "+name)
            Slider(value:value,in:range,step:step).accessibilityLabel(name)
            Button { value.wrappedValue = min(range.upperBound,value.wrappedValue+step) } label:{ Image(systemName:"plus") }
                .accessibilityLabel("Increase "+name)
            Text(display).monospacedDigit().frame(width:50,alignment:.trailing)
        }
    }

    private var feedbackPanel: some View {
        let f = s.usb.feedback
        return VStack(alignment:.leading,spacing:9) {
            HStack {
                Label("R3 force feedback",systemImage:"steeringwheel").font(.headline)
                Text("Experimental").font(.caption).foregroundStyle(.orange)
                Spacer()
                if !s.usb.reportDetails.isEmpty {
                    Button("Copy USB details") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(s.usb.reportDetails+"\n"+f.message,forType:.string)
                    }.controlSize(.small).help("Copy device IDs, HID descriptor and status. Excludes serial number.")
                }
            }
            Text(f.message).font(.callout).foregroundStyle(Color.secondary).fixedSize(horizontal:false,vertical:true)
            switch f.state {
            case .ready:
                Text("Centre the mapped wheel and release both pedals. Secure the base and keep hands clear. The test sends one short 3% pulse. Driving limit: \(Int((f.strength*100).rounded()))%.")
                    .font(.callout).fixedSize(horizontal:false,vertical:true)
                Button("Test pulse") { f.test(atRest:s.usb.atRest) }.disabled(!s.usb.atRest)
            case .testing:
                Button("Stop") { f.disable() }
            case .direction:
                HStack {
                    Button("Left") { f.confirm(right:false,atRest:s.usb.atRest) }.disabled(!s.usb.atRest)
                    Button("Right") { f.confirm(right:true,atRest:s.usb.atRest) }.disabled(!s.usb.atRest)
                    Button("No pull / cancel") { f.disable() }
                    if !s.usb.atRest { Text("Centre wheel to confirm").font(.caption) }
                }
            case .armed:
                HStack {
                    Text("Force limit")
                    Slider(value:Binding(get:{ f.strength },set:{ f.strength = $0 }),in:0.01...SteeringFeedback.limit,step:0.01)
                    Text("\(Int((f.strength*100).rounded()))%").monospacedDigit()
                    Button("Switch off") { f.disable() }
                }
            case .failed: Button("Reset test") { f.disable() }
            case .unavailable:
                Link("R3 Xbox wheel · Switch to PC mode (S1 + S2 for 5 seconds) ↗",
                     destination:URL(string:"https://support.mozaracing.com/en/support/solutions/articles/70000663979-xbox-faq")!)
                    .font(.callout)
            }
            if f.peakOutputPercent > 0 {
                Text("Peak force this connection · \(f.peakOutputPercent)%").font(.caption).monospacedDigit()
            }
        }.padding(13).background(Color.white.opacity(0.055),in:RoundedRectangle(cornerRadius:10))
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
            Text("Lower settings soften small stick movements. Full stick keeps the same maximum steering.")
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
