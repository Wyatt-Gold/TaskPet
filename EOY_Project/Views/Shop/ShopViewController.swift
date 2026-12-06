//
//  ShopViewController.swift
//  EOY_Project
//
//  Created by Taylor Johnson on 10/20/26.
//

import UIKit
import FirebaseAuth

class ShopViewController: UIViewController {

    @IBOutlet weak var pointsLabel: UILabel!
    @IBOutlet weak var foodView: UIView!
    @IBOutlet weak var waterView: UIView!
    @IBOutlet weak var soapView: UIView!
    @IBOutlet weak var foodImage: UIImageView!
    @IBOutlet weak var waterImage: UIImageView!
    @IBOutlet weak var soapImage: UIImageView!

    @IBOutlet weak var foodOwnLabel: UILabel!
    @IBOutlet weak var waterOwnLabel: UILabel!
    @IBOutlet weak var soapOwnLabel: UILabel!

    private let petRepository = PetRepository()
    private var pet = Pet()

    var foodCount: Int { pet.foodCount }
    var waterCount: Int { pet.waterCount }
    var soapCount: Int { pet.soapCount }

    var points: Int { pet.points }

    private var pointsColor: UIColor?

    override func viewDidLoad() {
        super.viewDidLoad()
        pointsColor = pointsLabel.textColor

        pointsLabel.layer.cornerRadius = 25
        pointsLabel.layer.masksToBounds = true

        foodView.layer.cornerRadius = 10
        foodView.layer.masksToBounds = true
        waterView.layer.cornerRadius = 10
        waterView.layer.masksToBounds = true
        soapView.layer.cornerRadius = 10
        soapView.layer.masksToBounds = true

        foodImage.layer.cornerRadius = 15
        foodImage.layer.masksToBounds = true
        waterImage.layer.cornerRadius = 15
        waterImage.layer.masksToBounds = true
        soapImage.layer.cornerRadius = 15
        soapImage.layer.masksToBounds = true

        refreshLabels()
        Task { await loadPet() }
    }

    private func loadPet() async {
        guard let uid = Auth.auth().currentUser?.uid,
              let fetched = try? await petRepository.fetchPet(uid: uid) else { return }
        pet = fetched
        refreshLabels()
    }

    private func refreshLabels() {
        pointsLabel.text = "\(points) points"
        pointsLabel.textColor = points < 0 ? .systemRed : pointsColor
        foodOwnLabel.text = "Currently own: \(foodCount)"
        waterOwnLabel.text = "Currently own: \(waterCount)"
        soapOwnLabel.text = "Currently own: \(soapCount)"
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        Task {
            await loadPet()
        }
    }
    
    @IBAction func foodBuyButtonPressed(_ sender: Any) {
        let controller = UIAlertController(
            title: "Buy Food?",
            message: "Spend 30 points to get one food portion?",
            preferredStyle: .alert)

        let yesAction = UIAlertAction(title: "Yes", style: .default) { alert in
            self.purchase(item: "foodCount", cost: 30)
        }
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
        
        controller.addAction(yesAction)
        controller.addAction(cancelAction)
        
        present(controller, animated: true)
    }
    
    @IBAction func waterBuyButtonPressed(_ sender: Any) {
        let controller = UIAlertController(
            title: "Buy Water?",
            message: "Spend 10 points to get one water?",
            preferredStyle: .alert)

        let yesAction = UIAlertAction(title: "Yes", style: .default) { alert in
            self.purchase(item: "waterCount", cost: 10)
        }
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
        
        controller.addAction(yesAction)
        controller.addAction(cancelAction)
        
        present(controller, animated: true)
    }
    
    @IBAction func soapBuyButtonPressed(_ sender: Any) {
        let controller = UIAlertController(
            title: "Buy Soap?",
            message: "Spend 20 points to get a soap bar?",
            preferredStyle: .alert)

        let yesAction = UIAlertAction(title: "Yes", style: .default) { alert in
            self.purchase(item: "soapCount", cost: 20)
        }
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
        
        controller.addAction(yesAction)
        controller.addAction(cancelAction)
        
        present(controller, animated: true)
    }
    
    private func purchase(item: String, cost: Int) {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        Task {
            do {
                try await petRepository.buy(uid: uid, item: item, cost: cost)
            } catch let error as NSError where error.domain == PetRepository.notEnoughPoints.domain
                                            && error.code == PetRepository.notEnoughPoints.code {
                makePopup()
            } catch {
                print("Purchase failed: \(error)")
            }
            await loadPet()
        }
    }

    func makePopup() {
        let controller = UIAlertController(
            title: "Not enough points.",
            message: "Go do some tasks!",
            preferredStyle: .alert)
        
        let okAction = UIAlertAction(title: "OK", style: .default)
        
        controller.addAction(okAction)
        
        present(controller, animated: true)
    }
    
}
