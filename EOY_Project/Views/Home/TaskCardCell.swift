import UIKit
import FirebaseFirestore

// A task shown as a rounded white card: checkbox, title, time + priority pill, and points badge.
final class TaskCardCell: UITableViewCell {
    static let identifier = "TaskCardCell"

    let card = UIView()
    private let checkbox = UIImageView()
    private let titleLabel = UILabel()
    private let timeLabel = UILabel()
    private let priorityLabel = PaddedLabel()
    private let pointsLabel = PaddedLabel()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter
    }()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none

        card.backgroundColor = .systemBackground
        card.layer.cornerRadius = 18
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        checkbox.tintColor = Theme.Colors.primaryTeal
        checkbox.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 24)
        checkbox.setContentHuggingPriority(.required, for: .horizontal)

        titleLabel.font = Theme.Fonts.bold(size: 16)
        titleLabel.textColor = Theme.Colors.text
        titleLabel.numberOfLines = 2
        timeLabel.font = Theme.Fonts.body(size: 14)
        timeLabel.textColor = Theme.Colors.secondaryText
        priorityLabel.font = Theme.Fonts.bold(size: 12)
        pointsLabel.font = Theme.Fonts.bold(size: 14)
        pointsLabel.textColor = Theme.Colors.primaryTeal
        pointsLabel.backgroundColor = Theme.Colors.primaryTeal.withAlphaComponent(0.12)
        pointsLabel.setContentHuggingPriority(.required, for: .horizontal)
        pointsLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let meta = UIStackView(arrangedSubviews: [timeLabel, priorityLabel, UIView()])
        meta.spacing = 8
        meta.alignment = .center
        let text = UIStackView(arrangedSubviews: [titleLabel, meta])
        text.axis = .vertical
        text.spacing = 6
        let row = UIStackView(arrangedSubviews: [checkbox, text, pointsLabel])
        row.spacing = 14
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 5),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -5),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with task: TaskItem) {
        checkbox.image = UIImage(systemName: task.completed ? "checkmark.circle.fill" : "circle")

        var attrs: [NSAttributedString.Key: Any] = [:]
        if task.completed { attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        titleLabel.attributedText = NSAttributedString(string: task.title, attributes: attrs)

        timeLabel.text = task.dueDate.map { Self.timeFormatter.string(from: $0.dateValue()) }
        timeLabel.isHidden = task.dueDate == nil

        let color: UIColor = switch task.priority {
        case "high": .systemRed
        case "medium": .systemOrange
        default: .systemGreen
        }
        priorityLabel.text = task.priority.capitalized
        priorityLabel.textColor = color
        priorityLabel.backgroundColor = color.withAlphaComponent(0.15)

        pointsLabel.text = "+\(task.pointsAwarded)"
        card.alpha = task.completed ? 0.55 : 1
    }
}

// Small rounded pill label with padding around the text.
final class PaddedLabel: UILabel {
    private let insets = UIEdgeInsets(top: 3, left: 8, bottom: 3, right: 8)

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 9
        layer.masksToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: insets)) }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }
}
