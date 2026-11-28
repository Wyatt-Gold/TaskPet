import UIKit
import FirebaseAuth

class RingsViewController: UIViewController {
    @IBOutlet weak var walkRingView: CircularProgressView!
    @IBOutlet weak var tasksRingView: CircularProgressView!
    @IBOutlet weak var careRingView: CircularProgressView!

    private let dailyStatsRepository = DailyStatsRepository()
    private let petRepository = PetRepository()

    private let centerIcon = UIImageView()
    private let centerLabel = UILabel()
    private lazy var walkCard = StatCard(symbol: "figure.walk", title: "Walk", color: Theme.Colors.primaryTeal)
    private lazy var tasksCard = StatCard(symbol: "checklist", title: "Tasks", color: .systemOrange)
    private lazy var careCard = StatCard(symbol: "bathtub.fill", title: "Care", color: .systemBlue)

    override func viewDidLoad() {
        super.viewDidLoad()
        walkRingView.ringColor = Theme.Colors.primaryTeal
        tasksRingView.ringColor = .systemOrange
        careRingView.ringColor = .systemBlue
        for ring in [walkRingView!, tasksRingView!, careRingView!] {
            ring.lineWidth = 24
            ring.trackColor = ring.ringColor.withAlphaComponent(0.18)
        }
        buildLayout()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        Task { await loadRings() }
    }

    private func buildLayout() {
        guard let ringBox = walkRingView.superview,
              let stack = ringBox.superview as? UIStackView else { return }

        // Rings sit in a white card, like the pet card on Home.
        ringBox.backgroundColor = .systemBackground
        ringBox.layer.cornerRadius = 24

        let subtitle = UILabel()
        subtitle.text = "Close all 3 rings to earn \(DailyStatsRepository.dailyBonusPoints) bonus points"
        subtitle.font = Theme.Fonts.body(size: 15)
        subtitle.textColor = Theme.Colors.secondaryText
        subtitle.numberOfLines = 0
        stack.insertArrangedSubview(subtitle, at: 1)
        stack.setCustomSpacing(4, after: stack.arrangedSubviews[0])

        // Pet icon and overall percent in the middle of the rings.
        centerIcon.tintColor = Theme.Colors.primaryTeal
        centerIcon.contentMode = .scaleAspectFit
        centerIcon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 22)
        centerIcon.image = UIImage(systemName: "dog.fill")
        centerLabel.font = Theme.Fonts.bold(size: 17)
        centerLabel.textColor = Theme.Colors.text
        centerLabel.text = "0%"
        let center = UIStackView(arrangedSubviews: [centerIcon, centerLabel])
        center.axis = .vertical
        center.alignment = .center
        center.spacing = 2
        center.translatesAutoresizingMaskIntoConstraints = false
        ringBox.addSubview(center)
        NSLayoutConstraint.activate([
            center.centerXAnchor.constraint(equalTo: ringBox.centerXAnchor),
            center.centerYAnchor.constraint(equalTo: ringBox.centerYAnchor),
        ])

        let cards = UIStackView(arrangedSubviews: [walkCard, tasksCard, careCard])
        cards.axis = .vertical
        cards.spacing = 12
        stack.addArrangedSubview(cards)
    }

    private func loadRings() async {
        guard let uid = Auth.auth().currentUser?.uid,
              let stats = try? await dailyStatsRepository.fetchToday(uid: uid) else { return }
        let pet = (try? await petRepository.fetchPet(uid: uid)) ?? Pet()

        let walkProgress = stats.stepGoal > 0 ? min(CGFloat(stats.steps) / CGFloat(stats.stepGoal), 1) : 0
        let tasksProgress = stats.taskGoal > 0 ? min(CGFloat(stats.tasksCompleted) / CGFloat(stats.taskGoal), 1) : 0
        let careProgress: CGFloat = stats.ringsClosed.care ? 1 : 0

        walkRingView.setProgress(walkProgress, animated: true)
        tasksRingView.setProgress(tasksProgress, animated: true)
        careRingView.setProgress(careProgress, animated: true)

        let allClosed = stats.ringsClosed.walk && stats.ringsClosed.tasks && stats.ringsClosed.care
        let overall = Int((walkProgress + tasksProgress + careProgress) / 3 * 100)
        centerIcon.image = UIImage(systemName: pet.type == "cat" ? "cat.fill" : "dog.fill")
        centerLabel.text = allClosed ? "Done!" : "\(overall)%"

        walkCard.update(detail: "\(stats.steps.formatted()) / \(stats.stepGoal.formatted()) steps",
                        progress: walkProgress, closed: stats.ringsClosed.walk)
        tasksCard.update(detail: "\(stats.tasksCompleted) / \(stats.taskGoal) tasks",
                         progress: tasksProgress, closed: stats.ringsClosed.tasks)
        careCard.update(detail: stats.ringsClosed.care ? "Bath done" : "Give \(pet.name) a bath",
                        progress: careProgress, closed: stats.ringsClosed.care)
    }
}

// One white card per ring: icon, title, detail line, thin progress bar, and a checkmark once closed.
private final class StatCard: UIView {
    private let detailLabel = UILabel()
    private let bar = UIProgressView(progressViewStyle: .bar)
    private let check = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))

    init(symbol: String, title: String, color: UIColor) {
        super.init(frame: .zero)
        backgroundColor = .systemBackground
        layer.cornerRadius = 18

        let icon = UIImageView(image: UIImage(systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)))
        icon.tintColor = color
        icon.contentMode = .center
        icon.backgroundColor = color.withAlphaComponent(0.15)
        icon.layer.cornerRadius = 22
        icon.widthAnchor.constraint(equalToConstant: 44).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = Theme.Fonts.bold(size: 17)
        titleLabel.textColor = Theme.Colors.text
        detailLabel.font = Theme.Fonts.body(size: 14)
        detailLabel.textColor = Theme.Colors.secondaryText
        bar.progressTintColor = color
        bar.trackTintColor = color.withAlphaComponent(0.15)
        bar.layer.cornerRadius = 2
        bar.clipsToBounds = true

        let text = UIStackView(arrangedSubviews: [titleLabel, detailLabel, bar])
        text.axis = .vertical
        text.spacing = 4
        text.setCustomSpacing(8, after: detailLabel)

        check.tintColor = color
        check.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 22)
        check.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [icon, text, check])
        row.alignment = .center
        row.spacing = 14
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
        ])
        update(detail: " ", progress: 0, closed: false)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(detail: String, progress: CGFloat, closed: Bool) {
        detailLabel.text = detail
        bar.setProgress(Float(progress), animated: true)
        // alpha instead of isHidden so the row layout does not jump when it appears.
        check.alpha = closed ? 1 : 0
    }
}
