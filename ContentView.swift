import SwiftUI
import CoreLocation

extension NSNotification.Name {
    public static let deviceDidShakeNotification = NSNotification.Name("DeviceShakeNotification")
}

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        NotificationCenter.default.post(name: .deviceDidShakeNotification, object: event)
    }
}

enum ColorHelper {
    static func getRandomColor() -> Color {
        Color(
            red: .random(in: 0...1),
            green: .random(in: 0...1),
            blue: .random(in: 0...1)
        )
    }
}

final class LocationManager: NSObject, CLLocationManagerDelegate, ObservableObject {
    @Published var location: CLLocation?
    private var manager = CLLocationManager()

    func checkLocationAuthorization() {
        manager.delegate = self
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        self.location = locations.first
    }
}

struct ContentView: View {
    @State private var message = "Listening to gestures..."
    @State private var color: Color = .gray
    @State private var isShowingDialog = false
    @State private var wasShaken = false

    var body: some View {
        NavigationStack {
            VStack {
                Text(message)
                NavigationLink(destination: SecondView(wasShaken: $wasShaken)) {
                    Text("Go to the second view")
                }
                .padding(10)
                .cornerRadius(10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(color)
            .onTapGesture(count: 3) { self.message = "Triple Tap!" }
            .onTapGesture(count: 2) { self.message = "Double Tap!" }
            .onTapGesture(count: 1) { self.message = "Tap!" }
            .onLongPressGesture { self.message = "Long Press!" }
            .gesture(MagnifyGesture().onChanged { _ in self.message = "Pinch!" })
            .gesture(DragGesture().onEnded { _ in self.message = "Swipe!" })
            .onReceive(NotificationCenter.default.publisher(for: .deviceDidShakeNotification)) { _ in
                self.message = "Shaken"
                self.isShowingDialog = true
            }
            .confirmationDialog(
                "Do you want to change the background color?",
                isPresented: $isShowingDialog,
                titleVisibility: .visible
            ) {
                Button("Yes") {
                    self.color = ColorHelper.getRandomColor()
                    self.wasShaken = true
                }
                Button("No", role: .destructive) { }
                Button("Cancel", role: .cancel) { }
            }
        }
    }
}

struct SecondView: View {
    @Binding var wasShaken: Bool
    @State private var color: Color = .white
    @StateObject private var locationManager = LocationManager()
    @State private var latitude = ""
    @State private var longitude = ""
    @State private var address = ""

    var body: some View {
        VStack {
            Text("Latitude: \(latitude)")
            Text("Longitude: \(longitude)")
            Text("Address: \(address)")
            Button("Get localization") {
                locationManager.checkLocationAuthorization()
                guard let location = locationManager.location else { return }
                self.latitude = location.coordinate.latitude.description
                self.longitude = location.coordinate.longitude.description
                CLGeocoder().reverseGeocodeLocation(location) { placemarks, _ in
                    guard let p = placemarks?.first else { return }
                    self.address = [
                        p.location?.description,
                        p.thoroughfare,
                        p.subAdministrativeArea,
                        p.isoCountryCode,
                        p.country
                    ]
                    .compactMap { $0 }
                    .joined(separator: ", ")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(color)
        .onAppear {
            if wasShaken {
                color = ColorHelper.getRandomColor()
            }
            locationManager.checkLocationAuthorization()
        }
        .onReceive(NotificationCenter.default.publisher(for: .deviceDidShakeNotification)) { _ in
            self.color = ColorHelper.getRandomColor()
        }
    }
}
