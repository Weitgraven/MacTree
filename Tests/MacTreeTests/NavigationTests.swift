import CoreGraphics
import Testing
@testable import MacTree

/// home/{Movies/{film.mov}, Downloads/{Installers/{Old/{big.dmg}}, notes.txt}}
@MainActor
private struct Fixture {
    let model = AppModel()
    let home = Node(component: "/home", size: 0, isDir: true, parent: nil)
    let movies, film, downloads, installers, old, dmg, notes: Node

    init() {
        func add(_ name: String, _ size: Int64, dir: Bool = false, to parent: Node) -> Node {
            let n = Node(component: name, size: size, isDir: dir, parent: parent)
            parent.children.append(n)
            return n
        }
        home.size = 2000
        movies = add("Movies", 1000, dir: true, to: home)
        film = add("film.mov", 1000, to: movies)
        downloads = add("Downloads", 1000, dir: true, to: home)
        installers = add("Installers", 900, dir: true, to: downloads)
        old = add("Old", 900, dir: true, to: installers)
        dmg = add("big.dmg", 900, to: old)
        notes = add("notes.txt", 100, to: downloads)
        model.canvasSize = CGSize(width: 1000, height: 600)
        model.scanRoot = home
        model.zoom(to: home)
    }

    func center(of node: Node) -> CGPoint {
        let r = model.tiles.first { $0.node === node }!.rect
        return CGPoint(x: r.midX, y: r.midY)
    }
}

@MainActor @Suite struct NavigationTests {
    @Test func selectingFolderInListOpensThatFolder() {
        let f = Fixture()
        f.model.select(f.downloads)
        #expect(f.model.viewRoot === f.downloads)
    }

    @Test func selectingFolderWhileZoomedElsewhereOpensThatFolder() {
        let f = Fixture()
        f.model.zoom(to: f.movies)
        f.model.select(f.downloads)
        #expect(f.model.viewRoot === f.downloads)
    }

    @Test func selectingFileOutsideViewOpensItsFolder() {
        let f = Fixture()
        f.model.zoom(to: f.movies)
        f.model.select(f.notes)
        #expect(f.model.viewRoot === f.downloads)
        #expect(f.model.selected === f.notes)
    }

    @Test func selectingVisibleFileKeepsTheView() {
        let f = Fixture()
        f.model.select(f.film)
        #expect(f.model.viewRoot === f.home)
    }

    @Test func doubleClickOnFileOpensTheOutermostFolderUnderIt() {
        let f = Fixture()
        f.model.doubleClick(at: f.center(of: f.dmg))
        #expect(f.model.viewRoot === f.downloads)
        f.model.doubleClick(at: f.center(of: f.dmg))
        #expect(f.model.viewRoot === f.installers)
    }

    @Test func doubleClickOnFolderHeaderOpensExactlyThatFolder() {
        let f = Fixture()
        let r = f.model.tiles.first { $0.node === f.old }!.rect
        f.model.doubleClick(at: CGPoint(x: r.midX, y: r.minY + 5))
        #expect(f.model.viewRoot === f.old)
    }
}
