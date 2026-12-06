import UIKit
import FirebaseAuth

class LoginViewController: UIViewController, UITextFieldDelegate {
    @IBOutlet weak var emailField: UITextField!
    @IBOutlet weak var passwordField: UITextField!
    @IBOutlet weak var errorLabel: UILabel!
    @IBOutlet weak var loginButton: UIButton!
    @IBOutlet weak var activityIndicator: UIActivityIndicatorView!

    private let viewModel = AuthViewModel()
    private let userRepository = UserRepository()

    override func viewDidLoad() {
        super.viewDidLoad()
        Theme.style(input: emailField)
        Theme.style(input: passwordField)
        passwordField.isSecureTextEntry = true
        Theme.style(primaryButton: loginButton)
        errorLabel.isHidden = true
        activityIndicator.hidesWhenStopped = true
        activityIndicator.stopAnimating()

        let tap = UITapGestureRecognizer(target: view, action: #selector(UIView.endEditing(_:)))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
        emailField.delegate = self
        passwordField.delegate = self
        emailField.returnKeyType = .next
        passwordField.returnKeyType = .go

        bindViewModel()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == emailField {
            passwordField.becomeFirstResponder()
        } else {
            textField.resignFirstResponder()
            loginTapped(loginButton)
        }
        return true
    }

    private func bindViewModel() {
        viewModel.onLoadingChange = { [weak self] isLoading in
            self?.loginButton.isEnabled = !isLoading
            isLoading ? self?.activityIndicator.startAnimating() : self?.activityIndicator.stopAnimating()
        }
        viewModel.onError = { [weak self] message in
            self?.errorLabel.text = message
            self?.errorLabel.isHidden = false
        }
        viewModel.onSignInSuccess = { [weak self] in
            Task { await self?.applyThemeAndGoHome() }
        }
    }

    private func applyThemeAndGoHome() async {
        var darkMode = false
        if let uid = Auth.auth().currentUser?.uid,
           let profile = try? await userRepository.fetchProfile(uid: uid) {
            darkMode = profile.settings.darkMode
        }
        view.window?.overrideUserInterfaceStyle = darkMode ? .dark : .light
        goTo(identifier: "Home")
    }

    @IBAction func loginTapped(_ sender: UIButton) {
        errorLabel.isHidden = true
        guard let email = emailField.text, !email.isEmpty,
              let password = passwordField.text, !password.isEmpty else {
            errorLabel.text = "Enter your email and password."
            errorLabel.isHidden = false
            return
        }
        Task { await viewModel.signIn(email: email, password: password) }
    }

    @IBAction func createAccountTapped(_ sender: UIButton) {
        let signUpVC = storyboard!.instantiateViewController(withIdentifier: "SignUp")
        signUpVC.modalPresentationStyle = .fullScreen
        present(signUpVC, animated: true)
    }

    private func goTo(identifier: String) {
        let next = storyboard!.instantiateViewController(withIdentifier: identifier)
        view.window?.rootViewController = next
    }
}
