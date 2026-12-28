import SwiftUI

/// A day as a row; a tap opens a calendar
/// to pick another, on a full-height
/// sheet with a small title: at half
/// height under a large title, a month of
/// six weeks was cut off. Not the system's
/// compact date picker in the row itself:
/// iOS drew its button a pixel apart from
/// one day to the next, so the screen's
/// pictures didn't hold.
struct DateRow: View {
  /// How the day reads, e.g. Jan 14, 2026.
  private static let day =
    Date.FormatStyle.dateTime
    .day().month().year()

  private let title: LocalizedStringKey
  @Binding private var date: Date
  @State private var isPicking: Bool

  init(
    _ title: LocalizedStringKey,
    date: Binding<Date>
  ) {
    self.title = title
    _date = date
    _isPicking = State(initialValue: false)
  }

  var body: some View {
    Button {
      isPicking = true
    } label: {
      LabeledContent(title) {
        Text(date, format: Self.day)
          .testID("date")
      }
    }
    .tint(Color.primary)
    .sheet(isPresented: $isPicking) {
      NavigationStack {
        DatePicker(
          title,
          selection: $date,
          displayedComponents: .date
        )
        .datePickerStyle(.graphical)
        .padding()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(
          .inline
        )
        .toolbar {
          Button("Done") {
            isPicking = false
          }
        }
      }
    }
  }
}
