# Enabling iOS Home Screen Widgets in Xcode (2-Minute Setup)

All SwiftUI WidgetKit code — including both the **Single-Habit Contribution Grid Widget** (`Small 2×2` & `Medium 4×2`) and the **Multi-Habit Daily List Widget** (`Medium 4×2` & `Large 4×4`), per-habit AppIntent picker, and iOS 17+ interactive 1-tap check-in buttons — is already written inside `ios/DisciplineWidget/`.

Android Single-Habit Grid and Multi-Habit List widgets work automatically out of the box with `flutter build apk`. On iOS, Apple requires adding the Widget Extension target and App Group under your Xcode signing team:

1. Open `ToDo-Frontend/ios/Runner.xcworkspace` in **Xcode**.
2. Go to **File → New → Target… → Widget Extension** → name it `DisciplineWidget` (uncheck *Include Live Activity* / *Include Control*), then click **Finish** (click **Activate** if prompted).
3. In Xcode's left navigator, replace the generated `.swift` files inside `DisciplineWidget` with the files already in `ios/DisciplineWidget/`:
   - `DisciplineWidget.swift` (`DisciplineHabitWidget` + `MultiHabitListWidget`)
   - `DisciplineWidgetBundle.swift` (exposes both widgets in the iOS Widget Gallery)
4. Enable the shared **App Group** on **BOTH** targets (`Runner` AND `DisciplineWidget`):
   - Select **Runner** → **Signing & Capabilities** → **+ Capability** → **App Groups** → add `group.com.app.todo.discipline`.
   - Select **DisciplineWidget** → **Signing & Capabilities** → **+ Capability** → **App Groups** → add `group.com.app.todo.discipline`.
5. Run the app once on your iPhone/Simulator, then long-press the iPhone Home Screen → **Edit → Add Widget (+)** → **To-Done** → choose **Habit Grid** (Single Habit) or **Habit List** (Multi-Habit). Long-press any Single-Habit widget → **Edit Widget** to pick a specific habit!
