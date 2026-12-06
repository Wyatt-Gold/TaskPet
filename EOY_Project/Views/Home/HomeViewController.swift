import UIKit
import EventKit
import FirebaseAuth
import FirebaseFirestore

protocol AddTask{
    func addTask(newTask: TaskItem)
}

class HomeViewController: UIViewController, UITableViewDelegate,UITableViewDataSource,AddTask {

    //private let viewModel = AuthViewModel()
    @IBOutlet weak var tableview:UITableView!
    
    var taskList: [TaskItem]=[]
    private var sections: [(title: String, tasks: [TaskItem])] = []
    private let progressLabel = UILabel()
    private let progressBar = UIProgressView(progressViewStyle: .bar)
    private let taskRepository = TaskRepository()
    private let dailyStatsRepository = DailyStatsRepository()
    private let userRepository = UserRepository()
    private let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter
    }()
    private let petRepository = PetRepository()
    private let calendarSyncService = CalendarSyncService()
    private var calendarConnected = false

    override func viewDidLoad() {
        super.viewDidLoad()
        tableview.delegate = self
        tableview.dataSource = self
        tableview.register(TaskCardCell.self, forCellReuseIdentifier: TaskCardCell.identifier)
        tableview.backgroundColor = Theme.Colors.background
        tableview.separatorStyle = .none
        tableview.sectionHeaderTopPadding = 0
        tableview.contentInset.bottom = 80
        buildHeader()
        buildAddButton()
        NotificationCenter.default.addObserver(self, selector: #selector(calendarStoreChanged),
                                                 name: .EKEventStoreChanged, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        Task {
            await loadCalendarConnection()
            await syncCalendarIfConnected()
            await loadTasks()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func calendarStoreChanged() {
        Task {
            await syncCalendarIfConnected()
            await loadTasks()
        }
    }

    private func loadCalendarConnection() async {
        guard let uid = Auth.auth().currentUser?.uid,
              let profile = try? await userRepository.fetchProfile(uid: uid) else { return }
        calendarConnected = profile.connections.calendarConnected
    }

    // The tab opening and a calendar change can fire together; overlapping syncs made duplicate tasks.
    private var isSyncing = false

    private func syncCalendarIfConnected() async {
        guard calendarConnected, !isSyncing, let uid = Auth.auth().currentUser?.uid else { return }
        isSyncing = true
        defer { isSyncing = false }
        await calendarSyncService.sync(uid: uid)
    }

    private func loadTasks() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        if let tasks = try? await taskRepository.fetchTasks(uid: uid) {
            taskList = tasks.filter { $0.dismissed != true }
            reloadList()
            await saveTaskStats()
        }
    }

    private func sortTasks() {
        taskList.sort { first, second in
            if first.completed != second.completed {
                return !first.completed
            }
            guard let firstDate = first.dueDate?.dateValue() else { return false }
            guard let secondDate = second.dueDate?.dateValue() else { return true }
            return firstDate < secondDate
        }
    }

    // MARK: Layout

    private func buildHeader() {
        let title = UILabel()
        title.text = "Tasks"
        title.font = .systemFont(ofSize: 28, weight: .bold)
        title.textColor = Theme.Colors.text
        progressLabel.font = Theme.Fonts.body(size: 15)
        progressLabel.textColor = Theme.Colors.secondaryText
        progressBar.progressTintColor = Theme.Colors.primaryTeal
        progressBar.trackTintColor = Theme.Colors.primaryTeal.withAlphaComponent(0.15)
        progressBar.layer.cornerRadius = 3
        progressBar.clipsToBounds = true
        progressBar.heightAnchor.constraint(equalToConstant: 6).isActive = true

        let stack = UIStackView(arrangedSubviews: [title, progressLabel, progressBar])
        stack.axis = .vertical
        stack.spacing = 6
        stack.setCustomSpacing(10, after: progressLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let header = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 112))
        header.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: header.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -24),
        ])
        tableview.tableHeaderView = header
    }

    // Round teal + in the bottom right, floating above the list and the tab bar.
    private func buildAddButton() {
        var config = UIButton.Configuration.filled()
        config.image = UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .bold))
        config.baseBackgroundColor = Theme.Colors.primaryTeal
        config.baseForegroundColor = .white
        config.cornerStyle = .capsule
        let button = UIButton(configuration: config, primaryAction: UIAction { [weak self] _ in
            self?.performSegue(withIdentifier: "AddTaskSegue", sender: nil)
        })
        button.accessibilityLabel = "Add task"
        button.layer.shadowColor = UIColor.black.cgColor
        button.layer.shadowOpacity = 0.2
        button.layer.shadowRadius = 8
        button.layer.shadowOffset = CGSize(width: 0, height: 4)
        button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(button)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 60),
            button.heightAnchor.constraint(equalToConstant: 60),
            button.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            button.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
        ])
    }

    // MARK: Sections by day

    private func reloadList() {
        sortTasks()
        buildSections()
        let (done, total) = todayCounts()
        progressLabel.text = "\(done) of \(total) done today"
        progressBar.setProgress(total > 0 ? Float(done) / Float(total) : 0, animated: true)
        tableview.reloadData()
    }

    // taskList is already sorted (incomplete first, then by time), so grouping keeps that order.
    private func buildSections() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var overdue: [TaskItem] = [], noDate: [TaskItem] = [], completed: [TaskItem] = []
        var byDay: [Date: [TaskItem]] = [:]
        for task in taskList {
            if task.completed { completed.append(task); continue }
            guard let due = task.dueDate?.dateValue() else { noDate.append(task); continue }
            let day = calendar.startOfDay(for: due)
            if day < today {
                overdue.append(task)
            } else {
                byDay[day, default: []].append(task)
            }
        }
        var result = [(title: "Overdue", tasks: overdue)]
        for day in byDay.keys.sorted() {
            result.append((title: dayTitle(day), tasks: byDay[day]!))
        }
        result.append((title: "No date", tasks: noDate))
        result.append((title: "Completed", tasks: completed))
        sections = result.filter { !$0.tasks.isEmpty }
    }

    private func dayTitle(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return "Today" }
        if Calendar.current.isDateInTomorrow(day) { return "Tomorrow" }
        return dayFormatter.string(from: day)
    }

    // Only tasks due today count, so finishing overdue or undated tasks never fills the ring.
    private func todayCounts() -> (done: Int, total: Int) {
        let dueToday = taskList.filter { task in
            guard let due = task.dueDate?.dateValue() else { return false }
            return Calendar.current.isDateInToday(due)
        }
        return (dueToday.filter(\.completed).count, dueToday.count)
    }

    // Keeps the Tasks ring in sync whenever today's list or its completions change.
    private func saveTaskStats() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let (done, total) = todayCounts()
        var stats = (try? await dailyStatsRepository.fetchToday(uid: uid)) ?? DailyStats()
        stats.tasksCompleted = done
        stats.taskGoal = total
        stats.ringsClosed.tasks = total > 0 && done >= total
        await dailyStatsRepository.closeRingsAndAwardBonus(uid: uid, stats: &stats)
    }

    // MARK: Table

    func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].tasks.count
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let label = UILabel()
        label.text = sections[section].title
        label.font = Theme.Fonts.bold(size: 17)
        label.textColor = sections[section].title == "Overdue" ? .systemRed : Theme.Colors.text
        label.translatesAutoresizingMaskIntoConstraints = false
        let header = UIView()
        header.backgroundColor = Theme.Colors.background
        header.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 24),
            label.topAnchor.constraint(equalTo: header.topAnchor, constant: 14),
            label.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -6),
        ])
        return header
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TaskCardCell.identifier, for: indexPath) as! TaskCardCell
        cell.configure(with: sections[indexPath.section].tasks[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        toggleTask(at: indexPath)
    }

    func tableView(_ tableView: UITableView, leadingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let completed = sections[indexPath.section].tasks[indexPath.row].completed
        let action = UIContextualAction(style: .normal, title: completed ? "Undo" : "Done") { [weak self] _, _, done in
            self?.toggleTask(at: indexPath)
            done(true)
        }
        action.image = UIImage(systemName: completed ? "arrow.uturn.backward" : "checkmark")
        action.backgroundColor = completed ? .systemGray : Theme.Colors.primaryTeal
        return UISwipeActionsConfiguration(actions: [action])
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let action = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, done in
            self?.deleteTask(at: indexPath)
            done(true)
        }
        action.image = UIImage(systemName: "trash")
        return UISwipeActionsConfiguration(actions: [action])
    }

    // MARK: Actions

    private func toggleTask(at indexPath: IndexPath) {
        let tapped = sections[indexPath.section].tasks[indexPath.row]
        guard let index = taskList.firstIndex(where: { $0.id == tapped.id }) else { return }
        let wasCompleted = taskList[index].completed
        taskList[index].completed.toggle()
        // completedAt lets the ring count only tasks finished today.
        taskList[index].completedAt = wasCompleted ? nil : Timestamp()
        let task = taskList[index]

        if task.completed { celebrate(task, at: indexPath) }
        reloadList()

        guard let uid = Auth.auth().currentUser?.uid else { return }

        Task {
            do {
                try await taskRepository.updateTask(uid: uid, task: task)
                try await petRepository.addPoints(uid: uid, task.completed ? task.pointsAwarded : -task.pointsAwarded)
                await saveTaskStats()
            } catch {
                print("Error updating task or pet: \(error)")
            }
        }
    }

    // Haptic plus a "+10 pts" label that floats up off the card and fades.
    private func celebrate(_ task: TaskItem, at indexPath: IndexPath) {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        let rect = tableview.convert(tableview.rectForRow(at: indexPath), to: view)
        let pop = UILabel()
        pop.text = "+\(task.pointsAwarded) pts"
        pop.font = Theme.Fonts.bold(size: 18)
        pop.textColor = Theme.Colors.primaryTeal
        pop.sizeToFit()
        pop.center = CGPoint(x: rect.maxX - 70, y: rect.midY)
        view.addSubview(pop)
        UIView.animate(withDuration: 0.8, delay: 0, options: .curveEaseOut) {
            pop.center.y -= 40
            pop.alpha = 0
        } completion: { _ in
            pop.removeFromSuperview()
        }
    }

    private func deleteTask(at indexPath: IndexPath) {
        let task = sections[indexPath.section].tasks[indexPath.row]
        taskList.removeAll { $0.id == task.id }
        reloadList()
        guard let uid = Auth.auth().currentUser?.uid, let taskId = task.id else { return }
        Task {
            if task.source == "calendar" {
                var hidden = task
                hidden.dismissed = true
                try? await taskRepository.updateTask(uid: uid, task: hidden)
            } else {
                try? await taskRepository.deleteTask(uid: uid, taskId: taskId)
            }
            await saveTaskStats()
        }
    }

    func addTask(newTask: TaskItem) {
        taskList.append(newTask)
        reloadList()
        guard let uid = Auth.auth().currentUser?.uid else { return }
            Task {
                try? await taskRepository.addTask(uid: uid, task: newTask)
                await loadTasks()
        }
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "AddTaskSegue" {
            if let destVC = segue.destination as? AddTaskViewController {
                destVC.delegate = self
            } else if let navVC = segue.destination as? UINavigationController,
                      let destVC = navVC.topViewController as? AddTaskViewController {
                destVC.delegate = self
            }
        }
    }
}
