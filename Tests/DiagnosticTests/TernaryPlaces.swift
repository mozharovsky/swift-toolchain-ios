// The marks have to stand on the lines of their expressions.
// swiftformat:disable wrap
// swiftlint:disable line_length

import SwiftUI

/// The places in SwiftUI where a person writes a view with an optional action. A container can have
/// several initializers, and the error must still be at the action.
struct Places: View {
    /// The state that the conditions read.
    let count = 3

    /// The action that the expressions name.
    func open() {}

    /// The action of a list that the expressions name.
    func delete(at _: IndexSet) {}

    /// Uses each place once.
    var body: some View {
        EmptyView()
    }

    /// Uses the action in a view alone.
    @ViewBuilder var plain: some View {
        Text("Door").onAppear(perform: count > 2 ? open : nil) // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a stack.
    @ViewBuilder var stack: some View {
        VStack { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a list.
    @ViewBuilder var list: some View {
        List { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a navigation stack.
    @ViewBuilder var navigation: some View {
        NavigationStack { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a group.
    @ViewBuilder var group: some View {
        Group { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a section of a form.
    @ViewBuilder var form: some View {
        Form { Section { Text("Door").onAppear(perform: count > 2 ? open : nil) } } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a lazy stack in a scroll view.
    @ViewBuilder var lazyStack: some View {
        ScrollView { LazyVStack { Text("Door").onAppear(perform: count > 2 ? open : nil) } } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a stack with other views.
    @ViewBuilder var siblings: some View {
        VStack {
            Text("a")
            Text("Door").onAppear(perform: count > 2 ? open : nil) // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
            Text("b")
        }
    }

    /// Uses the action in a branch.
    @ViewBuilder var condition: some View {
        if count > 1 { Text("Door").onAppear(perform: count > 2 ? open : nil) } else { Text("a") } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a loop.
    @ViewBuilder var forEach: some View {
        ForEach([1, 2], id: \.self) { _ in Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a label.
    @ViewBuilder var button: some View {
        Button {} label: { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a sheet.
    @ViewBuilder var sheet: some View {
        Text("a").sheet(isPresented: .constant(true)) { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in an overlay.
    @ViewBuilder var overlay: some View {
        Text("a").overlay { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a tab.
    @ViewBuilder var tabs: some View {
        TabView { Tab("a", systemImage: "star") { Text("Door").onAppear(perform: count > 2 ? open : nil) } } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in the rows of a list.
    @ViewBuilder var rows: some View {
        NavigationStack { List { ForEach([1], id: \.self) { Text("\($0)") }.onDelete(perform: count > 2 ? delete : nil) } } // error: write '{ delete(at: $0) }' instead of 'delete' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a geometry reader.
    @ViewBuilder var geometry: some View {
        GeometryReader { _ in Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a toolbar.
    @ViewBuilder var toolbar: some View {
        Text("a").toolbar { ToolbarItem { Text("Door").onAppear(perform: count > 2 ? open : nil) } } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a link.
    @ViewBuilder var link: some View {
        NavigationLink { Text("Door").onAppear(perform: count > 2 ? open : nil) } label: { Text("a") } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a stack with a modifier.
    @ViewBuilder var modified: some View {
        HStack { Text("Door").onAppear(perform: count > 2 ? open : nil) }.padding() // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a section.
    @ViewBuilder var section: some View {
        Section("a") { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in a menu.
    @ViewBuilder var menu: some View {
        Menu("a") { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }

    /// Uses the action in layers.
    @ViewBuilder var layers: some View {
        ZStack {
            Text("Door").onAppear(perform: count > 2 ? open : nil) // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
            Color.red
        }
    }
}

/// The app that has the action directly in its window. `WindowGroup` has several initializers, and
/// the error must still be at the action.
@main
struct Door: App {
    /// The state that the condition reads.
    let count = 3

    /// The action that the expression names.
    func open() {}

    /// Uses the action directly in a window.
    var body: some Scene {
        WindowGroup { Text("Door").onAppear(perform: count > 2 ? open : nil) } // error: write '{ open() }' instead of 'open' in this '? :' expression; the compiler cannot choose a type for the function's name
    }
}
