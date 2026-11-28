//
//  PetViewController.swift
//  EOY_Project
//
//  Created by Saraya Patel on 10/21/26.
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

class PetViewController: UIViewController {

    @IBOutlet weak var petCardView: UIView!
    @IBOutlet weak var petImageView: UIImageView!
    
    @IBOutlet weak var petNameLabel: UILabel!
    @IBOutlet weak var petStatusLabel: UILabel!
    @IBOutlet weak var petDescriptionLabel: UILabel!
    
    @IBOutlet weak var happinessProgressView: UIProgressView!
    @IBOutlet weak var energyProgressView: UIProgressView!
    @IBOutlet weak var cleanlinessProgressView: UIProgressView!
    
    @IBOutlet weak var happinessLabel: UILabel!
    @IBOutlet weak var energyLabel: UILabel!
    @IBOutlet weak var cleanlinessLabel: UILabel!
    
    @IBOutlet weak var walkButton: UIButton!
    @IBOutlet weak var bathButton: UIButton!
    @IBOutlet weak var todayTasksLabel: UILabel!
    @IBOutlet weak var dayLabel: UILabel!
    
    var happiness: Float = 0.80
    var energy: Float = 0.60
    var cleanliness: Float = 0.40

    private let petRepository = PetRepository()
    private let taskRepository = TaskRepository()
    private let todayTable = UITableView()
    private let emptyLabel = UILabel()
    private var todayTasks: [TaskItem] = []
    private var petName = "Biscuit"

    override func viewDidLoad() {
        super.viewDidLoad()
        petCardView.layer.cornerRadius = 18
        petCardView.layer.masksToBounds = true

        petImageView.layer.cornerRadius = 55
        petImageView.layer.masksToBounds = true

        walkButton.layer.cornerRadius = 14
        bathButton.layer.cornerRadius = 14

        applyStats()
        buildTodayList()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        Task {
            await loadPet()
            await loadTodayTasks()
        }
    }

    private func loadPet() async {
        guard let uid = Auth.auth().currentUser?.uid,
              let pet = try? await petRepository.fetchPet(uid: uid) else { return }
        petName = pet.name
        happiness = Float(pet.happiness) / 100
        energy = Float(pet.energy) / 100
        cleanliness = Float(pet.cleanliness) / 100
        petImageView.image = UIImage(systemName: pet.type == "cat" ? "cat.fill" : "dog.fill")
        applyStats()
    }

    private func applyStats() {
        petNameLabel.text = petName
        dayLabel.text = Date().formatted(.dateTime.weekday(.wide))

        // Mood follows the average of the three stats instead of always saying "Amazing".
        let average = (happiness + energy + cleanliness) / 3
        switch average {
        case 0.75...:
            petStatusLabel.text = "Feeling Amazing"
            petDescriptionLabel.text = "\(petName) is thriving. Keep it up!"
        case 0.5..<0.75:
            petStatusLabel.text = "Doing Okay"
            petDescriptionLabel.text = "\(petName) could use some care."
        default:
            petStatusLabel.text = "Needs Attention"
            petDescriptionLabel.text = "\(petName) needs some attention."
        }

        happinessProgressView.progress = happiness
        energyProgressView.progress = energy
        cleanlinessProgressView.progress = cleanliness

        happinessLabel.text = "\(Int(happiness * 100))%"
        energyLabel.text = "\(Int(energy * 100))%"
        cleanlinessLabel.text = "\(Int(cleanliness * 100))%"
    }

    // Today's tasks under the pet card, reusing the card cell from the Tasks tab. Scrolls if there are many.
    private func buildTodayList() {
        todayTable.register(TaskCardCell.self, forCellReuseIdentifier: TaskCardCell.identifier)
        todayTable.dataSource = self
        todayTable.delegate = self
        todayTable.backgroundColor = .clear
        todayTable.separatorStyle = .none
        todayTable.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(todayTable)

        emptyLabel.text = "Nothing due today"
        emptyLabel.font = Theme.Fonts.body(size: 15)
        emptyLabel.textColor = Theme.Colors.secondaryText
        emptyLabel.textAlignment = .center
        todayTable.backgroundView = emptyLabel

        NSLayoutConstraint.activate([
            todayTable.topAnchor.constraint(equalTo: todayTasksLabel.bottomAnchor, constant: 4),
            todayTable.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 5),
            todayTable.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -15),
            todayTable.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])
    }

    private func loadTodayTasks() async {
        guard let uid = Auth.auth().currentUser?.uid,
              let tasks = try? await taskRepository.fetchTasks(uid: uid) else { return }
        // Due today, unfinished first, then by time.
        todayTasks = tasks
            .filter { $0.dueDate.map { Calendar.current.isDateInToday($0.dateValue()) } ?? false }
            .sorted { ($0.completed ? 1 : 0, $0.dueDate!.dateValue()) < ($1.completed ? 1 : 0, $1.dueDate!.dateValue()) }
        emptyLabel.isHidden = !todayTasks.isEmpty
        todayTable.reloadData()
    }

    @IBAction func walkButtonPressed(_ sender: Any) {
        // Navigation is handled by the storyboard segue
    }

    @IBAction func bathButtonPressed(_ sender: Any) {
        // Navigation is handled by the storyboard segue
    }
}

extension PetViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        todayTasks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TaskCardCell.identifier, for: indexPath) as! TaskCardCell
        cell.configure(with: todayTasks[indexPath.row])
        return cell
    }

    // Tapping a task jumps to the Tasks tab, where it can be checked off.
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tabBarController?.selectedIndex = 1
    }
}
