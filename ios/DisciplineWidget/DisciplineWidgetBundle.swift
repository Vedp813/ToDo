import SwiftUI
import WidgetKit

@main
@available(iOS 17.0, *)
struct DisciplineWidgetBundle: WidgetBundle {
    var body: some Widget {
        DisciplineHabitWidget()
        MultiHabitListWidget()
    }
}
