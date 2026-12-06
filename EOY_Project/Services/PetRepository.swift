import FirebaseFirestore

struct PetRepository {
    private let db = Firestore.firestore()

    func fetchPet(uid: String) async throws -> Pet {
        let ref = db.collection("users").document(uid).collection("pet").document("current")
        do {
            return try await ref.getDocument(as: Pet.self)
        } catch is DecodingError {
            // Tolerate pet docs saved before a field (e.g. foodCount) existed on the
            // model: strict Codable decoding throws keyNotFound on any missing key,
            // which was silently breaking every screen that reads the pet (points,
            // rings, walk/bath/feed). Fall back to a manual, default-filled parse.
            // Network/permission errors still propagate normally below.
            let snapshot = try await ref.getDocument()
            let data = snapshot.data() ?? [:]
            return Pet(
                id: snapshot.documentID,
                type: data["type"] as? String ?? "dog",
                name: data["name"] as? String ?? "Biscuit",
                happiness: data["happiness"] as? Int ?? 80,
                energy: data["energy"] as? Int ?? 60,
                cleanliness: data["cleanliness"] as? Int ?? 40,
                points: data["points"] as? Int ?? 0,
                foodCount: data["foodCount"] as? Int ?? 0,
                waterCount: data["waterCount"] as? Int ?? 0,
                soapCount: data["soapCount"] as? Int ?? 0
            )
        }
    }

    // Screens save whole Pet copies they loaded earlier, which used to put an old name back
    // after a rename. The name is only ever written by updateName, so it is left out here.
    func updatePet(uid: String, pet: Pet) async throws {
        var data = try Firestore.Encoder().encode(pet)
        data.removeValue(forKey: "name")
        data.removeValue(forKey: "points")
        try await db.collection("users").document(uid).collection("pet").document("current").setData(data, merge: true)
    }

    func updateName(uid: String, name: String) async throws {
        try await db.collection("users").document(uid).collection("pet").document("current")
            .setData(["name": name], merge: true)
    }
    
    // Atomic add/subtract done by Firestore, so two quick changes (complete then undo)
    // can't read the same old balance and overwrite each other.
    func addPoints(uid: String, _ delta: Int) async throws {
        try await db.collection("users").document(uid).collection("pet").document("current")
            .updateData(["points": FieldValue.increment(Int64(delta))])
    }

    func buy(uid: String, item: String, cost: Int) async throws {
        let ref = db.collection("users").document(uid).collection("pet").document("current")
        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            let snapshot: DocumentSnapshot
            do {
                snapshot = try transaction.getDocument(ref)
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
            let points = snapshot.data()?["points"] as? Int ?? 0
            guard points >= cost else {
                errorPointer?.pointee = Self.notEnoughPoints
                return nil
            }
            transaction.updateData([
                "points": FieldValue.increment(Int64(-cost)),
                item: FieldValue.increment(Int64(1)),
            ], forDocument: ref)
            return nil
        }
    }

    static let notEnoughPoints = NSError(domain: "PetRepository", code: 2, userInfo: [
        NSLocalizedDescriptionKey: "Not enough points",
    ])

    func completeBath(uid: String) async throws -> Pet {
        var pet = try await fetchPet(uid: uid)

        guard pet.soapCount > 0 else {
            throw NSError(
                domain: "PetRepository",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey: "You don't have enough soap"
                ]
            )
        }

        pet.soapCount -= 1
        pet.cleanliness = min(pet.cleanliness + 25, 100)

        try await updatePet(uid: uid, pet: pet)

        return pet
    }
}
