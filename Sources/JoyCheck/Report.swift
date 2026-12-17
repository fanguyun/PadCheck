import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct Results: View {
    let state: PadData
    var body: some View {
        VStack(alignment:.leading,spacing:11) {
            if state.connected {
                Text(state.identity).font(.headline)
                LabeledContent("连接",value:state.transport + " · " + state.connection)
                LabeledContent("厂商 / 产品",value:String(format:"057E / %04X",state.side.product))
                LabeledContent("固件自报",value:state.firmware.isEmpty ? "未读到" : state.firmware)
                LabeledContent("摇杆校准",value:state.hasScale ? "已读取" : "估计值，仅供参考")
                if state.hasScale {
                    LabeledContent("中心 X / Y",value:String(format:"%.0f / %.0f",state.scale.center.x,state.scale.center.y))
                }
                LabeledContent("传感器校准",value:state.sensors.calibrated ? "已读取" : "未读到")
                Divider()
                LabeledContent("按键响应",value:"\(state.tested.count) / \(state.side.keys.count)")
                LabeledContent("转圈方向",value:state.travel.coverage)
                LabeledContent("圆度误差",value:percent(state.travel.radialError))
                LabeledContent("最大行程",value:percent(state.travel.maximum))
                CenterRows(state:state)
                Divider()
                LabeledContent("六轴",value:state.motionText)
                LabeledContent("震动（手动确认）",value:state.buzzText)
                if state.side == .right { LabeledContent("NFC",value:state.nfc) }
                if !state.error.isEmpty { Text(state.error).foregroundStyle(.orange) }
            } else { Text("未连接，无本次记录").foregroundStyle(.secondary) }
        }.monospacedDigit().frame(maxWidth:.infinity,alignment:.leading)
    }
}

private struct ReportImage: View {
    let pads: [PadData]
    let date: Date
    var body: some View {
        VStack(alignment:.leading,spacing:20) {
            HStack {
                Text("PadCheck  /  Joy-Con 检测报告").font(.largeTitle.bold())
                Spacer()
                Text(date.formatted()).foregroundStyle(.secondary)
            }
            HStack(alignment:.top,spacing:16) {
                ForEach(pads,id:\.side) { pad in
                    VStack(alignment:.leading,spacing:14) {
                        HStack {
                            Circle().fill(pad.side.tint).frame(width:14,height:14)
                            Text(pad.side.title).font(.title2.bold())
                            Spacer()
                            Text(pad.live ? pad.charge : pad.connection)
                        }
                        Results(state:pad)
                    }.padding(20).background(Color.white,in:RoundedRectangle(cornerRadius:16))
                }
            }
            Text("仅反映本次连接。设备标识与校准可被仿制，不能证明原装。未测项不等于故障。")
                .foregroundStyle(.secondary)
        }.padding(30).frame(width:900).fixedSize(horizontal:false,vertical:true)
            .background(Color(white:0.95)).environment(\.colorScheme,.light)
    }
}

struct ExportButton: View {
    @ObservedObject var hub: Hub
    var session: GamepadSession? = nil
    @State private var error = ""

    var body: some View {
        Button("导出 PNG",systemImage:"square.and.arrow.up") { save() }
            .buttonStyle(.borderedProminent)
            .alert("报告未保存",isPresented:Binding(get:{ !error.isEmpty },set:{ if !$0 { error = "" } })) {
                Button("知道了") { error = "" }
            } message: { Text(error) }
    }

    @MainActor private func save() {
        if let session {
            render(GamepadReport(session:session,date:Date()))
        } else {
            render(ReportImage(pads:Side.allCases.map { hub.pad($0) },date:Date()))
        }
    }

    @MainActor private func render<Content: View>(_ snapshot: Content) {
        let renderer = ImageRenderer(content:snapshot)
        renderer.scale = 2
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else {
            error = "图片生成失败，请重试。"
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = session == nil ? "PadCheck-JoyCon.png" : "PadCheck-通用手柄.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try png.write(to:url,options:.atomic) }
        catch { self.error = error.localizedDescription }
    }
}
