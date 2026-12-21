//
//  AppDelegate.swift
//  FullControlX
//
//  Created by Francesco Burelli on 04/01/23.
//

import Cocoa
import Security

@main
class AppDelegate: NSObject, NSApplicationDelegate {
    
    var statusItem: NSStatusItem?
    var serverProcess: Process?
    
    // FullControlX-web listens on every interface so phones on the LAN can reach it;
    // the password in the URL keeps others out. The menu opens it locally.
    let listenHost = "0.0.0.0"
    let port: Int32 = 4043
    lazy var password: String = loadOrCreatePassword()
    
    @objc func open(_ sender: Any) {
        if let url = URL(string: "http://localhost:\(port)/\(password)/") {
            NSWorkspace.shared.open(url)
        }
    }
    
    func createStatusBarItem() -> NSStatusItem {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.toolTip = "FullControlX"
        statusItem.button?.title = "FCX"
        
        let statusItemMenu = NSMenu(title: "FullControlX")
        statusItem.menu = statusItemMenu
        
        let openMenuItem = NSMenuItem(title: "FullControlX settings", action:#selector(AppDelegate.open), keyEquivalent: "")
        openMenuItem.target = self
        statusItemMenu.addItem(openMenuItem)
        
        statusItemMenu.addItem(NSMenuItem.separator())
        
        let quitMenuItem = NSMenuItem(title: "Quit", action:#selector(NSApplication.terminate), keyEquivalent: "")
        quitMenuItem.target = NSApplication.shared
        statusItemMenu.addItem(quitMenuItem)
        
        return statusItem
    }
    
    /// The URL password, generated once per install and kept in the user
    /// defaults. FullControlX-web accepts letters, digits and - . _ ~ : hex fits.
    func loadOrCreatePassword() -> String {
        let key = "fcxWebPassword"
        if let saved = UserDefaults.standard.string(forKey: key), !saved.isEmpty {
            return saved
        }
        var bytes = [UInt8](repeating: 0, count: 16)
        if SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) != errSecSuccess {
            for i in bytes.indices { bytes[i] = UInt8.random(in: 0...255) }
        }
        let generated = bytes.map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.set(generated, forKey: key)
        return generated
    }
    
    /// Starts the bundled FullControlX-web, which has the device code built in (no separate driver).
    func runServer() throws -> Process {
        guard let exeURL = Bundle.main.url(forResource: "FullControlX-web", withExtension: "") else {
            throw NSError(domain: "Resource not found: FullControlX-web", code: 1)
        }
        print("[INFO] FullControlX-web \(exeURL.path)")
        
        let process = Process()
        process.executableURL = exeURL
        // Flags, not FCX_* variables, so a stray environment cannot override them.
        process.arguments = [
            "--host", listenHost,
            "--port", "\(port)",
            "--password", password,
        ]
        process.terminationHandler = { p in
            print("[ERROR] FullControlX-web exited with status \(p.terminationStatus)")
        }
        try process.run()
        
        return process
    }
    
    func applicationDidFinishLaunching(_ aNotification: Notification) {
        statusItem = createStatusBarItem()
        do {
            serverProcess = try runServer()
        } catch {
            print("[ERROR] \(error)")
        }
    }
    
    func applicationWillTerminate(_ aNotification: Notification) {
        if let statusItem = statusItem {
            statusItem.statusBar?.removeStatusItem(statusItem)
        }
        if let process = serverProcess, process.isRunning {
            process.terminationHandler = nil
            process.terminate()
            process.waitUntilExit()
        }
    }
    
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }
}
