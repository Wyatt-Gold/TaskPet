import UIKit
import EventKit
import PhotosUI
import FirebaseAuth

class SettingsViewController: UIViewController {
    @IBOutlet weak var avatarImageView: UIImageView!
    @IBOutlet weak var usernameField: UITextField!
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

    override func viewDidLoad() {
        super.viewDidLoad()
        avatarImageView.isUserInteractionEnabled = true
        avatarImageView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(avatarTapped)))
        avatarImageView.isAccessibilityElement = true
        avatarImageView.accessibilityLabel = "Profile picture"
        avatarImageView.accessibilityHint = "Double tap to choose a photo"
        avatarImageView.accessibilityTraits = .button
        Theme.style(input: usernameField)
        Theme.style(primaryButton: dogButton)
        Theme.style(primaryButton: catButton)
        Task { await loadData() }
    }

    private func loadData() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        if let profile = try? await userRepository.fetchProfile(uid: uid) {
            usernameField.text = profile.displayName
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
            updateAvatar()
        }
    }

    private func updateAvatar() {
        let symbolName = pet.type == "cat" ? "cat.fill" : "dog.fill"
        avatarImageView.image = profileImage ?? UIImage(systemName: symbolName)
        dogButton.isSelected = pet.type != "cat"
        catButton.isSelected = pet.type == "cat"
        dogButton.alpha = pet.type == "cat" ? 0.5 : 1.0
        catButton.alpha = pet.type == "cat" ? 1.0 : 0.5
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

    @IBAction func saveUsernameTapped(_ sender: Any) {
        guard let uid = Auth.auth().currentUser?.uid,
              let name = usernameField.text, !name.isEmpty else { return }
        Task { try? await userRepository.updateProfile(uid: uid, displayName: name) }
    }

    @IBAction func dogTapped(_ sender: Any) {
        selectPetType("dog")
    }

    @IBAction func catTapped(_ sender: Any) {
        selectPetType("cat")
    }

    private func selectPetType(_ type: String) {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        pet.type = type
        updateAvatar()
        let pet = self.pet
        Task { try? await petRepository.updatePet(uid: uid, pet: pet) }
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
