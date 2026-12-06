import EventKit
import FirebaseFirestore

struct CalendarSyncService {
    private let taskRepository = TaskRepository()
    private let userRepository = UserRepository()

    func sync(uid: String) async {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            await clearStaleConnection(uid: uid)
            return
        }
        guard let existingTasks = try? await taskRepository.fetchTasks(uid: uid) else { return }

        // Repeating events give every occurrence the same eventIdentifier, so the key also
        // includes the start time. Keeping only the first occurrence per key guards duplicates.
        let windowStart = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        var events: [String: EKEvent] = [:]
        for event in fetchUpcomingEvents(from: windowStart) where events[key(for: event)] == nil {
            events[key(for: event)] = event
        }

        // Duplicate tasks for one key (left by an older sync) used to crash here; keep one, delete the rest.
        var calendarTasks: [String: TaskItem] = [:]
        for task in existingTasks {
            guard let eventID = task.calendarEventID else { continue }
            if calendarTasks[eventID] == nil {
                calendarTasks[eventID] = task
            } else if let id = task.id {
                try? await taskRepository.deleteTask(uid: uid, taskId: id)
            }
        }

        for (eventKey, event) in events {
            if var task = calendarTasks[eventKey] {
                guard task.title != event.title || task.dueDate?.dateValue() != event.startDate else { continue }
                task.title = event.title ?? task.title
                task.dueDate = Timestamp(date: event.startDate)
                try? await taskRepository.updateTask(uid: uid, task: task)
            } else {
                let task = TaskItem(
                    title: event.title ?? "Untitled event",
                    dueDate: Timestamp(date: event.startDate),
                    priority: "medium",
                    pointsAwarded: 20,
                    source: "calendar",
                    calendarEventID: eventKey
                )
                try? await taskRepository.addTask(uid: uid, task: task)
            }
        }

        for (eventID, task) in calendarTasks where events[eventID] == nil {
            let isPast = (task.dueDate?.dateValue() ?? .distantPast) < windowStart
            guard !isPast || task.dismissed == true, let id = task.id else { continue }
            try? await taskRepository.deleteTask(uid: uid, taskId: id)
        }
    }

    private func clearStaleConnection(uid: String) async {
        guard var connections = (try? await userRepository.fetchProfile(uid: uid))?.connections,
              connections.calendarConnected else { return }
        connections.calendarConnected = false
        connections.calendarProvider = nil
        try? await userRepository.updateConnections(uid: uid, connections: connections)
    }

    private func key(for event: EKEvent) -> String {
        "\(event.eventIdentifier ?? "")|\(Int(event.startDate.timeIntervalSince1970))"
    }

    // Two weeks ahead, so repeating events do not flood the task list.
    private func fetchUpcomingEvents(from start: Date) -> [EKEvent] {
        let end = Calendar.current.date(byAdding: .day, value: 14, to: Date())!
        // A store made before access was granted keeps returning no events, so use a fresh one each sync.
        let eventStore = EKEventStore()
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        // Holiday (subscribed) and birthday calendars are not things to do, so they never become tasks.
        return eventStore.events(matching: predicate)
            .filter { $0.calendar.type != .subscription && $0.calendar.type != .birthday }
    }
}
