import Foundation
import os

/// Structured logging via the unified logging system (view with Console.app, subsystem below).
public enum Log {
    public static let subsystem = "app.aracne.Aracne"

    public static let app = Logger(subsystem: subsystem, category: "app")
    public static let sim = Logger(subsystem: subsystem, category: "simulation")
    public static let behavior = Logger(subsystem: subsystem, category: "behavior")
    public static let persistence = Logger(subsystem: subsystem, category: "persistence")
    public static let desktop = Logger(subsystem: subsystem, category: "desktop")
    public static let render = Logger(subsystem: subsystem, category: "render")
    public static let audio = Logger(subsystem: subsystem, category: "audio")
}
