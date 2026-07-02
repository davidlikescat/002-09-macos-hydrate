// HydrateReminder.swift
// 네이티브 macOS 메뉴바 휴식 리마인더 (AppKit / NSStatusItem)
// bash(SwiftBar) 버전을 Swift 네이티브 .app 으로 이식.
// 빌드: build.sh (swiftc 단일 파일 컴파일 → ~/Applications/HydrateReminder.app)

import AppKit

// =============== 내 설정 (여기만 바꾸면 됨) ===============
let WORK_START = 9            // 업무 시작 시(0~23)
let WORK_END = 18            // 이 시각 직전까지 알림 (18 = 18시 전까지)
let WEEKEND_OFF = false      // true 면 토·일 알림 안 함
let DEFAULT_INTERVAL = 1800  // 기본 주기(초). 30분
let SNOOZE_SECONDS = 600     // "10분 뒤 다시"
let SOUND_NAME = "Glass"     // 시스템 사운드 이름 (Glass, Ping, Submarine, Funk ...)
let DROP_COLOR = NSColor.systemBlue   // 대기중 물방울 색
let MENTIONS = [
    "물 한 잔 마시기",
    "일어나서 어깨 한 번 돌리기",
    "먼 곳 20초 바라보기 (눈 휴식)",
    "허리 펴고 자세 고쳐 앉기",
    "크게 기지개 한 번 켜기",
    "물 한 모금 + 깊게 숨쉬기",
    "손목·목 가볍게 풀기",
]
// =========================================================

let DK = UserDefaults.standard
func dkInt(_ k: String, _ d: Int) -> Int { DK.object(forKey: k) == nil ? d : DK.integer(forKey: k) }
func dkDouble(_ k: String, _ d: Double) -> Double { DK.object(forKey: k) == nil ? d : DK.double(forKey: k) }
func todayStr() -> String {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date())
}
func epochNow() -> Double { Date().timeIntervalSince1970 }

final class HydrateApp: NSObject, NSApplicationDelegate, NSMenuDelegate {

    var statusItem: NSStatusItem!
    var timer: Timer?

    // ---- 영구 상태 (UserDefaults) ----
    var interval: Int { get { dkInt("hydrate.interval", DEFAULT_INTERVAL) } set { DK.set(newValue, forKey: "hydrate.interval") } }
    var nextFire: Double { get { dkDouble("hydrate.nextFire", 0) } set { DK.set(newValue, forKey: "hydrate.nextFire") } }
    var paused: Bool { get { DK.bool(forKey: "hydrate.paused") } set { DK.set(newValue, forKey: "hydrate.paused") } }
    var mindex: Int { get { dkInt("hydrate.mindex", 0) } set { DK.set(newValue, forKey: "hydrate.mindex") } }
    var firedFor: Double { get { dkDouble("hydrate.firedFor", -1) } set { DK.set(newValue, forKey: "hydrate.firedFor") } }
    var currentMention: String { get { DK.string(forKey: "hydrate.curmsg") ?? "잠깐 쉬어가기" } set { DK.set(newValue, forKey: "hydrate.curmsg") } }

    func count() -> Int {
        (DK.string(forKey: "hydrate.countDate") ?? "") == todayStr() ? dkInt("hydrate.count", 0) : 0
    }
    func setCount(_ n: Int) {
        DK.set(todayStr(), forKey: "hydrate.countDate")
        DK.set(max(0, n), forKey: "hydrate.count")
    }

    // ---- 라이프사이클 ----
    func applicationDidFinishLaunching(_ note: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageLeading
        let menu = NSMenu(); menu.delegate = self
        statusItem.menu = menu
        if nextFire == 0 { nextFire = epochNow() + Double(interval) }
        rollover()
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in self?.refresh() }
    }

    // ---- 자정 롤오버 ----
    func rollover() {
        let t = todayStr()
        if DK.string(forKey: "hydrate.lastDay") != t {
            setCount(0); mindex = 0
            DK.set(t, forKey: "hydrate.lastDay")
        }
    }

    func isWorktime() -> Bool {
        let cal = Calendar.current; let now = Date()
        let h = cal.component(.hour, from: now)
        let wd = cal.component(.weekday, from: now)   // 1=일 ... 7=토
        if WEEKEND_OFF && (wd == 1 || wd == 7) { return false }
        return h >= WORK_START && h < WORK_END
    }

    enum State { case paused, off, due, waiting }
    func state() -> State {
        if paused { return .paused }
        if !isWorktime() { return .off }
        if epochNow() >= nextFire { return .due }
        return .waiting
    }

    // ---- 아이콘 ----
    func symbol(_ name: String, _ color: NSColor) -> NSImage {
        let base = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        let pal = NSImage.SymbolConfiguration(paletteColors: [color])
        let img = NSImage(systemSymbolName: name, accessibilityDescription: "hydrate")!
            .withSymbolConfiguration(base.applying(pal))!
        img.isTemplate = false   // 메뉴바가 단색(흰색) 처리하지 못하게 → 색 그대로
        return img
    }

    func refresh() {
        rollover()
        guard let button = statusItem.button else { return }
        switch state() {
        case .paused:
            button.image = symbol("pause.circle", .systemGray)
            button.attributedTitle = NSAttributedString(string: "")
        case .off:
            button.image = symbol("drop.fill", .systemGray)
            button.attributedTitle = NSAttributedString(string: " \(count())", attributes: [.foregroundColor: NSColor.systemGray])
        case .waiting:
            button.image = symbol("drop.fill", DROP_COLOR)
            button.title = " \(count())"
        case .due:
            if firedFor != nextFire {       // 이번 주기 첫 진입 → 멘트 뽑고 소리
                let m = MENTIONS[((mindex % MENTIONS.count) + MENTIONS.count) % MENTIONS.count]
                currentMention = m
                mindex += 1
                firedFor = nextFire
                NSSound(named: NSSound.Name(SOUND_NAME))?.play()
            }
            button.image = symbol("drop.fill", .systemRed)
            button.attributedTitle = NSAttributedString(string: " 쉬는 시간", attributes: [.foregroundColor: NSColor.systemRed])
        }
    }

    // ---- 메뉴 (열릴 때마다 갱신) ----
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let c = count()
        func info(_ s: String) {
            let it = NSMenuItem(title: s, action: nil, keyEquivalent: ""); it.isEnabled = false; menu.addItem(it)
        }
        func act(_ title: String, _ sel: Selector) {
            let it = NSMenuItem(title: title, action: sel, keyEquivalent: ""); it.target = self; menu.addItem(it)
        }
        switch state() {
        case .paused:
            info("일시정지됨"); info("오늘 \(c)회")
            menu.addItem(.separator()); act("재개", #selector(resume))
        case .off:
            info("업무시간(\(WORK_START)~\(WORK_END)시) 외 — 알림 꺼짐"); info("오늘 \(c)회")
            menu.addItem(.separator())
            act("지금 한 번 기록 (+1)", #selector(drink))
            act("기록 -1 (되돌리기)", #selector(minus))
            act("일시정지", #selector(pauseAct))
        case .due:
            info(currentMention); info("오늘 \(c)회")
            menu.addItem(.separator())
            act("완료 (+1, 다음 \(interval / 60)분)", #selector(drink))
            act("10분 뒤 다시", #selector(snooze))
            act("일시정지", #selector(pauseAct))
        case .waiting:
            let rem = max(0, Int(nextFire - epochNow()))
            info("오늘 \(c)회")
            info("다음 알림까지 약 \((rem + 59) / 60)분")
            info("주기 \(interval / 60)분 · 업무 \(WORK_START)~\(WORK_END)시")
            menu.addItem(.separator())
            act("지금 한 번 기록 (+1)", #selector(drink))
            act("기록 -1 (되돌리기)", #selector(minus))
            act("지금 바로 알림 테스트", #selector(test))
            act("일시정지", #selector(pauseAct))
            menu.addItem(.separator())
            let subItem = NSMenuItem(title: "주기 변경", action: nil, keyEquivalent: "")
            let sub = NSMenu()
            for (label, sec) in [("1분 (테스트)", 60), ("15분", 900), ("30분", 1800), ("45분", 2700), ("60분", 3600)] {
                let mi = NSMenuItem(title: label, action: #selector(setIntervalAct(_:)), keyEquivalent: "")
                mi.target = self; mi.representedObject = sec
                if sec == interval { mi.state = .on }
                sub.addItem(mi)
            }
            subItem.submenu = sub; menu.addItem(subItem)
        }
        menu.addItem(.separator())
        act("종료", #selector(quitAct))
    }

    // ---- 액션 ----
    @objc func drink() { setCount(count() + 1); nextFire = epochNow() + Double(interval); paused = false; firedFor = -1; refresh() }
    @objc func minus() { setCount(count() - 1); refresh() }
    @objc func snooze() { nextFire = epochNow() + Double(SNOOZE_SECONDS); firedFor = -1; refresh() }
    @objc func pauseAct() { paused = true; firedFor = -1; refresh() }
    @objc func resume() { paused = false; nextFire = epochNow() + Double(interval); firedFor = -1; refresh() }
    @objc func test() { nextFire = epochNow() - 1; firedFor = -1; refresh() }
    @objc func setIntervalAct(_ sender: NSMenuItem) {
        guard let sec = sender.representedObject as? Int else { return }
        interval = sec; nextFire = epochNow() + Double(sec); firedFor = -1; refresh()
    }
    @objc func quitAct() { NSApp.terminate(nil) }
}

// ---- main ----
let appObj = HydrateApp()
let app = NSApplication.shared
app.delegate = appObj
app.setActivationPolicy(.accessory)   // Dock 아이콘 없음, 메뉴바 전용
app.run()
