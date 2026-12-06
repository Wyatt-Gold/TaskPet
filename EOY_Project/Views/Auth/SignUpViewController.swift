import UIKit

class SignUpViewController: UIViewController, UITextFieldDelegate {
    @IBOutlet weak var displayNameField: UITextField!
    @IBOutlet weak var emailField: UITextField!
    @IBOutlet weak var passwordField: UITextField!
    @IBOutlet weak var confirmPasswordField: UITextField!
    @IBOutlet weak var errorLabel: UILabel!
    @IBOutlet weak var signUpButton: UIButton!
    @IBOutlet weak var activityIndicator: UIActivityIndicatorView!

    private let viewModel = AuthViewModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        [displayNameField, emailField, passwordField, confirmPasswordField].forEach { Theme.style(input: $0) }
        passwordField.isSecureTextEntry = true
        confirmPasswordField.isSecureTextEntry = true
        Theme.style(primaryButton: signUpButton)
        errorLabel.isHidden = true
        activityIndicator.hidesWhenStopped = true
        activityIndicator.stopAnimating()

        let tap = UITapGestureRecognizer(target: view, action: #selector(UIView.endEditing(_:)))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
        for field in orderedFields {
            field.delegate = self
            field.returnKeyType = .next
        }
        confirmPasswordField.returnKeyType = .go

        displayNameField.addAction(UIAction { [weak self] _ in
            guard let field = self?.displayNameField, let text = field.text, text.count > 20 else { return }
            field.text = String(text.prefix(20))
        }, for: .editingChanged)

        bindViewModel()
    }

    private var orderedFields: [UITextField] {
        [displayNameField, emailField, passwordField, confirmPasswordField]
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if let index = orderedFields.firstIndex(of: textField), index + 1 < orderedFields.count {
            orderedFields[index + 1].becomeFirstResponder()
        } else {
            textField.resignFirstResponder()
            signUpTapped(signUpButton)
        }
        return true
    }

    private func bindViewModel() {
        viewModel.onLoadingChange = { [weak self] isLoading in
            self?.signUpButton.isEnabled = !isLoading
            isLoading ? self?.activityIndicator.startAnimating() : self?.activityIndicator.stopAnimating()
        }
        viewModel.onError = { [weak self] message in
            self?.errorLabel.text = message
            self?.errorLabel.isHidden = false
        }
        viewModel.onSignUpSuccess = { [weak self] in
            let next = self?.storyboard?.instantiateViewController(withIdentifier: "ConnectCalendar")
            next?.modalPresentationStyle = .fullScreen
            self?.present(next!, animated: true)
        }
    }

    @IBAction func signUpTapped(_ sender: UIButton) {
        errorLabel.isHidden = true
        let name = (displayNameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return showError("Enter your name.")
        }
        guard let email = emailField.text, email.contains("@"), email.contains(".") else {
            return showError("Enter a valid email address.")
        }
        guard let password = passwordField.text, password.count >= 6 else {
            return showError("Password must be at least 6 characters.")
        }
        guard password == confirmPasswordField.text else {
            return showError("Passwords don't match.")
        }
        Task { await viewModel.signUp(displayName: name, email: email, password: password) }
    }

    @IBAction func backTapped(_ sender: UIButton) {
        dismiss(animated: true)
    }

    private func showError(_ message: String) {
        errorLabel.text = message
        errorLabel.isHidden = false
    }
}
