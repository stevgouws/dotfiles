const { execFile } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");
const { promisify } = require("node:util");
const vscode = require("vscode");

/**
 * Lists the files with unstaged changes, in the order that the `save-review-order` script saved. Staging a file takes it off
 * the list and opens the next one, and changing it again brings it back in the same place.
 */
async function activate(context) {
  const git = (await vscode.extensions.getExtension("vscode.git").activate()).getAPI(1);
  const changed = new vscode.EventEmitter();
  /** Each repository's saved order: a list of `{ file, reason }`, by the repository's root folder. */
  const savedOrders = new Map();
  /** What to dispose of when a repository closes, by its root folder. */
  const repositoryDisposables = new Map();
  let entriesToReview = [];
  /** The open file, and a promise of its staged version's hash, so a later refresh can tell whether you staged it. */
  let currentFile = {};
  let lastOpened;
  /** Whether the last file was opened as a diff or as a plain file, so the next one opens the same way. */
  let openEntry = openChanges;

  const view = vscode.window.createTreeView("reviewOrder", {
    treeDataProvider: {
      onDidChangeTreeData: changed.event,
      getChildren: (entry) => (entry ? [] : entriesToReview),
      getParent: () => undefined,
      getTreeItem,
    },
  });

  context.subscriptions.push(
    view,
    changed,
    vscode.commands.registerCommand("reviewOrder.open", (entry) => {
      openEntry = openChanges;
      return openEntry(entry);
    }),
    vscode.commands.registerCommand("reviewOrder.next", () => step(1, openChanges)),
    vscode.commands.registerCommand("reviewOrder.previous", () => step(-1, openChanges)),
    vscode.commands.registerCommand("reviewOrder.nextFile", () => step(1, openFile)),
    vscode.commands.registerCommand("reviewOrder.previousFile", () => step(-1, openFile)),
    vscode.commands.registerCommand("reviewOrder.putTestsLast", () => setTestsLast(true)),
    vscode.commands.registerCommand("reviewOrder.putTestsBack", () => setTestsLast(false)),
    vscode.window.tabGroups.onDidChangeTabs(() => {
      if (getOpenFile() !== currentFile.file) rememberCurrentFile();
    }),
    git.onDidOpenRepository(addRepository),
    git.onDidCloseRepository(removeRepository),
    { dispose: () => repositoryDisposables.forEach((disposable) => disposable.dispose()) },
  );
  await setTestsLast(areTestsLast());
  await Promise.all(git.repositories.map(addRepository));

  async function addRepository(repository) {
    const root = repository.rootUri.fsPath;
    const { stdout } = await promisify(execFile)(git.git.path, ["rev-parse", "--absolute-git-dir"], { cwd: root });
    const gitFolder = stdout.trim();
    const watcher = fs.watch(gitFolder, (_event, name) => {
      if (name === "review-order") readOrder();
    });
    const listener = repository.state.onDidChange(refresh);
    repositoryDisposables.set(root, vscode.Disposable.from(listener, { dispose: () => watcher.close() }));
    readOrder();

    function readOrder() {
      savedOrders.set(root, parseOrder(root, path.join(gitFolder, "review-order")));
      refresh();
    }
  }

  function removeRepository({ rootUri }) {
    repositoryDisposables.get(rootUri.fsPath)?.dispose();
    repositoryDisposables.delete(rootUri.fsPath);
    savedOrders.delete(rootUri.fsPath);
    refresh();
  }

  function refresh() {
    const previousEntries = entriesToReview;
    const previousFile = currentFile;
    entriesToReview = getAllEntries().filter((entry) => entry.needsReview);
    view.description = entriesToReview.length ? `${entriesToReview.length} left` : "";
    changed.fire();
    rememberCurrentFile();
    if (currentFile.file === previousFile.file) moveOnIfStaged(previousEntries, previousFile);
  }

  function rememberCurrentFile() {
    const file = getOpenFile();
    currentFile = { file, stagedVersion: getStagedVersion(file) };
  }

  /** Opens the next file to review if the open one has just come off the list because it was staged. */
  async function moveOnIfStaged(previousEntries, { file, stagedVersion }) {
    const position = previousEntries.findIndex((entry) => entry.file === file);
    if (position === -1 || needsReview(file)) return;

    // Discarding a file's changes takes it off the list too, but leaves what's staged as it was.
    const [before, after] = await Promise.all([stagedVersion, currentFile.stagedVersion]);
    if (before === after || getOpenFile() !== file) return;

    const others = [...previousEntries.slice(position + 1), ...previousEntries.slice(0, position)];
    const next = others.find((entry) => needsReview(entry.file));
    if (next) await openEntry(next);
  }

  function needsReview(file) {
    return entriesToReview.some((entry) => entry.file === file);
  }

  /** The hash of what's staged for a file, "deleted" when that's its deletion, or undefined when nothing is staged. */
  async function getStagedVersion(file) {
    if (!hasChange("indexChanges", file)) return undefined;
    const repository = git.getRepository(vscode.Uri.file(file));
    const details = await repository.getObjectDetails("", file).catch(() => undefined);
    return details?.object ?? "deleted";
  }

  function hasChange(group, file) {
    return git.repositories.some(({ state }) => state[group]?.some((change) => change.uri.fsPath === file));
  }

  function areTestsLast() {
    return context.workspaceState.get("testsLast", false);
  }

  async function setTestsLast(testsLast) {
    await context.workspaceState.update("testsLast", testsLast);
    // Decides which of the two buttons shows.
    await vscode.commands.executeCommand("setContext", "reviewOrder.testsLast", testsLast);
    refresh();
  }

  /** Every file in the saved order, reviewed or not, followed by the changed files that it leaves out. */
  function getAllEntries() {
    const entries = git.repositories.flatMap(({ rootUri, state }) => {
      const changes = [...state.mergeChanges, ...state.workingTreeChanges, ...(state.untrackedChanges ?? [])];
      const unstaged = new Set(changes.map((change) => change.uri.fsPath));
      const order = savedOrders.get(rootUri.fsPath) ?? [];
      const listed = new Set(order.map(({ file }) => file));
      const unlisted = [...unstaged].filter((file) => !listed.has(file)).sort();
      return [
        ...order.map((entry) => ({ ...entry, needsReview: unstaged.has(entry.file) })),
        ...unlisted.map((file) => ({ file, reason: order.length ? "not in the order yet" : "", needsReview: true })),
      ].map((entry) => ({ ...entry, isTest: isTestFile(path.relative(rootUri.fsPath, entry.file)) }));
    });
    return areTestsLast() ? entries.sort((a, b) => a.isTest - b.isTest) : entries;
  }

  function getTreeItem({ file, reason }) {
    const item = new vscode.TreeItem(vscode.Uri.file(file));
    item.id = file;
    item.label = getShortName(file, entriesToReview);
    item.description = reason;
    item.tooltip = [vscode.workspace.asRelativePath(file), reason].filter(Boolean).join("\n\n");
    item.command = { command: "reviewOrder.open", title: "Open Changes", arguments: [{ file }] };
    return item;
  }

  async function openChanges({ file }) {
    // The same diff as in Source Control, so lines can be staged from it. It ignores new files when the
    // git.untrackedChanges setting is "separate", and they have no diff to show anyway.
    const command = hasChange("untrackedChanges", file) ? "vscode.open" : "git.openChange";
    await vscode.commands.executeCommand(command, vscode.Uri.file(file));
    await showAsOpened(file);
  }

  async function openFile({ file }) {
    // A deleted file only has a diff to show.
    if (!fs.existsSync(file)) return openChanges({ file });
    await vscode.commands.executeCommand("vscode.open", vscode.Uri.file(file));
    await showAsOpened(file);
  }

  async function showAsOpened(file) {
    lastOpened = file;
    const entry = entriesToReview.find((candidate) => candidate.file === file);
    // Revealing an entry while the view is hidden would open the sidebar.
    if (entry && view.visible) await view.reveal(entry, { select: true });
  }

  /** Opens the nearest file to review in that direction, going round to the other end of the list when there's none. */
  async function step(direction, open) {
    const entries = direction === 1 ? getAllEntries() : getAllEntries().reverse();
    // Counts from the open file even when it has just been staged, so the next one is the one after it.
    let index = entries.findIndex((entry) => entry.file === getOpenFile());
    if (index === -1) index = entries.findIndex((entry) => entry.file === lastOpened);
    const next = [...entries.slice(index + 1), ...entries.slice(0, index + 1)].find((entry) => entry.needsReview);
    if (!next) {
      vscode.window.showInformationMessage("Nothing left to review.");
      return;
    }
    openEntry = open;
    await openEntry(next);
  }
}

function getOpenFile() {
  const input = vscode.window.tabGroups.activeTabGroup.activeTab?.input;
  return (input?.modified ?? input?.uri)?.fsPath;
}

/** For example "Button.test.tsx", "login.spec.ts", or anything in "__tests__" or Java's "src/test". */
function isTestFile(relativePath) {
  return /\.(test|spec)\.|(^|\/)(__tests__|src\/test)\//.test(relativePath);
}

function parseOrder(root, orderFile) {
  if (!fs.existsSync(orderFile)) return [];
  const lines = fs.readFileSync(orderFile, "utf8").split("\n").filter(Boolean);
  return lines.map((line) => {
    const [file, reason = ""] = line.split("\t");
    return { file: path.join(root, file), reason };
  });
}

/** The file's name, with as many parent folders as it takes to tell it apart from the others, e.g. "auth/index.ts". */
function getShortName(file, entries) {
  const parts = file.split(path.sep);
  for (let count = 1; count < parts.length; count++) {
    const name = parts.slice(-count).join("/");
    if (entries.filter((entry) => entry.file.endsWith(`/${name}`)).length < 2) return name;
  }
  return file;
}

module.exports = { activate };
