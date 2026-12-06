import UIKit
import EventKit
import PhotosUI
import FirebaseAuth

class SettingsViewController: UIViewController {
    @IBOutlet weak var avatarImageView: UIImageView!
    @IBOutlet weak var dogButton: UIButton!
    @IBOutlet weak var catButton: UIButton!
    @IBOutlet weak var darkModeSwitch: UISwitch!
    @IBOutlet weak var calendarSyncSwitch: UISwitch!

    private let userRepository = UserRepository()
    private let petRepository = PetRepository()
    private let eventStore = EKEventStore()
    private var pet = Pet()
    private var settings = UserSettings()
    private var connections = Connections()
    private var profileImage: UIImage?  // already cropped to a circle for display
    private var displayName = ""
    private let nameLabel = UILabel()
    private let emailLabel = UILabel()
    private let petNameLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        avatarImageView.isUserInteractionEnabled = true
        avatarImageView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(avatarTapped)))
        avatarImageView.isAccessibilityElement = true
        avatarImageView.accessibilityLabel = "Profile picture"
        avatarImageView.accessibilityHint = "Double tap to choose a photo"
        avatarImageView.accessibilityTraits = .button
        styleAvatar()
        addSignOutButton()
        buildProfileHeader()
        buildPetNameRow()
        stylePetCard(dogButton, title: "Dog", symbol: "dog.fill")
        stylePetCard(catButton, title: "Cat", symbol: "cat.fill")
        Task { await loadData() }
    }

    private func loadData() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        if let profile = try? await userRepository.fetchProfile(uid: uid) {
            displayName = profile.displayName
            nameLabel.text = profile.displayName
            emailLabel.text = profile.email
            settings = profile.settings
            darkModeSwitch.isOn = settings.darkMode
            connections = profile.connections
            calendarSyncSwitch.isOn = connections.calendarConnected
            if let photoURL = profile.photoURL {
                // Separate task so a slow image download does not hold up the rest.
                Task {
                    guard let image = await ProfilePhotoService.fetch(photoURL) else { return }
                    profileImage = ProfilePhotoService.square(image, circular: true)
                    updateAvatar()
                }
            }
        }
        if let fetched = try? await petRepository.fetchPet(uid: uid) {
            pet = fetched
            petNameLabel.text = fetched.name
            updateAvatar()
        }
    }

    // Circle outline plus a pencil badge so it is clear the avatar can be tapped to edit.
    private func styleAvatar() {
        avatarImageView.layer.cornerRadius = 40
        avatarImageView.layer.borderWidth = 3
        avatarImageView.layer.borderColor = Theme.Colors.primaryTeal.cgColor
        avatarImageView.backgroundColor = .secondarySystemBackground

        let badge = UIImageView(image: UIImage(systemName: "pencil",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)))
        badge.tintColor = .white
        badge.backgroundColor = Theme.Colors.primaryTeal
        badge.contentMode = .center
        badge.layer.cornerRadius = 13
        badge.layer.borderWidth = 2
        badge.layer.borderColor = Theme.Colors.background.cgColor
        // CGColors do not follow light/dark changes on their own.
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (vc: SettingsViewController, _) in
            vc.avatarImageView.layer.borderColor = Theme.Colors.primaryTeal.cgColor
            badge.layer.borderColor = Theme.Colors.background.cgColor
        }
        badge.isUserInteractionEnabled = true
        badge.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(avatarTapped)))
        badge.isAccessibilityElement = false
        badge.translatesAutoresizingMaskIntoConstraints = false

        // The settings stack stretches its rows to full width, which would turn the circle into a pill.
        // Wrap the avatar in a full-width container and center it there instead.
        guard let stack = avatarImageView.superview as? UIStackView,
              let index = stack.arrangedSubviews.firstIndex(of: avatarImageView) else { return }
        let container = UIView()
        stack.insertArrangedSubview(container, at: index)
        container.addSubview(avatarImageView)
        // Badge lives in the container, since the avatar clips its own subviews to the circle.
        container.addSubview(badge)
        NSLayoutConstraint.activate([
            avatarImageView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            avatarImageView.topAnchor.constraint(equalTo: container.topAnchor),
            avatarImageView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            badge.widthAnchor.constraint(equalToConstant: 26),
            badge.heightAnchor.constraint(equalToConstant: 26),
            badge.trailingAnchor.constraint(equalTo: avatarImageView.trailingAnchor, constant: 2),
            badge.bottomAnchor.constraint(equalTo: avatarImageView.bottomAnchor, constant: 2),
        ])
    }

    private func updateAvatar() {
        let symbolName = pet.type == "cat" ? "cat.fill" : "dog.fill"
        // Photo fills the circle; the fallback symbol sits inset so it does not touch the outline.
        avatarImageView.contentMode = profileImage == nil ? .center : .scaleAspectFill
        avatarImageView.image = profileImage ?? UIImage(systemName: symbolName,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 34))
        dogButton.isSelected = pet.type != "cat"
        catButton.isSelected = pet.type == "cat"
    }

    // Capsule button in the top-right, lined up with the "Settings" title.
    private func addSignOutButton() {
        guard let stack = view.subviews.compactMap({ $0 as? UIStackView }).first,
              let title = stack.arrangedSubviews.first else { return }
        var config = UIButton.Configuration.tinted()
        config.title = "Sign Out"
        config.image = UIImage(systemName: "rectangle.portrait.and.arrow.right")
        config.imagePadding = 6
        config.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        config.cornerStyle = .capsule
        config.baseBackgroundColor = Theme.Colors.primaryTeal
        config.baseForegroundColor = Theme.Colors.primaryTeal
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var attrs = attrs
            attrs.font = Theme.Fonts.bold(size: 15)
            return attrs
        }
        let button = UIButton(configuration: config, primaryAction: UIAction { [weak self] _ in self?.signOut() })
        button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(button)
        NSLayoutConstraint.activate([
            button.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            button.trailingAnchor.constraint(equalTo: stack.trailingAnchor),
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: Theme.Metrics.minTouchTarget),
        ])
    }

    private func signOut() {
        try? AuthViewModel().signOut()
        view.window?.overrideUserInterfaceStyle = .light
        let login = storyboard!.instantiateViewController(withIdentifier: "Login")
        view.window?.rootViewController = login
    }

    // Selected card is teal with a checkmark; the other is a plain white card with a thin border.
    private func stylePetCard(_ button: UIButton, title: String, symbol: String) {
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 34))
        config.imagePlacement = .top
        config.imagePadding = 8
        config.title = title
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var attrs = attrs
            attrs.font = Theme.Fonts.bold(size: 17)
            return attrs
        }
        config.background.cornerRadius = Theme.Metrics.buttonCornerRadius
        config.background.strokeWidth = 1.5
        button.configuration = config

        let check = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
        check.tintColor = .white
        check.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(check)
        NSLayoutConstraint.activate([
            check.topAnchor.constraint(equalTo: button.topAnchor, constant: 10),
            check.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 10),
        ])

        button.configurationUpdateHandler = { button in
            let selected = button.isSelected
            button.configuration?.baseForegroundColor = selected ? .white : Theme.Colors.text
            button.configuration?.imageColorTransformer = UIConfigurationColorTransformer { _ in
                selected ? .white : Theme.Colors.primaryTeal
            }
            button.configuration?.background.backgroundColor = selected ? Theme.Colors.primaryTeal : .systemBackground
            button.configuration?.background.strokeColor = selected ? .clear : .separator
            check.isHidden = !selected
        }
    }

    @objc private func avatarTapped() {
        var config = PHPickerConfiguration()
        config.filter = .images
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    private func setProfilePhoto(_ image: UIImage) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let previous = profileImage
        let square = ProfilePhotoService.square(image)
        profileImage = ProfilePhotoService.square(square, circular: true)
        updateAvatar()
        do {
            let photoURL = try await ProfilePhotoService.upload(square)
            try await userRepository.updatePhotoURL(uid: uid, photoURL: photoURL)
        } catch {
            profileImage = previous
            updateAvatar()
            let alert = UIAlertController(
                title: "Upload Failed",
                message: "Your profile picture could not be saved. Please try again.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
        }
    }

    // MARK: Names

    // Centered name with a pencil, and the email underneath, right below the avatar.
    private func buildProfileHeader() {
        guard let container = avatarImageView.superview,
              let stack = container.superview as? UIStackView,
              let index = stack.arrangedSubviews.firstIndex(of: container) else { return }
        nameLabel.font = Theme.Fonts.bold(size: 24)
        nameLabel.textColor = Theme.Colors.text
        nameLabel.adjustsFontSizeToFitWidth = true
        nameLabel.minimumScaleFactor = 0.7
        let pencil = makePencilButton(label: "Edit name") { [weak self] in self?.editDisplayName() }
        let nameRow = UIStackView(arrangedSubviews: [nameLabel, pencil])
        nameRow.spacing = 6
        nameRow.alignment = .center

        emailLabel.font = Theme.Fonts.body(size: 15)
        emailLabel.textColor = Theme.Colors.secondaryText

        let header = UIStackView(arrangedSubviews: [nameRow, emailLabel])
        header.axis = .vertical
        header.alignment = .center
        header.spacing = 0
        stack.insertArrangedSubview(header, at: index + 1)
        stack.setCustomSpacing(10, after: container)
        stack.setCustomSpacing(28, after: header)
    }

    // White card row ("Name ... Biscuit ✎") right above the Dog/Cat cards.
    private func buildPetNameRow() {
        guard let petRow = dogButton.superview,
              let stack = petRow.superview as? UIStackView,
              let index = stack.arrangedSubviews.firstIndex(of: petRow) else { return }
        if index > 0, let sectionLabel = stack.arrangedSubviews[index - 1] as? UILabel {
            sectionLabel.font = Theme.Fonts.bold(size: 13)
            sectionLabel.textColor = Theme.Colors.secondaryText
            stack.setCustomSpacing(8, after: sectionLabel)
        }

        let title = UILabel()
        title.text = "Name"
        title.font = Theme.Fonts.body(size: 17)
        title.textColor = Theme.Colors.secondaryText
        petNameLabel.font = Theme.Fonts.bold(size: 17)
        petNameLabel.textColor = Theme.Colors.text
        petNameLabel.textAlignment = .right
        let pencil = makePencilButton(label: "Edit pet name") { [weak self] in self?.editPetName() }

        let row = UIStackView(arrangedSubviews: [title, petNameLabel, pencil])
        row.spacing = 8
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        let card = UIView()
        card.backgroundColor = .systemBackground
        card.layer.cornerRadius = Theme.Metrics.buttonCornerRadius
        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
        ])
        stack.insertArrangedSubview(card, at: index)
        stack.setCustomSpacing(12, after: card)
    }

    // Small teal circle with a pencil, matching the avatar badge. 44pt tap area around a 32pt circle.
    private func makePencilButton(label: String, action: @escaping () -> Void) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.image = UIImage(systemName: "pencil",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold))
        config.baseBackgroundColor = Theme.Colors.primaryTeal.withAlphaComponent(0.15)
        config.baseForegroundColor = Theme.Colors.primaryTeal
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 9, leading: 9, bottom: 9, trailing: 9)
        config.background.backgroundInsets = NSDirectionalEdgeInsets(top: 6, leading: 6, bottom: 6, trailing: 6)
        let button = UIButton(configuration: config, primaryAction: UIAction { _ in action() })
        button.accessibilityLabel = label
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: Theme.Metrics.minTouchTarget),
            button.heightAnchor.constraint(equalToConstant: Theme.Metrics.minTouchTarget),
        ])
        return button
    }

    // Native rename popup: prefilled, Save disabled while empty, capped at 20 characters.
    private func presentRename(title: String, current: String, onSave: @escaping (String) -> Void) {
        let alert = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        let save = UIAlertAction(title: "Save", style: .default) { [weak alert] _ in
            let text = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !text.isEmpty { onSave(String(text.prefix(20))) }
        }
        alert.addTextField { field in
            field.text = current
            field.autocapitalizationType = .words
            field.clearButtonMode = .whileEditing
            field.addAction(UIAction { [weak field] _ in
                guard let field else { return }
                if let text = field.text, text.count > 20 { field.text = String(text.prefix(20)) }
                save.isEnabled = !(field.text ?? "").trimmingCharacters(in: .whitespaces).isEmpty
            }, for: .editingChanged)
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(save)
        alert.preferredAction = save
        present(alert, animated: true) {
            alert.textFields?.first?.selectAll(nil)
        }
    }

    private func editDisplayName() {
        presentRename(title: "Edit Name", current: displayName) { [weak self] name in
            guard let self, let uid = Auth.auth().currentUser?.uid else { return }
            let previous = displayName
            displayName = name
            nameLabel.text = name
            Task {
                do {
                    try await self.userRepository.updateProfile(uid: uid, displayName: name)
                } catch {
                    self.displayName = previous
                    self.nameLabel.text = previous
                    self.presentSaveFailed()
                }
            }
        }
    }

    private func editPetName() {
        presentRename(title: "Rename \(pet.name)", current: pet.name) { [weak self] name in
            guard let self, let uid = Auth.auth().currentUser?.uid else { return }
            let previous = pet.name
            pet.name = name
            petNameLabel.text = name
            Task {
                do {
                    try await self.petRepository.updateName(uid: uid, name: name)
                } catch {
                    self.pet.name = previous
                    self.petNameLabel.text = previous
                    self.presentSaveFailed()
                }
            }
        }
    }

    private func presentSaveFailed() {
        let alert = UIAlertController(title: "Couldn't Save",
                                      message: "Check your connection and try again.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    @IBAction func dogTapped(_ sender: Any) {
        selectPetType("dog")
    }

    @IBAction func catTapped(_ sender: Any) {
        selectPetType("cat")
    }

    private func selectPetType(_ type: String) {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let changed = pet.type != type
        pet.type = type
        updateAvatar()
        if changed {
            let card: UIButton = type == "cat" ? catButton : dogButton
            card.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
            UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0) {
                card.transform = .identity
            }
        }
        // Re-fetch so a stale copy (e.g. old points) never overwrites newer data.
        Task {
            guard var latest = try? await petRepository.fetchPet(uid: uid) else { return }
            latest.type = type
            try? await petRepository.updatePet(uid: uid, pet: latest)
        }
    }

    @IBAction func darkModeToggled(_ sender: UISwitch) {
        view.window?.overrideUserInterfaceStyle = sender.isOn ? .dark : .light
        guard let uid = Auth.auth().currentUser?.uid else { return }
        settings.darkMode = sender.isOn
        let settings = self.settings
        Task { try? await userRepository.updateSettings(uid: uid, settings: settings) }
    }

    @IBAction func calendarSyncToggled(_ sender: UISwitch) {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        guard sender.isOn else {
            connections.calendarConnected = false
            connections.calendarProvider = nil
            let c = connections
            Task { try? await userRepository.updateConnections(uid: uid, connections: c) }
            return
        }
        Task {
            let status = EKEventStore.authorizationStatus(for: .event)
            let granted = status == .fullAccess ? true : ((try? await eventStore.requestFullAccessToEvents()) ?? false)
            if granted {
                connections.calendarConnected = true
                connections.calendarProvider = "apple"
                try? await userRepository.updateConnections(uid: uid, connections: connections)
            } else {
                sender.setOn(false, animated: true)
                presentCalendarDeniedAlert()
            }
        }
    }

    private func presentCalendarDeniedAlert() {
        let alert = UIAlertController(
            title: "Calendar Access Needed",
            message: "Enable Calendar access for this app in iOS Settings > Privacy & Security > Calendars.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
}

extension SettingsViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider,
              provider.canLoadObject(ofClass: UIImage.self) else { return }
        provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            guard let image = object as? UIImage else { return }
            Task { @MainActor in await self?.setProfilePhoto(image) }
        }
    }
}
