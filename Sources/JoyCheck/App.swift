import SwiftUI
import simd

@main
struct JoyCheckApp: App {
    @StateObject private var hub = Hub()
    var body: some Scene {
        Window("PadCheck", id: "main") {
            Workspace(hub:hub)
                .frame(minWidth:890,minHeight:650)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps:true)
                }
                .onReceive(NotificationCenter.default.publisher(for:NSApplication.willTerminateNotification)) { _ in hub.shutdown() }
        }.defaultSize(width:1040,height:735)
    }
}

enum Tool: String, CaseIterable, Identifiable {
    case universal = "通用手柄"
    case overview = "设备总览"
    case keys = "手柄与按键", stick = "摇杆检测", motion = "六轴体感", vibration = "HD 震动", nfc = "NFC 感应", health = "检测报告"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .universal: return "gamecontroller"
        case .overview: return "square.grid.2x2.fill"
        case .keys: return "gamecontroller.fill"
        case .stick: return "scope"
        case .motion: return "move.3d"
        case .vibration: return "waveform"
        case .nfc: return "wave.3.right.circle"
        case .health: return "list.clipboard"
        }
    }
    var hint: String {
        switch self {
        case .universal: return "通过 macOS 读取系统手柄，实际功能取决于手柄模式。"
        case .overview: return "查看左右手柄的检测进度。进度表示已收集的结果，不代表通过率。"
        case .keys: return "依次按下实体键。黄色表示正在按压，勾选表示已收到输入。"
        case .stick: return "沿边缘缓慢转一圈，松开后测回中。绿圈为 8% 参考区。"
        case .motion: return "将手柄竖起，按重置后缓慢转动。姿态为相对旋转，长时间可能漂移。"
        case .vibration: return "握住手柄，切换频率比较触感。发送成功后需要你确认实际震感。"
        case .nfc: return "仅右手柄。把 amiibo 或兼容标签贴近右摇杆，保持约 3 秒。"
        case .health: return "仅汇总本次连接的检测结果。标识可被仿制，匹配不能证明原装。"
        }
    }
}

struct Workspace: View {
    @ObservedObject var hub: Hub
    @State private var tool: Tool = .overview
    @State private var steps = [Tool]()
    @State private var selectedID: UUID?
    @State private var leftGrip: LeftGrip = .vertical
    private var activeSession: GamepadSession? {
        hub.sessions.first { $0.id == selectedID } ?? hub.sessions.first
    }
    private var online: Bool { Side.allCases.contains { hub.pad($0).live } }
    private var navigation: Binding<Tool> {
        Binding(get: { tool }, set: { selected in
            if selected != tool { steps = []; tool = selected }
        })
    }
    var body: some View {
        NavigationSplitView {
            List(selection:navigation) {
                Label(Tool.universal.rawValue,systemImage:Tool.universal.symbol).tag(Tool.universal)
                Section("Joy-Con 专属") {
                    ForEach(Tool.allCases.filter { $0 != .universal }) { item in
                        Label(item.rawValue,systemImage:item.symbol).tag(item).padding(.vertical,5)
                    }
                }
            }.listStyle(.sidebar)
            .safeAreaInset(edge:.top) {
                HStack {
                    Image(nsImage: NSApplication.shared.applicationIconImage)
                        .resizable().frame(width:36,height:36).accessibilityHidden(true)
                    Text("PadCheck").font(.title2.bold())
                }.padding(.vertical,16)
            }
            .safeAreaInset(edge:.bottom) {
                VStack(alignment:.leading,spacing:10) {
                    ForEach(Side.allCases) { side in
                        let pad = hub.pad(side)
                        HStack {
                            Circle().fill(pad.live ? side.tint : .gray).frame(width:9,height:9)
                            Text(side.title)
                            Spacer()
                            ChargeIndicator(state: pad, compact: true)
                        }
                    }
                    Divider()
                    Text("系统逻辑手柄 · \(hub.gamepads)").font(.caption).foregroundStyle(.secondary)
                }.padding(16)
            }.navigationSplitViewColumnWidth(min:170,ideal:195,max:225)
        } detail: {
            if tool == .universal {
                UniversalPanel(hub:hub,selectedID:$selectedID,session:activeSession)
            } else {
                joyDetail
            }
        }
        .onChange(of:hub.sessions.map(\.id),initial:true) { old, ids in
            if !ids.contains(where:{ $0 == selectedID }) { selectedID = ids.first }
            if old.isEmpty && !ids.isEmpty && tool == .overview && !Side.allCases.contains(where:{ hub.pad($0).connected }) {
                tool = .universal
            }
        }
        .onChange(of:tool) { _,_ in
            for side in Side.allCases { hub.cancelOutput(side) }
            for session in hub.sessions { session.feedback.stop() }
        }
        .toolbar {
            Button("重置记录",systemImage:"arrow.counterclockwise") {
                if tool == .universal { activeSession?.reset() }
                else { for side in Side.allCases { hub.reset(side) } }
            }.disabled(tool == .universal && activeSession == nil)
            .help(tool == .universal ? "清空所选系统手柄的记录" : "清空两侧 Joy-Con 记录并重置姿态")
        }
    }

    private var joyDetail: some View {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    HStack {
                        Text(tool.rawValue).font(.largeTitle.bold())
                        Spacer()
                        if tool == .overview {
                            Button("开始引导体检", systemImage:"play.fill") {
                                steps = [.keys,.stick,.motion,.vibration]
                                if hub.pad(.right).live { steps.append(.nfc) }
                                tool = .keys
                            }.buttonStyle(.borderedProminent).disabled(!online)
                        } else if tool == .keys {
                            Picker("左手柄",selection:$leftGrip) {
                                ForEach(LeftGrip.allCases,id:\.self) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }.pickerStyle(.segmented).fixedSize()
                                .help("只切换示意图，游戏内按键映射不变")
                        } else if tool == .health {
                            ExportButton(hub:hub).disabled(!online)
                        }
                    }
                    if let index = steps.firstIndex(of:tool) {
                        HStack {
                            Text("引导体检  \(index + 1) / \(steps.count)").bold()
                            Spacer()
                            Button("退出引导") { steps = []; tool = .overview }
                            Button("上一步") { tool = steps[max(0,index-1)] }.disabled(index == 0)
                            Button(index + 1 == steps.count ? "查看报告" : "下一步") {
                                if index + 1 < steps.count { tool = steps[index+1] }
                                else { steps = []; tool = .health }
                            }.buttonStyle(.borderedProminent)
                        }
                        Text("沿用本次连接记录。未测项可跳过，不计为通过。需要重测可点右上角重置记录。")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Text(tool.hint).foregroundStyle(.secondary)
                    if !hub.error.isEmpty { Text(hub.error).foregroundStyle(.orange) }
                    if !Side.allCases.contains(where: { hub.pad($0).connected }) {
                        HStack {
                            Text("请在蓝牙设置连接一代 Joy-Con，按任意键唤醒。")
                            Spacer()
                            Button("蓝牙设置") { NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.BluetoothSettings")!) }
                        }.padding().background(.quaternary, in:RoundedRectangle(cornerRadius:10))
                    }
                    if tool == .nfc { Scanner(hub:hub) }
                    else {
                        HStack(alignment:.top,spacing:16) {
                            ForEach(Side.allCases) { side in
                                PadPanel(hub:hub,side:side,tool:tool,grip:side == .left ? leftGrip : nil)
                            }
                        }
                    }
                }.padding(24).frame(maxWidth:1140,alignment:.leading)
            }.id(tool)
    }
}

struct PadPanel: View {
    @ObservedObject var hub: Hub
    let side: Side
    let tool: Tool
    let grip: LeftGrip?
    @State private var frequency = 160.0
    @State private var intensity = 0.5
    @State private var pattern = Pattern.short
    var state: PadData { hub.pad(side) }
    var body: some View {
        VStack(spacing:15) {
            HStack {
                Text(side.rawValue).font(.headline).frame(width:28,height:28).background(side.tint,in:RoundedRectangle(cornerRadius:8)).foregroundStyle(.black)
                Text(state.name.isEmpty ? side.title : state.name).font(.headline)
                Spacer()
                ChargeIndicator(state: state)
            }
            Divider()
            if state.connected && (!state.live || !state.error.isEmpty) {
                Text(state.error.isEmpty ? "等待标准输入报告 · 可尝试唤醒或重新连接" : state.error).foregroundStyle(.orange)
                Button("重新读取") { hub.retry(side) }.disabled(!hub.ready(side))
            }
            switch tool {
            case .overview: Overview(state:state)
            case .keys: keys
            case .stick: stick
            case .motion: motion
            case .vibration: vibration
            case .health: Results(state:state)
            case .nfc, .universal: EmptyView()
            }
        }
        .padding(18).frame(maxWidth:.infinity)
        .background(.background,in:RoundedRectangle(cornerRadius:18))
        .overlay(RoundedRectangle(cornerRadius:18).stroke(.quaternary))
    }
    var keys: some View {
        VStack(spacing:12) {
            Controller(state:state,grip:grip).frame(height:263).padding(.vertical,16)
            HStack {
                Text("按键响应").font(.headline)
                Spacer()
                Text("\(state.tested.count) / \(side.keys.count)").monospacedDigit()
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:4),spacing:6) {
                ForEach(side.keys,id:\.self) { key in
                    let down = state.live && state.pressed.contains(key)
                    let labels = grip?.labels(for:key)
                    let caption = labels.map { $0.primary + " " + $0.secondary } ?? key
                    Text((state.tested.contains(key) ? "✓ " : "") + caption)
                        .font(.system(size:12,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(down ? Color.black : Color.primary)
                        .frame(maxWidth:.infinity,minHeight:27)
                        .background(down ? Color.yellow : state.tested.contains(key) ? side.tint.opacity(0.3) : Color.secondary.opacity(0.1),in:RoundedRectangle(cornerRadius:6))
                }
            }
        }
    }

    var stick: some View {
        VStack(spacing:15) {
            StickPlot(state:state)
            Text(state.live ? String(format:"X %+.2f   Y %+.2f", state.stick.x,state.stick.y) : "等待输入").font(.headline.monospaced())
            Text(state.hasScale ? "已使用出厂校准" : "使用估计中心，结果仅供参考").foregroundStyle(.secondary)
            LabeledContent("边缘方向", value:state.travel.coverage)
            LabeledContent("最大行程", value:percent(state.travel.maximum))
            LabeledContent("圆度误差", value:percent(state.travel.radialError))
            Button("重测转圈") { hub.clearTravel(side) }.disabled(!state.live)
            Button(state.samplingUntil == nil ? "测回中偏差 · 3 秒" : "采集中，请松手…") { hub.sample(side) }
                .disabled(!state.live || state.samplingUntil != nil).buttonStyle(.borderedProminent)
            CenterRows(state:state)
        }
    }

    var motion: some View {
        VStack(spacing:12) {
            Controller(state:state,rotates:true).padding(.vertical,20)
            let sensor = state.sensors
            Text(state.hasMotion ? "正在接收六轴数据" : "尚未收到有效体感数据").font(.headline)
            if state.hasMotion {
                vectorRow("加速度 g", sensor.acceleration)
                Trace(values:sensor.history.map { $0.accel }, limit:2)
                vectorRow("角速度 °/s", sensor.velocity)
                Trace(values:sensor.history.map { $0.gyro }, limit:360)
                HStack {
                    Text("X").foregroundStyle(.red)
                    Text("Y").foregroundStyle(.green)
                    Text("Z").foregroundStyle(.blue)
                    Text("±2 g  /  ±360 °/s").foregroundStyle(.secondary)
                }.font(.caption)
            } else {
                Button("重新启用传感器") { hub.retry(side) }.disabled(!hub.ready(side))
            }
            Button("姿态归零") { hub.resetPose(side) }.disabled(!state.hasMotion)
        }
    }

    func vectorRow(_ label: String,_ value: Vector) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(String(format:"%+.2f  %+.2f  %+.2f",value.x,value.y,value.z)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
        }.font(.callout)
    }

    var vibration: some View {
        VStack(spacing:22) {
            Image(systemName:"waveform").font(.system(size:52)).foregroundStyle(side.tint).padding(.top)
            Picker("模式",selection:$pattern) {
                ForEach(Pattern.allCases,id:\.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).labelsHidden().disabled(hub.buzzing(side))
            LabeledContent("基准频率",value:"\(Int(frequency)) Hz")
            Slider(value:$frequency,in:90...500,step:10).accessibilityLabel("震动频率")
            LabeledContent("测试强度",value:"\(Int((intensity * 100).rounded()))%")
            Slider(value:$intensity,in:0.2...1,step:0.1).accessibilityLabel("测试强度")
            HStack {
                Button("测试" + pattern.rawValue) { hub.vibrate(side,frequency:frequency,intensity:intensity,pattern:pattern) }
                    .buttonStyle(.borderedProminent).disabled(!hub.ready(side))
                Button("停止") { hub.stop(side) }.disabled(!hub.buzzing(side))
            }
            Text(state.buzzText).font(.headline)
            HStack {
                Button("有震感") { hub.confirm(side,felt:true) }
                Button("无震感") { hub.confirm(side,felt:false) }
            }.disabled(state.buzz != .waiting)
            Text("可分别试 160 和 320 Hz，比较细腻程度。强度已限制在温和范围。")
                .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal:false,vertical:true)
        }.tint(side.tint)
    }

}

struct ChargeIndicator: View {
    let state: PadData
    var compact = false

    var body: some View {
        if state.live, let level = state.battery {
            let low = level <= 25 && !state.charging
            let symbol = state.charging ? "battery.100percent.bolt" : "battery.\(level)percent"
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .foregroundStyle(low ? Color.orange : Color.green)
                if !compact && (low || state.charging) {
                    Text(low ? "低电量" : "充电中")
                }
                Text("\(level)%").monospacedDigit()
            }
            .font(.callout.weight(.medium))
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(state.side.title + (low ? "低电量 " : " ") + state.charge)
            .help(state.charge + " · 手柄每 25% 上报一档")
        } else {
            Text(state.live ? "电量未知" : state.connection).font(.callout).foregroundStyle(.secondary)
        }
    }
}

struct Scanner: View {
    @ObservedObject var hub: Hub
    var body: some View {
        HStack(spacing:42) {
            Controller(state:hub.pad(.right))
                .overlay(Circle().stroke(Color.orange,lineWidth:3).frame(width:72,height:72).offset(y:32))
            VStack(alignment:.leading,spacing:20) {
                Label("右摇杆感应区",systemImage:"wave.3.right").font(.title2.bold())
                let state = hub.pad(.right)
                Text(state.connected ? state.nfc : "请先连接 Joy-Con (R)").font(.headline)
                if !state.error.isEmpty { Text(state.error).foregroundStyle(.orange) }
                Button(hub.scanning() ? "停止扫描" : "开始扫描 · 约 11 秒") {
                    if hub.scanning() { hub.stop(.right) } else { hub.scan() }
                }.buttonStyle(.borderedProminent).disabled(!hub.ready(.right) && !hub.scanning())
                Text("只检测标签响应和类型，扫描后恢复普通输入。超时也可能是固件或通信方式不兼容。")
                    .foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
        }.padding(45).frame(maxWidth:.infinity).background(.background,in:RoundedRectangle(cornerRadius:18))
    }
}
