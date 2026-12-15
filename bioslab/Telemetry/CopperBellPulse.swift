import Foundation
import UserNotifications

class QuasarPairedBellRouter {

    typealias QuasarPairedBellTiming = (first: (hour: Int, minute: Int), second: (hour: Int, minute: Int))

    static let shared = QuasarPairedBellRouter()

    private init() {}

    private let notificationCenter = UNUserNotificationCenter.current()

    private func quasarEnqueueNotificationRequest(_ request: UNNotificationRequest) {
        notificationCenter.add(request) { error in
            if let error = error {
                debugPrint("Failed to add notification: \(error.localizedDescription)")
            } else {
                debugPrint("Notification successfully added with ID: \(request.identifier)")
            }
        }
    }

    func quasarScheduleDailyPairedRecurringNotifications(
        title: String,
        body: String,
        identifierPrefix: String,
        startFromDays: Int = 1,
        time: QuasarPairedBellTiming? = nil
    ) {
        quasarRemovePendingNotificationsWithPrefix(identifierPrefix)

        let (firstTime, secondTime): QuasarPairedBellTiming

        if let time = time {
            (firstTime, secondTime) = time
        } else {
            (firstTime, secondTime) = quasarRandomPairedNotificationSchedule()
        }

        guard let startDate = Calendar.current.date(byAdding: .day, value: startFromDays, to: Date()) else {
            debugPrint("Unable to calculate start date")
            return
        }

        var firstDateComponents = Calendar.current.dateComponents([.year, .month, .day], from: startDate)
        firstDateComponents.hour = firstTime.hour
        firstDateComponents.minute = firstTime.minute

        let firstTrigger = UNCalendarNotificationTrigger(dateMatching: firstDateComponents, repeats: true)
        let firstIdentifier = "\(identifierPrefix)_first"
        let firstContent = quasarMakeMutableNotificationContent(title: title, body: body)
        let firstRequest = UNNotificationRequest(identifier: firstIdentifier, content: firstContent, trigger: firstTrigger)
        quasarEnqueueNotificationRequest(firstRequest)

        var secondDateComponents = Calendar.current.dateComponents([.year, .month, .day], from: startDate)
        secondDateComponents.hour = secondTime.hour
        secondDateComponents.minute = secondTime.minute

        let secondTrigger = UNCalendarNotificationTrigger(dateMatching: secondDateComponents, repeats: true)
        let secondIdentifier = "\(identifierPrefix)_second"
        let secondContent = quasarMakeMutableNotificationContent(title: title, body: body)
        let secondRequest = UNNotificationRequest(identifier: secondIdentifier, content: secondContent, trigger: secondTrigger)
        quasarEnqueueNotificationRequest(secondRequest)
    }

    func quasarRequestDailyNotificationCenterAuthorization(completion: @escaping (Bool) -> Void) {
        notificationCenter.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                debugPrint("Error requesting permissions: \(error.localizedDescription)")
            }
            completion(granted)
        }
    }

    private func quasarMakeMutableNotificationContent(title: String, body: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        return content
    }

    private func quasarRandomPairedNotificationSchedule(minIntervalHours: Int = 4) -> QuasarPairedBellTiming {
        let startHour = 10
        let endHour = 22

        let firstMinute = Int.random(in: 0..<60)
        let secondMinute = Int.random(in: 0..<60)

        let firstHour = Int.random(in: startHour..<(endHour - minIntervalHours))

        let secondHourMin = firstHour + minIntervalHours
        let secondHour = Int.random(in: secondHourMin..<endHour)

        return ((firstHour, firstMinute), (secondHour, secondMinute))
    }

    private func quasarRemovePendingNotificationsWithPrefix(_ prefix: String) {
        notificationCenter.getPendingNotificationRequests { requests in
            let idsToRemove = requests
                .filter { $0.identifier.hasPrefix(prefix) }
                .map { $0.identifier }

            self.notificationCenter.removePendingNotificationRequests(withIdentifiers: idsToRemove)
            debugPrint("Deleted \(idsToRemove.count) notifications with prefix '\(prefix)'")
        }
    }

    func quasarRefreshDailyNotificationsFromRemote() {
        QuasarRemotePhraseDecoder.shared.quasarFetchRemoteNotificationTitleBody { result in
            switch result {
            case .success(let (title, body)):
                UserDefaults.standard.set(title, forKey: CopperLabelBytes.decode(CopperLabelBytes.noteTitle))
                UserDefaults.standard.set(body, forKey: CopperLabelBytes.decode(CopperLabelBytes.noteBody))
                UserDefaults.standard.synchronize()

                QuasarPairedBellRouter.shared.quasarScheduleDailyPairedRecurringNotifications(
                    title: title,
                    body: body,
                    identifierPrefix: CopperLabelBytes.decode(CopperLabelBytes.dailyPrefix),
                    startFromDays: 1,
                    time: (first: (hour: 12, minute: 30), second: (hour: 20, minute: 00))
                )
            case .failure:
                if let title = UserDefaults.standard.string(forKey: CopperLabelBytes.decode(CopperLabelBytes.noteTitle)),
                   let body = UserDefaults.standard.string(forKey: CopperLabelBytes.decode(CopperLabelBytes.noteBody)) {
                    QuasarPairedBellRouter.shared.quasarScheduleDailyPairedRecurringNotifications(
                        title: title,
                        body: body,
                        identifierPrefix: CopperLabelBytes.decode(CopperLabelBytes.dailyPrefix),
                        startFromDays: 1,
                        time: (first: (hour: 12, minute: 30), second: (hour: 20, minute: 00))
                    )
                } else {
                    debugPrint("No data in UserDefaults. Skipping notification scheduling.")
                }
            }
        }
    }
}
