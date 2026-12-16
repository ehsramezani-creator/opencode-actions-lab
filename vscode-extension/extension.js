const vscode = require("vscode");
const fs = require("fs");
const path = require("path");
const os = require("os");

function activate(context) {
    const output = vscode.window.createOutputChannel("Local Agent Monitor");
    const home = os.homedir();
    const stateFile = path.join(home, "opencode-actions-lab-state", "requests.json");
    const logDir = path.join(home, "opencode-actions-lab-logs");

    let requests = [];
    let lastError = null;
    let selectedIssue = null;
    let liveOffset = 0;
    let renderedHeader = false;

    const emitter = new vscode.EventEmitter();

    class RequestItem extends vscode.TreeItem {
        constructor(record) {
            super(`#${record.issueNumber}  ${record.title || ""}`,
                vscode.TreeItemCollapsibleState.None);

            this.description = [
                record.state,
                record.processId ? `PID ${record.processId}` : "",
                record.attemptId ? record.attemptId.substring(0, 8) : ""
            ].filter(Boolean).join(" | ");

            this.tooltip =
                `Issue #${record.issueNumber}\n` +
                `State: ${record.state}\n` +
                `Attempt: ${record.attemptId || "N/A"}`;

            this.command = {
                command: "localAgent.showDetails",
                title: "Show live execution",
                arguments: [record]
            };

            this.contextValue = "localAgentRequest";
        }
    }

    const provider = {
        onDidChangeTreeData: emitter.event,
        getTreeItem(item) { return item; },
        getChildren() {
            return requests.map(record => new RequestItem(record));
        }
    };

    const tree = vscode.window.createTreeView("localAgentRequests", {
        treeDataProvider: provider,
        showCollapseAll: false
    });

    function readState() {
        try {
            if (!fs.existsSync(stateFile)) {
                throw new Error("State file not found: " + stateFile);
            }

            const parsed = JSON.parse(fs.readFileSync(stateFile, "utf8"));

            if (!Array.isArray(parsed.requests)) {
                throw new Error("Invalid requests array.");
            }

            requests = parsed.requests;
            lastError = null;
        } catch (error) {
            lastError = error.message;
        }

        tree.message = lastError || `${requests.length} requests`;
        emitter.fire(undefined);
    }

    function getSelectedRecord() {
        return requests.find(r => Number(r.issueNumber) === Number(selectedIssue));
    }

    function appendLiveOutput() {
        if (selectedIssue === null) return;

        const record = getSelectedRecord();
        if (!record || !record.attemptId) return;

        const liveFile = record.liveOutputFile ||
            path.join(logDir, `issue-${record.issueNumber}-${record.attemptId}.live.txt`);

        if (!renderedHeader) {
            output.clear();
            output.appendLine(`Issue: #${record.issueNumber}`);
            output.appendLine(`Title: ${record.title || ""}`);
            output.appendLine(`Attempt: ${record.attemptId}`);
            output.appendLine(`State: ${record.state}`);
            output.appendLine(`PID: ${record.processId || "N/A"}`);
            output.appendLine(`Process: ${record.processPath || "N/A"}`);
            output.appendLine(`Live output: ${liveFile}`);
            output.appendLine("----------------------------------------");
            renderedHeader = true;
        }

        if (fs.existsSync(liveFile)) {
            const content = fs.readFileSync(liveFile, "utf8");

            if (content.length < liveOffset) liveOffset = 0;

            if (content.length > liveOffset) {
                output.append(content.substring(liveOffset));
                liveOffset = content.length;
            }
        }

        if (record.state !== "running") {
            const resultFile = path.join(
                logDir,
                `issue-${record.issueNumber}-${record.attemptId}.txt`
            );

            if (fs.existsSync(resultFile)) {
                const result = fs.readFileSync(resultFile, "utf8");
                output.appendLine("");
                output.appendLine("----------------------------------------");
                output.appendLine("FINAL RESULT");
                output.appendLine(result);
            }

            output.appendLine(`Final state: ${record.state}`);
            output.appendLine(`Completed: ${record.completedAtUtc || "N/A"}`);
            output.appendLine(`Published: ${record.publishedAtUtc || "No"}`);

            selectedIssue = null;
        }
    }

    function showDetails(record) {
        selectedIssue = Number(record.issueNumber);
        liveOffset = 0;
        renderedHeader = false;
        output.show(true);
        readState();
        appendLiveOutput();
    }

    function refresh() {
        readState();
        appendLiveOutput();
    }

    context.subscriptions.push(
        tree,
        output,
        emitter,
        vscode.commands.registerCommand("localAgent.refresh", refresh),
        vscode.commands.registerCommand("localAgent.showDetails", showDetails)
    );

    const timer = setInterval(refresh, 1000);

    context.subscriptions.push({
        dispose: () => clearInterval(timer)
    });

    refresh();
}

function deactivate() {}

module.exports = { activate, deactivate };