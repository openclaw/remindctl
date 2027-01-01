import EventKit
import Foundation

public actor RemindersStore {
  static let externalOperationTimeout: Duration = .seconds(30)

  private let eventStore = EKEventStore()
  private let calendar: Calendar

  public init(calendar: Calendar = .current) {
    self.calendar = calendar
  }

  public func requestAccess() async throws {
    let status = Self.authorizationStatus()
    switch status {
    case .notDetermined:
      let updated = try await requestAuthorization()
      if updated != .fullAccess {
        throw RemindCoreError.accessDenied
      }
    case .denied, .restricted:
      throw RemindCoreError.accessDenied
    case .writeOnly:
      throw RemindCoreError.writeOnlyAccess
    case .fullAccess:
      break
    }
  }

  public static func authorizationStatus() -> RemindersAuthorizationStatus {
    RemindersAuthorizationStatus(eventKitStatus: EKEventStore.authorizationStatus(for: .reminder))
  }

  public func requestAuthorization() async throws -> RemindersAuthorizationStatus {
    let status = Self.authorizationStatus()
    switch status {
    case .notDetermined:
      let granted = try await requestFullAccess()
      return granted ? .fullAccess : .denied
    default:
      return status
    }
  }

  public func lists() async -> [ReminderList] {
    eventStore.calendars(for: .reminder).map { calendar in
      ReminderList(id: calendar.calendarIdentifier, title: calendar.title)
    }
  }

  public func resolveList(_ target: ReminderListTarget) async throws -> ReminderList {
    try resolvedList(matching: target, in: await lists())
  }

  public func defaultListName() -> String? { defaultList()?.title }

  public func defaultList() -> ReminderList? {
    guard let calendar = eventStore.defaultCalendarForNewReminders() else {
      return nil
    }
    return ReminderList(id: calendar.calendarIdentifier, title: calendar.title)
  }

  public func reminders(in listName: String? = nil) async throws -> [ReminderItem] {
    try await reminders(matching: listName.map(ReminderListTarget.name))
  }

  public func reminders(matching target: ReminderListTarget?) async throws -> [ReminderItem] {
    try await fetchReminders(in: try calendars(matching: target))
  }

  /// Returns nil if any input requires resolving against the full list.
  public func reminders(withFullIDs inputs: [String]) throws -> [ReminderItem]? {
    guard let ids = IDResolver.fullIDs(inputs) else { return nil }
    var items: [ReminderItem] = []
    // Fetch each ID once because the resolver treats duplicate candidates as ambiguous matches.
    var seen: Set<String> = []
    for id in ids where seen.insert(id).inserted {
      // Fall back on a lookup miss to preserve the original error message, but propagate conversion errors.
      guard let reminder = try? reminder(withID: id), reminder.calendar != nil else { return nil }
      items.append(try item(from: reminder))
    }
    return items
  }

  public func createList(name: String) async throws -> ReminderList {
    let list = EKCalendar(for: .reminder, eventStore: eventStore)
    list.title = name
    guard let source = eventStore.defaultCalendarForNewReminders()?.source else {
      throw RemindCoreError.operationFailed("Unable to determine default reminder source")
    }
    list.source = source
    try eventStore.saveCalendar(list, commit: true)
    return ReminderList(id: list.calendarIdentifier, title: list.title)
  }

  public func renameList(oldName: String, newName: String) async throws {
    try await renameList(target: .name(oldName), newName: newName)
  }

  public func renameList(target: ReminderListTarget, newName: String) async throws {
    let calendar = try calendar(matching: target)
    guard calendar.allowsContentModifications else {
      throw RemindCoreError.operationFailed("Cannot modify system list")
    }
    calendar.title = newName
    try eventStore.saveCalendar(calendar, commit: true)
  }

  public func deleteList(name: String) async throws {
    try await deleteList(target: .name(name))
  }

  public func deleteList(target: ReminderListTarget) async throws {
    let calendar = try calendar(matching: target)
    guard calendar.allowsContentModifications else {
      throw RemindCoreError.operationFailed("Cannot delete system list")
    }
    try eventStore.removeCalendar(calendar, commit: true)
  }

  public func createReminder(_ draft: ReminderDraft, target: ReminderListTarget) async throws -> ReminderItem {
    let calendar = try calendar(matching: target)
    let reminder = EKReminder(eventStore: eventStore)
    reminder.title = draft.title
    reminder.url = draft.url
    // Reminders.app does not surface EventKit's URL field, so also keep one managed notes link.
    reminder.notes = ReminderURLNoteMirror.apply(notes: draft.notes, showing: draft.url)
    reminder.calendar = calendar
    reminder.priority = draft.priority.eventKitValue
    if let dueDate = draft.dueDate {
      reminder.dueDateComponents = Self.calendarComponents(from: dueDate, calendar: self.calendar)
    }
    if let alarmDate = draft.alarmDate {
      reminder.addAlarm(EKAlarm(absoluteDate: alarmDate.date))
    } else if let dueDate = draft.dueDate, !dueDate.isDateOnly {
      reminder.addAlarm(EKAlarm(absoluteDate: dueDate.date))
    }
    if let recurrenceRule = draft.recurrenceRule {
      replaceRecurrence(on: reminder, with: recurrenceRule)
    }
    if let locationTrigger = draft.locationTrigger {
      reminder.addAlarm(try await Self.locationAlarm(from: locationTrigger))
    }
    try eventStore.save(reminder, commit: true)
    return try item(from: reminder)
  }

  public func updateReminder(id: String, update: ReminderUpdate) async throws -> ReminderItem {
    let reminder = try reminder(withID: id)
    let originalCalendarID = reminder.calendar?.calendarIdentifier

    if let title = update.title {
      reminder.title = title
    }
    if update.notes != nil || update.url != nil {
      let merged = ReminderURLNoteMirror.applyingUpdates(
        currentNotes: reminder.notes,
        currentURL: reminder.url,
        notesUpdate: update.notes,
        urlUpdate: update.url
      )
      (reminder.notes, reminder.url) = (merged.notes, merged.url)
    }
    if let dueDateUpdate = update.dueDate {
      if let dueDate = dueDateUpdate {
        reminder.dueDateComponents = nil
        reminder.dueDateComponents = Self.calendarComponents(from: dueDate, calendar: calendar)
      } else {
        reminder.dueDateComponents = nil
      }
    }
    if let alarmDateUpdate = update.alarmDate {
      ReminderAlarmMutation.replaceDateAlarms(on: reminder, with: alarmDateUpdate?.date)
    }
    if let recurrenceUpdate = update.recurrenceRule {
      replaceRecurrence(on: reminder, with: recurrenceUpdate)
    }
    if let priority = update.priority {
      reminder.priority = priority.eventKitValue
    }
    if let listTarget = update.listTarget {
      reminder.calendar = try calendar(matching: listTarget)
    } else if let listName = update.listName {
      reminder.calendar = try calendar(matching: .name(listName))
    }
    if let isCompleted = update.isCompleted {
      reminder.isCompleted = isCompleted
    }

    try ReminderUpdateSave.save(isMoving: reminder.calendar?.calendarIdentifier != originalCalendarID) {
      try eventStore.save(reminder, commit: true)
    }

    return try item(from: reminder)
  }

  public func completeReminders(ids: [String]) async throws -> [ReminderItem] {
    var updated: [ReminderItem] = []
    for id in ids {
      let reminder = try reminder(withID: id)
      reminder.isCompleted = true
      try eventStore.save(reminder, commit: true)
      updated.append(try item(from: reminder))
    }
    return updated
  }

  public func deleteReminders(ids: [String]) async throws -> Int {
    var deleted = 0
    for id in ids {
      let reminder = try reminder(withID: id)
      try eventStore.remove(reminder, commit: true)
      deleted += 1
    }
    return deleted
  }
}

extension RemindersStore {
  private func requestFullAccess() async throws -> Bool {
    try await withCheckedThrowingContinuation { continuation in
      eventStore.requestFullAccessToReminders { granted, error in
        if let error {
          continuation.resume(throwing: error)
          return
        }
        continuation.resume(returning: granted)
      }
    }
  }

  private func fetchReminders(in calendars: [EKCalendar]) async throws -> [ReminderItem] {
    let context = EventKitFetchContext(eventStore: eventStore, calendars: calendars)
    let reminderData: [ReminderData] = try await AsyncTimeout.withTimeout(
      after: Self.externalOperationTimeout,
      timeoutError: .operationFailed("Timed out waiting for EventKit reminders after 30 seconds")
    ) { completion in
      let predicate = context.eventStore.predicateForReminders(in: context.calendars)
      let identifier = context.eventStore.fetchReminders(matching: predicate) { reminders in
        guard let claim = completion.claim() else { return }
        claim.resume(returning: (reminders ?? []).compactMap(Self.reminderData(from:)))
      }
      let request = EventKitFetchCancellation(eventStore: context.eventStore, identifier: identifier)
      return { request.cancel() }
    }

    return reminderData.map { $0.item(calendar: calendar) }
  }

  private func reminder(withID id: String) throws -> EKReminder {
    guard let item = eventStore.calendarItem(withIdentifier: id) as? EKReminder else {
      throw RemindCoreError.reminderNotFound(id)
    }
    return item
  }

  private func calendar(matching target: ReminderListTarget) throws -> EKCalendar {
    let calendars = eventStore.calendars(for: .reminder)
    let lists = calendars.map { ReminderList(id: $0.calendarIdentifier, title: $0.title) }
    let resolved = try resolvedList(matching: target, in: lists)
    guard let calendar = calendars.first(where: { $0.calendarIdentifier == resolved.id }) else {
      throw RemindCoreError.listNotFound(resolved.id)
    }
    return calendar
  }

  private func calendars(matching target: ReminderListTarget?) throws -> [EKCalendar] {
    let calendars = eventStore.calendars(for: .reminder)
    guard let target else {
      return calendars
    }

    let lists = calendars.map { ReminderList(id: $0.calendarIdentifier, title: $0.title) }
    switch target {
    case .name(let name):
      let resolved = try ListResolver.resolveForRead(name, in: lists)
      let ids = Set(resolved.map(\.id))
      return calendars.filter { ids.contains($0.calendarIdentifier) }
    case .id:
      let resolved = try resolvedList(matching: target, in: lists)
      return calendars.filter { $0.calendarIdentifier == resolved.id }
    }
  }

  private func resolvedList(matching target: ReminderListTarget, in lists: [ReminderList]) throws -> ReminderList {
    switch target {
    case .name(let name):
      return try ListResolver.resolve(name, in: lists)
    case .id(let id):
      return try ListResolver.resolveID(id, in: lists)
    }
  }

  static func calendarComponents(from parsed: ParsedUserDate, calendar: Calendar) -> DateComponents {
    // EventKit requires Gregorian fields and metadata, even for non-Gregorian system calendars.
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = calendar.timeZone
    let components: Set<Calendar.Component> =
      parsed.isDateOnly
      ? [.year, .month, .day]
      : [.year, .month, .day, .hour, .minute, .second]
    var result = gregorian.dateComponents(components, from: parsed.date)
    result.calendar = gregorian
    result.timeZone = gregorian.timeZone
    return result
  }

  private func item(from reminder: EKReminder) throws -> ReminderItem {
    try Self.reminderItem(from: reminder, calendar: calendar)
  }

  private func replaceRecurrence(on reminder: EKReminder, with rule: RecurrenceRule?) {
    for existing in reminder.recurrenceRules ?? [] {
      reminder.removeRecurrenceRule(existing)
    }
    guard let rule else { return }
    reminder.addRecurrenceRule(
      EKRecurrenceRule(recurrenceWith: rule.frequency.eventKitFrequency, interval: rule.interval, end: nil))
  }

}

extension RecurrenceFrequency {
  init?(eventKitFrequency: EKRecurrenceFrequency) {
    switch eventKitFrequency {
    case .daily:
      self = .daily
    case .weekly:
      self = .weekly
    case .monthly:
      self = .monthly
    case .yearly:
      self = .yearly
    @unknown default:
      return nil
    }
  }

  fileprivate var eventKitFrequency: EKRecurrenceFrequency {
    switch self {
    case .daily:
      return .daily
    case .weekly:
      return .weekly
    case .monthly:
      return .monthly
    case .yearly:
      return .yearly
    }
  }
}
