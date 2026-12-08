import SwiftUI
import Combine

struct Person: Identifiable {
    var id = UUID()
    var firstName = ""
    var lastName = ""
    var birthDate: Date? = nil
    var phone = ""
    var email = ""
    var address = ""

    func validate() -> [String] {
        var errors: [String] = []
        if firstName.trimmingCharacters(in: .whitespaces).isEmpty {
            errors.append("Imię jest wymagane.")
        }
        if lastName.trimmingCharacters(in: .whitespaces).isEmpty {
            errors.append("Nazwisko jest wymagane.")
        }
        if let date = birthDate, Calendar.current.startOfDay(for: date) > Calendar.current.startOfDay(for: Date()) {
            errors.append("Data urodzenia nie może być w przyszłości.")
        }
        let trimmedPhone = phone.trimmingCharacters(in: .whitespaces)
        if !trimmedPhone.isEmpty {
            let phonePredicate = NSPredicate(format: "SELF MATCHES %@", "^\\+?[0-9 -]+$")
            let digitCount = trimmedPhone.filter { $0.isNumber }.count
            if !phonePredicate.evaluate(with: trimmedPhone) || digitCount < 7 {
                errors.append("Niepoprawny numer telefonu (min. 7 cyfr; dozwolone cyfry, spacje, myślniki i + na początku).")
            }
        }
        let trimmedEmail = email.trimmingCharacters(in: .whitespaces)
        let emailPredicate = NSPredicate(format: "SELF MATCHES %@", "^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$")
        if trimmedEmail.isEmpty {
            errors.append("Adres e-mail jest wymagany.")
        } else if !emailPredicate.evaluate(with: trimmedEmail) {
            errors.append("Niepoprawny adres e-mail.")
        }
        return errors
    }
}

class PersonStore: ObservableObject {
    @Published var people: [Person] = [
        Person(firstName: "Jan", lastName: "Kowalski", birthDate: Date(timeIntervalSince1970: 631152000), phone: "+48 123-456-789", email: "jan@example.com", address: "ul. Polna 1, Warszawa")
    ]

    func save(_ person: Person) {
        if let index = people.firstIndex(where: { $0.id == person.id }) {
            people[index] = person
        } else {
            people.append(person)
        }
    }

    func delete(_ person: Person) {
        people.removeAll { $0.id == person.id }
    }
}

struct ContentView: View {
    @StateObject private var store = PersonStore()
    @State private var showingAdd = false
    @State private var personToDelete: Person?

    var body: some View {
        NavigationView {
            List {
                ForEach(store.people) { person in
                    NavigationLink(destination: PersonDetailView(store: store, personId: person.id)) {
                        Text("\(person.firstName) \(person.lastName)")
                    }
                }
                .onDelete { offsets in
                    if let index = offsets.first {
                        personToDelete = store.people[index]
                    }
                }
            }
            .navigationTitle("Osoby")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                PersonFormView(store: store)
            }
            .alert("Usuń osobę", isPresented: Binding(
                get: { personToDelete != nil },
                set: { if !$0 { personToDelete = nil } }
            )) {
                Button("Usuń", role: .destructive) {
                    if let person = personToDelete {
                        store.delete(person)
                    }
                    personToDelete = nil
                }
                Button("Anuluj", role: .cancel) {
                    personToDelete = nil
                }
            } message: {
                Text("Czy na pewno chcesz usunąć \(personToDelete?.firstName ?? "") \(personToDelete?.lastName ?? "")?")
            }
        }
    }
}

struct PersonDetailView: View {
    @ObservedObject var store: PersonStore
    let personId: UUID
    @State private var showingEdit = false

    private var person: Person? {
        store.people.first { $0.id == personId }
    }

    var body: some View {
        Form {
            if let person {
                LabeledContent("Imię", value: person.firstName)
                LabeledContent("Nazwisko", value: person.lastName)
                LabeledContent("Data urodzenia", value: person.birthDate?.formatted(date: .numeric, time: .omitted) ?? "Brak")
                LabeledContent("Telefon", value: person.phone.isEmpty ? "Brak" : person.phone)
                LabeledContent("E-mail", value: person.email)
                LabeledContent("Adres", value: person.address.isEmpty ? "Brak" : person.address)
            }
        }
        .navigationTitle("Szczegóły")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Edytuj") {
                    showingEdit = true
                }
            }
        }
        .sheet(isPresented: $showingEdit) {
            if let person {
                PersonFormView(store: store, person: person)
            }
        }
    }
}

struct PersonFormView: View {
    @ObservedObject var store: PersonStore
    @Environment(\.dismiss) private var dismiss
    @State private var person: Person
    @State private var hasBirthDate: Bool
    @State private var birthDateValue: Date
    @State private var errors: [String] = []
    private let isEditing: Bool

    init(store: PersonStore, person: Person? = nil) {
        self.store = store
        self.isEditing = person != nil
        let initial = person ?? Person()
        _person = State(initialValue: initial)
        _hasBirthDate = State(initialValue: initial.birthDate != nil)
        _birthDateValue = State(initialValue: initial.birthDate ?? Date())
    }

    var body: some View {
        NavigationView {
            Form {
                Section("Dane") {
                    TextField("Imię *", text: $person.firstName)
                    TextField("Nazwisko *", text: $person.lastName)
                    Toggle("Data urodzenia", isOn: $hasBirthDate)
                    if hasBirthDate {
                        DatePicker("Wybierz datę", selection: $birthDateValue, displayedComponents: .date)
                    }
                    TextField("Numer telefonu", text: $person.phone)
                        .keyboardType(.phonePad)
                    TextField("Adres e-mail *", text: $person.email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Adres zamieszkania", text: $person.address)
                }

                if !errors.isEmpty {
                    Section("Błędy walidacji") {
                        ForEach(errors, id: \.self) { error in
                            Text(error)
                                .foregroundColor(.red)
                        }
                    }
                }
            }
            .navigationTitle(isEditing ? "Edytuj osobę" : "Dodaj osobę")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") {
                        person.birthDate = hasBirthDate ? birthDateValue : nil
                        errors = person.validate()
                        if errors.isEmpty {
                            store.save(person)
                            dismiss()
                        }
                    }
                }
            }
        }
    }
}
