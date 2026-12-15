#!/usr/bin/env python3
"""Build a reviewable default bridge template. Apple signing is a separate step.
The workflow serialization is based on exported Shortcuts formats, not a public
authoring API. A real iPhone must verify import, action resolution and execution.
"""
import argparse
import pathlib
import plistlib
import uuid

def build(bundle_id, team_id):
    actions, questions = [], []
    def uid():
        return str(uuid.uuid4()).upper()
    def action(name, **params):
        actions.append({"WFWorkflowActionIdentifier": name, "WFWorkflowActionParameters": params})
    def builtin(name, **params):
        action("is.workflow.actions." + name, **params)
    def variable(name):
        return {"Type": "Variable", "VariableName": name}
    def output(key, name, prop=None):
        v = {"Type": "ActionOutput", "OutputUUID": key, "OutputName": name}
        if prop:
            v["Aggrandizements"] = [{"Type": "WFPropertyVariableAggrandizement", "PropertyName": prop}]
        return v
    def attach(v):
        return {"WFSerializationType": "WFTextTokenAttachment", "Value": v}
    def text(v):
        if isinstance(v, str):
            return v
        return {"WFSerializationType": "WFTextTokenString", "Value": {"string": "\ufffc", "attachmentsByRange": {"{0, 1}": v}}}
    def assign(name, value):
        builtin("setvariable", WFVariableName=name, WFInput=attach(value))
    def literal(name, value):
        key = uid()
        builtin("gettext", UUID=key, WFTextActionText=value)
        assign(name, output(key, "Text"))
    def start(v, condition, expected=None):
        group = uid()
        params = {"GroupingIdentifier": group, "WFControlFlowMode": 0, "WFCondition": condition, "WFInput": {"Type": "Variable", "Variable": attach(v)}}
        if expected is not None:
            params["WFConditionalActionString"] = expected
        builtin("conditional", **params)
        return group
    def otherwise(group):
        builtin("conditional", GroupingIdentifier=group, WFControlFlowMode=1)
    def end(group):
        builtin("conditional", GroupingIdentifier=group, WFControlFlowMode=2)
    def read_current(name):
        key = uid()
        builtin("dnd.getfocus", UUID=key)
        obj = output(key, "Current Focus")
        group = start(obj, 100)
        # Coerce the Focus object using its Name property instead of relying on its UI description.
        nkey = uid()
        builtin("gettext", UUID=nkey, WFTextActionText=text(output(key, "Current Focus", "Name")))
        assign(name, output(nkey, "Text"))
        otherwise(group)
        literal(name, "__OFF__")
        end(group)
        return obj
    def intent(name, **params):
        key = uid()
        descriptor = {"BundleIdentifier": bundle_id, "AppIntentIdentifier": name, "Name": "StrawFocus"}
        if team_id:
            descriptor["TeamIdentifier"] = team_id
        action(bundle_id + "." + name, AppIntentDescriptor=descriptor, ShowWhenRun=False, UUID=key,
               **{k: text(v) for k, v in params.items()})
        return output(key, "Result")
    # If manually run with no input, never write system state.
    builtin("comment", WFCommentActionText="StrawFocus Bridge. Input: app/native/schedule/observe/verify:<UUID>. Confirm all Focus bindings after import. Never use this unverified draft in unattended automations.")
    input_value = {"Type": "ExtensionInput"}
    group = start(input_value, 100)
    assign("Trigger", input_value)
    otherwise(group)
    literal("Trigger", "observe")
    end(group)
    group = start(variable("Trigger"), 4, "native")
    builtin("delay", WFDelayTime=2)
    end(group)
    actual = read_current("Actual")
    target = intent("HandleFocusBridgeIntent", trigger=variable("Trigger"), mode=variable("Actual"))
    assign("Target", target)
    # NO_CHANGE always skips writes, including verification. OFF attempts to use the actual
    # Focus object; if unsupported the action should error, never report guessed success.
    noop = start(variable("Target"), 4, "__NO_CHANGE__")
    builtin("nothing")
    otherwise(noop)
    off = start(variable("Target"), 4, "__OFF__")
    active = start(actual, 100)
    builtin("dnd.set", Enabled=False, FocusModes=attach(actual))
    end(active)
    otherwise(off)
    modes = [
        ("勿擾", "com.apple.donotdisturb.mode.default"),
        ("個人", "com.apple.focus.personal-time"),
        ("睡眠", "com.apple.sleep.sleep-mode"),
        ("工作", "com.apple.focus.work"),
        # School is user-created. A deliberately invalid placeholder must be replaced.
        ("學校", "com.strawcoding.strawfocus.unconfigured-school")
    ]
    groups = []
    for name, identifier in modes:
        g = start(variable("Target"), 4, name)
        groups.append(g)
        idx = len(actions)
        selection = {"Identifier": identifier, "DisplayString": name}
        builtin("dnd.set", Enabled=True, FocusModes=selection)
        questions.append({"ActionIndex": idx, "Category": "Parameter", "ParameterKey": "FocusModes",
                          "Text": "請選擇原生專注模式：" + name, "DefaultValue": selection})
        otherwise(g)
    builtin("showresult", Text="未配置此目標專注模式；請在橋接捷徑新增對應分支。")
    for g in reversed(groups):
        end(g)
    end(off)
    end(noop)
    read_current("Confirmed")
    intent("ReportNativeFocusIntent", mode=variable("Confirmed"))
    return {
        "WFWorkflowActions": actions, "WFWorkflowImportQuestions": questions,
        "WFWorkflowClientVersion": "3036.0.4", "WFWorkflowMinimumClientVersion": 900,
        "WFWorkflowMinimumClientVersionString": "900",
        "WFWorkflowIcon": {"WFWorkflowIconStartColor": 946986751, "WFWorkflowIconGlyphNumber": 61440},
        "WFWorkflowTypes": [], "WFQuickActionSurfaces": [],
        "WFWorkflowInputContentItemClasses": ["WFStringContentItem"],
        "WFWorkflowOutputContentItemClasses": [], "WFWorkflowHasShortcutInputVariables": True,
        "WFWorkflowHasOutputFallback": False
    }

def validate(data):
    actions = data["WFWorkflowActions"]
    stack = []
    ids = set()
    for a in actions:
        p = a["WFWorkflowActionParameters"]
        if "UUID" in p:
            assert p["UUID"] not in ids
            ids.add(p["UUID"])
        if a["WFWorkflowActionIdentifier"] == "is.workflow.actions.conditional":
            if p["WFControlFlowMode"] == 0:
                stack.append(p["GroupingIdentifier"])
            else:
                assert stack and stack[-1] == p["GroupingIdentifier"]
                if p["WFControlFlowMode"] == 2:
                    stack.pop()
    assert not stack
    for q in data["WFWorkflowImportQuestions"]:
        assert actions[q["ActionIndex"]]["WFWorkflowActionIdentifier"] == "is.workflow.actions.dnd.set"
        assert q["ParameterKey"] in actions[q["ActionIndex"]]["WFWorkflowActionParameters"]
    assert sum(a["WFWorkflowActionIdentifier"] == "is.workflow.actions.dnd.getfocus" for a in actions) == 2
    assert any(a["WFWorkflowActionIdentifier"].endswith(".HandleFocusBridgeIntent") for a in actions)
    assert any(a["WFWorkflowActionIdentifier"].endswith(".ReportNativeFocusIntent") for a in actions)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True, type=pathlib.Path)
    parser.add_argument("--bundle-id", default="com.strawcoding.strawfocus")
    parser.add_argument("--team-id", default="")
    args = parser.parse_args()
    data = build(args.bundle_id, args.team_id)
    validate(data)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(plistlib.dumps(data, fmt=plistlib.FMT_BINARY))
    validate(plistlib.loads(args.output.read_bytes()))
    print(f"Generated unsigned template: {len(data['WFWorkflowActions'])} actions, {len(data['WFWorkflowImportQuestions'])} import questions")
