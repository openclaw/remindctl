import EventKit
import Foundation

enum ReminderAlarmMutation {
  static func replaceDateAlarms(on reminder: EKReminder, with date: Date?) {
    for alarm in reminder.alarms ?? [] where alarm.structuredLocation == nil && alarm.absoluteDate != nil {
      reminder.removeAlarm(alarm)
    }
    if let date {
      reminder.addAlarm(EKAlarm(absoluteDate: date))
    }
  }
}
