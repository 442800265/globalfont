//
//  FontToolView.swift
//  全局字体更换 · 清爽版界面
//  内核：lara-f2 v1.0.29 原版 laramgr（稳定激活链，不改动）
//  iOS 27：只跑 run + vfsinit，不跑 sbxescape，覆盖走 VFS。
//
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private let kChineseNew = "/System/Library/PrivateFrameworks/FontServices.framework/CorePrivate/PingFangUI.ttc"
private let kChineseOld = "/System/Library/Fonts/PingFang.ttc"
private let kNumeric    = "/System/Library/Fonts/Core/ADTNumeric.ttc"

private func currentMachine() -> String {
    var u = utsname(); uname(&u)
    let mirror = Mirror(reflecting: u.machine)
    var s = ""
    for child in mirror.children {
        if let v = child.value as? Int8 {
            if v == 0 { break }
            s.append(Character(UnicodeScalar(UInt8(v))))
        }
    }
    return s
}
private func machineName() -> String {
    let id = currentMachine()
    let map: [String:String] = [
        "iPhone19,4":"iPhone Duo","iPhone19,5":"iPhone Duo",
        "iPhone19,1":"iPhone 18 Pro","iPhone19,2":"iPhone 18 Pro Max","iPhone19,3":"iPhone 18",
        "iPhone18,1":"iPhone 17 Pro","iPhone18,2":"iPhone 17 Pro Max","iPhone18,3":"iPhone 17","iPhone18,4":"iPhone Air","iPhone18,5":"iPhone 17e",
        "iPhone17,1":"iPhone 16 Pro","iPhone17,2":"iPhone 16 Pro Max","iPhone17,3":"iPhone 16","iPhone17,4":"iPhone 16 Plus",
        "iPhone16,1":"iPhone 15 Pro","iPhone16,2":"iPhone 15 Pro Max","iPhone15,4":"iPhone 15","iPhone15,5":"iPhone 15 Plus",
        "iPhone14,2":"iPhone 14 Pro","iPhone14,3":"iPhone 14 Pro Max","iPhone14,7":"iPhone 14","iPhone14,8":"iPhone 14 Plus",
        "iPhone14,0":"iPhone 13 Pro","iPhone14,1":"iPhone 13 Pro Max","iPhone14,4":"iPhone 13 mini","iPhone14,5":"iPhone 13","iPhone14,6":"iPhone SE 3",
        "iPhone13,2":"iPhone 12","iPhone13,3":"iPhone 12 Pro","iPhone13,4":"iPhone 12 Pro Max",
        "iPhone12,1":"iPhone 11","iPhone12,3":"iPhone 11 Pro","iPhone12,5":"iPhone 11 Pro Max",
        "iPhone11,8":"iPhone XR","iPhone11,2":"iPhone XS","iPhone11,6":"iPhone XS Max",
    ]
    return map[id] ?? id
}
private func osMajor() -> Int { Int(UIDevice.current.systemVersion.split(separator: ".").first.map(String.init) ?? "") ?? 0 }

struct FontToolView: View {
    @EnvironmentObject var mgr: laramgr
    @State private var showImport = false
    @State private var fonts: [String] = []
    @State private var selected = -1
    @State private var target = 0            // 0全部 1中文 2数字 3英文 4自定义
    @State private var customPath = kChineseNew
    @State private var statusText = "未激活"
    @State private var ready = false
    @State private var activating = false
    @State private var showLog = false

    private let titles = ["全部","中文","数字","英文","自定义"]
    private var chinesePath: String { osMajor() >= 18 ? kChineseNew : kChineseOld }
    private var targetPaths: [String] {
        switch target {
        case 0: return [chinesePath, laramgr.fontpath, kNumeric]
        case 1: return [chinesePath]
        case 2: return [kNumeric]
        case 3: return [laramgr.fontpath]
        default: return customPath.isEmpty ? [] : [customPath]
        }
    }
    private var docs: String { NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true).first! }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    activateCard
                    targetCard
                    fontCard
                    tutorial
                    supportText
                    if showLog { logCard }
                    Spacer(minLength: 90)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            bottomBar
        }
        .navigationTitle("")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { loadFonts(); showImport = true } label: { Image(systemName: "plus") }
            }
        }
        .fileImporter(isPresented: $showImport,
                      allowedContentTypes: [.font, .item],
                      allowsMultipleSelection: true) { res in
            if case .success(let urls) = res { importFonts(urls) }
        }
        .onAppear { loadFonts() }
    }

    // MARK: 头部
    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("全局字体更换").font(.system(size: 30, weight: .heavy)).foregroundColor(.white)
                    Text("应用字体后，注销设备即可生效").font(.system(size: 13)).foregroundColor(.gray)
                }
                Spacer()
                Button { loadFonts(); showImport = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 46, height: 46)
                        .background(Color(red:0.36,green:0.62,blue:1.0))
                        .clipShape(Circle())
                }
            }
        }.padding(.top, 4)
    }

    // MARK: 激活卡
    private var activateCard: some View {
        HStack(spacing: 12) {
            Image(systemName: ready ? "checkmark.shield.fill" : "lock.shield.fill")
                .font(.system(size: 26))
                .foregroundColor(ready ? Color(red:0.45,green:0.85,blue:0.75) : .red)
            VStack(alignment: .leading, spacing: 3) {
                Text(statusText).font(.system(size: 17, weight: .bold)).foregroundColor(.white)
                Text("\(machineName()) · iOS \(UIDevice.current.systemVersion)").font(.system(size: 12)).foregroundColor(.gray)
            }
            Spacer()
            Button(action: activate) {
                Text(ready ? "已激活" : (activating ? "激活中" : "激活"))
                    .font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                    .padding(.horizontal, 20).padding(.vertical, 9)
                    .background(ready ? Color(red:0.45,green:0.85,blue:0.75) : Color(red:0.36,green:0.62,blue:1.0))
                    .clipShape(Capsule())
            }.disabled(ready || activating)
        }
        .padding(16).frame(maxWidth: .infinity)
        .background(cardBg)
    }

    // MARK: 目标
    private var targetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("覆盖目标").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
            HStack(spacing: 8) {
                ForEach(0..<titles.count, id: \.self) { i in
                    Button { target = i } label: {
                        Text(titles[i]).font(.system(size: 13, weight: .medium))
                            .foregroundColor(target == i ? .white : Color(red:0.36,green:0.62,blue:1.0))
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                            .background(target == i ? Color(red:0.36,green:0.62,blue:1.0) : Color(white:0.18))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                }
            }
            if target == 4 {
                TextField("自定义路径", text: $customPath)
                    .font(.system(size: 12)).foregroundColor(Color(red:0.36,green:0.62,blue:1.0))
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
            }
        }
        .padding(16).frame(maxWidth: .infinity)
        .background(cardBg)
    }

    // MARK: 字体包
    private var fontCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("字体包").font(.system(size: 18, weight: .bold)).foregroundColor(.white)
                Spacer()
                Text(fonts.isEmpty ? "尚未导入" : "\(fonts.count) 个").font(.system(size: 13)).foregroundColor(.gray)
            }
            if fonts.isEmpty {
                VStack(spacing: 8) {
                    Text("Aa").font(.system(size: 40, weight: .bold)).foregroundColor(Color(white:0.3))
                    Text("点右上角 ＋ 添加，可加多个").font(.system(size: 13)).foregroundColor(.gray)
                }.frame(maxWidth: .infinity).padding(.vertical, 24).background(cardBg)
            } else {
                ForEach(0..<fonts.count, id: \.self) { i in
                    let path = fonts[i]
                    Button { selected = i } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text((path as NSString).lastPathComponent).font(.system(size: 17)).foregroundColor(.white).lineLimit(1)
                                Text((path as NSString).pathExtension.uppercased()).font(.system(size: 11)).foregroundColor(.gray)
                            }
                            Spacer()
                            if selected == i { Image(systemName: "checkmark.circle.fill").foregroundColor(Color(red:0.36,green:0.62,blue:1.0)) }
                        }
                        .padding(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected == i ? Color(red:0.36,green:0.62,blue:1.0) : .clear, lineWidth: 2))
                        .background(Color(white:0.13))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
    }

    private var tutorial: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("使用教程").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
            Text("1、点右上角 ＋ 导入字体（文件名随意，.ttf/.ttc 都行）\n2、点「激活」，等显示「已激活」\n3、选目标：全部=一个字体同时换中文+英文+数字（需含三类字形，源用 .ttc 最稳）；也可单选 中文/数字/英文/自定义\n4、点字体行选中（蓝框+勾）\n5、点「应用字体」\n6、点「注销设备」生效\n※ 中文路径按系统版本自动区分；源文件比目标大会自动跳过防写坏；覆盖前自动备份，可「还原字体」。")
                .font(.system(size: 12)).foregroundColor(.gray)
        }
        .padding(16).frame(maxWidth: .infinity).background(cardBg)
    }

    private var supportText: some View {
        Text("支持系统：iOS 16.0–16.7.2（仅部分机型实测）、iOS 17.0–17.7、iOS 18.0–18.7、iOS 26.0–26.1、iOS 27.0–27.2.1（兼容 iPhone 11 至 17 Pro 系列及 Air / Duo）。设备型号和系统满足要求、但点「激活」失败的，关闭后台重新进入，多试几次。")
            .font(.system(size: 12)).foregroundColor(.gray)
    }

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("日志").font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
            Text(mgr.log.isEmpty ? "（无）" : mgr.log)
                .font(.system(size: 11, design: .monospaced)).foregroundColor(Color(white:0.7))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10).background(Color(white:0.08)).clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: 底部栏
    private var bottomBar: some View {
        HStack(spacing: 8) {
            bottomBtn("应用字体", "wand.and.stars", true) { apply() }
            bottomBtn("还原字体", "arrow.counterclockwise", false) { restore() }
            bottomBtn("注销设备", "power", false) { mgr.respring() }
            bottomBtn("日志", "terminal", false) { withAnimation { showLog.toggle() } }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Color(white:0.06).ignoresSafeArea(edges: .bottom))
        .overlay(Rectangle().frame(height: 0.5).foregroundColor(Color(white:0.18)), alignment: .top)
    }
    private func bottomBtn(_ t: String, _ icon: String, _ main: Bool, _ act: @escaping ()->Void) -> some View {
        Button(action: act) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 20, weight: .medium))
                Text(t).font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(main ? Color(red:0.36,green:0.62,blue:1.0) : .gray)
            .frame(maxWidth: .infinity).padding(.vertical, 8)
            .background(main ? Color(white:0.16) : .clear)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private var cardBg: some View {
        RoundedRectangle(cornerRadius: 18).fill(Color(white:0.11))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(white:0.18), lineWidth: 1))
    }

    // MARK: 动作
    private func activate() {
        if activating || ready { return }
        activating = true; statusText = "激活中…"
        DispatchQueue.global(qos: .userInitiated).async {
            offsets_init()
            mgr.run { ok in
                guard ok else {
                    DispatchQueue.main.async { activating = false; statusText = "内核读写失败" }
                    return
                }
                mgr.vfsinit { v in
                    DispatchQueue.main.async {
                        activating = false
                        ready = v
                        statusText = v ? "已激活" : "VFS 初始化失败"
                    }
                }
            }
        }
    }

    private func importFonts(_ urls: [URL]) {
        let fm = FileManager.default
        let dir = docs + "/Fonts"; try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
        for u in urls {
            let scoped = u.startAccessingSecurityScopedResource()
            let name = u.lastPathComponent
            let dst = dir + "/" + name
            if fm.fileExists(atPath: dst) { try? fm.removeItem(atPath: dst) }
            var ok = false
            do { try fm.copyItem(at: u, to: URL(fileURLWithPath: dst)); ok = true }
            catch { ok = false }
            if ok && !fonts.contains(dst) { fonts.append(dst) }
            if scoped { u.stopAccessingSecurityScopedResource() }
        }
        if selected < 0 && !fonts.isEmpty { selected = 0 }
        loadFonts()
    }

    private func loadFonts() {
        let fm = FileManager.default
        let dir = docs + "/Fonts"
        let items = (try? fm.contentsOfDirectory(atPath: dir)) ?? []
        fonts = items.filter { ["ttf","ttc","otf"].contains(($0 as NSString).pathExtension.lowercased()) }
                     .map { dir + "/" + $0 }.sorted()
        if selected >= fonts.count { selected = fonts.isEmpty ? -1 : 0 }
    }

    private func apply() {
        guard ready else { mgr.logmsg("请先激活"); return }
        guard selected >= 0 && selected < fonts.count else { mgr.logmsg("请先选择一个字体"); return }
        let src = fonts[selected]
        let attrs = (try? FileManager.default.attributesOfItem(atPath: src)) ?? [:]
        let srcSize = (attrs[.size] as? Int) ?? 0
        for t in targetPaths {
            let tsz = mgr.vfssize(path: t)
            if tsz <= 0 { mgr.logmsg("目标不存在，跳过 \(t)"); continue }
            if srcSize > Int(tsz) { mgr.logmsg("源(\(srcSize)B)>目标(\(tsz)B)，跳过防写坏 \(t)"); continue }
            backup(t)
            let ok = mgr.vfsoverwritefromlocalpath(target: t, source: src)
            mgr.logmsg(ok ? "覆盖成功 \(t)" : "覆盖失败 \(t)")
        }
        mgr.logmsg("完成，点「注销设备」生效")
    }

    private func backup(_ t: String) {
        let fm = FileManager.default
        let dir = docs + "/FontBackups"; try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let key = t.replacingOccurrences(of: "/", with: "_")
        let dst = dir + "/" + key
        if fm.fileExists(atPath: dst) { return }
        if let data = mgr.vfsread(path: t, maxSize: 200 * 1024 * 1024) { try? data.write(to: URL(fileURLWithPath: dst)) }
    }

    private func restore() {
        guard ready else { mgr.logmsg("请先激活"); return }
        let dir = docs + "/FontBackups"
        for t in targetPaths {
            let key = t.replacingOccurrences(of: "/", with: "_")
            let src = dir + "/" + key
            if FileManager.default.fileExists(atPath: src) {
                let ok = mgr.vfsoverwritefromlocalpath(target: t, source: src)
                mgr.logmsg(ok ? "已还原 \(t)" : "还原失败 \(t)")
            } else { mgr.logmsg("无备份 \(t)") }
        }
    }
}
