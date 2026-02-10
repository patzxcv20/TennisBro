import Foundation

enum AppConstants {
    static let appName = "TennisBro"
    static let multipeerServiceType = "tennisbro-match"

    enum Scoring {
        static let pointNames = ["0", "15", "30", "40"]
        static let tiebreakWinPoints = 7
        static let gamesPerSet = 6
        static let setsToWinBestOf3 = 2
        static let setsToWinBestOf5 = 3
    }

    enum WatchMessage {
        static let matchStateKey = "matchState"
        static let commandKey = "command"
        static let scorePointCommand = "scorePoint"
        static let startMatchCommand = "startMatch"
        static let endMatchCommand = "endMatch"
        static let subtractPointCommand = "subtractPoint"
        static let requestStateCommand = "requestState"
        static let clearMatchStateCommand = "clearMatchState"
        static let fitnessDataKey = "fitnessData"
    }
}
