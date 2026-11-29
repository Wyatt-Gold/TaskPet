import UIKit
import EventKit
import FirebaseAuth

class ConnectCalendarViewController: UIViewController {
    @IBOutlet weak var circleView: UIView!
    @IBOutlet weak var allowButton: UIButton!
    @IBOutlet weak var notNowButton: UIButton!

    private let userRepository = UserRepository()
    private let eventStore = EKEventStore()

    override func viewDidLoad() {
        super.viewDidLoad()
        Theme.style(primaryButton: allowButton)
        Theme.style(primaryButton: notNowButton)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        circleView.layer.cornerRadius = circleView.bounds.height / 2
    }

    @IBAction func allowTapped(_ sender: UIButton) {
        Task {
            let granted = (try? await eventStore.requestFullAccessToEvents()) ?? false
            await saveConnection(granted)
            if granted {
                goToHome()
            } else {
                presentDeniedAlert()
            }
        }
    }

    @IBAction func notNowTapped(_ sender: UIButton) {
        Task {
            await saveConnection(false)
            goToHome()
        }
    }

    private func saveConnection(_ connected: Bool) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        var connections = (try? await userRepository.fetchProfile(uid: uid))?.connections ?? Connections()
        connections.calendarConnected = connected
        connections.calendarProvider = connected ? "apple" : nil
        try? await userRepository.updateConnections(uid: uid, connections: connections)
    }

    private func presentDeniedAlert() {
        let alert = UIAlertController(
            title: "Calendar Access Denied",
            message: "iOS only asks once. To allow it, turn on Calendars for this app in iOS Settings.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { [weak self] _ in
            self?.goToHome()
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        })
        alert.addAction(UIAlertAction(title: "Not Now", style: .cancel) { [weak self] _ in
            self?.goToHome()
        })
        present(alert, animated: true)
    }

    private func goToHome() {
        let next = storyboard!.instantiateViewController(withIdentifier: "Home")
        view.window?.rootViewController = next
    }
}
