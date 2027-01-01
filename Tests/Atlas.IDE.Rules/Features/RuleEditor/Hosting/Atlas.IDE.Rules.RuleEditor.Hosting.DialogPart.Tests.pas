unit Atlas.IDE.Rules.RuleEditor.Hosting.DialogPart.Tests;

// Regel-Editor des Moduls Prüfregeln (#1755) im Dialog der Einstellungsdateien von Base (#909, #1296): Regeltabelle
// ändert nur ihre Regel, ein Knoten je Gruppe mit Hauptschalter, „Regel einstellen…“ springt zur Regel, Felder
// unter dem Editor rücken mit. Ohne Modul: Atlas.IDE.Base.Settings.Hosting.Page.Dialog.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulesSettingsDialogTests = class
  public
    /// <summary>„Folgen prüfen …“ (#2602) mit der Wahl „Einschalten“ schreibt die Regel in die Datei.</summary>
    [Test]
    procedure PreviewButtonEnablesRule;
    [Test]
    procedure DialogRuleTableChangesOnlyThatRule;
    /// <summary>Die Dialoge der Einstellungsdateien zeigen die Prüfregeln mit einem Knoten je Gruppe (#909).
    /// </summary>
    [Test]
    procedure DialogRulesByGroupNodes;
    /// <summary>#1296: Wächst der Regel-Editor mit der markierten Regel, rücken die Felder darunter nach statt
    /// überdeckt zu werden.</summary>
    [Test]
    procedure DialogRuleEditorPushesFieldsDown;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  System.Math,
  Vcl.Controls,
  Atlas.Plugin.Settings.Schema,
  Atlas.Plugin.Settings.SchemaData,
  Atlas.Plugin.Settings.Layers,
  Atlas.IDE.Rules.RuleEditor.Hosting.Editor,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Providers.Table,
  Atlas.IDE.Rules.RuleEditor.Hosting.DialogPart,
  Atlas.IDE.Base.Foundation.RuleEditor,
  Atlas.IDE.Base.Settings.Hosting.RuleDialog,
  Atlas.IDE.Rules.Adapters.DialogProvider;

{ TAtlasRulesSettingsDialogTests }

/// <summary>Dienste wie in der Shell, ohne Widersprüche; APreview nil = ohne „Folgen prüfen …“.</summary>
function Services(const APreview: TAtlasRulePreviewReview): TAtlasRuleEditorServices;
var
  mOn: Boolean;
begin
  mOn := Assigned(APreview);
  Result := Default(TAtlasRuleEditorServices);
  Result.Table := TAtlasRuleTableProvider.Create;
  Result.PreviewAvailable :=
    function: Boolean
    begin
      Result := mOn;
    end;
  Result.Preview := APreview;
end;

/// <summary>Erzeugt je Dialog einen Regel-Editor mit AServices.</summary>
function Factory(const AServices: TAtlasRuleEditorServices): TAtlasRuleEditorFactory;
var
  mServices: TAtlasRuleEditorServices;
begin
  mServices := AServices;
  Result :=
    function(const AHost: IAtlasRuleEditorHost): IAtlasRuleEditorPart
    begin
      Result := TAtlasRuleEditorPart.Create(AHost, mServices);
    end;
end;

/// <summary>Dialog von Base über AModel zur Datei AFileName mit dem Regel-Editor des Moduls.</summary>
function NewDialog(AModel: TAtlasSettingsModel; const AFileName: string;
  const APreview: TAtlasRulePreviewReview = nil): TAtlasRuleSettingsDialog;
var
  mProvider: IAtlasRuleEditorProvider;
begin
  mProvider := TAtlasRulesDialogProvider.Create(Factory(Services(APreview)));
  Result := TAtlasRuleSettingsDialog.CreateWithRules(nil, AModel, AFileName, mProvider);
end;

/// <summary>Regel-Editor auf der gezeigten Seite.</summary>
function EditorOf(ADialog: TAtlasRuleSettingsDialog): TAtlasRulesEditor;
begin
  Result := ADialog.RuleControl as TAtlasRulesEditor;
end;

procedure TAtlasRulesSettingsDialogTests.PreviewButtonEnablesRule;
const
  cCatalogText = '{"rules": [{"id": "no-with", "name": "Kein with", "category": "code-smell", "severity": "off"}]}';
var
  mModel: TAtlasSettingsModel;
  mDialog: TAtlasRuleSettingsDialog;
  mCatalog: TJSONValue;
  mAsked: string;
  mPreview: TAtlasRulePreviewReview;
begin
  mAsked := '';
  mPreview :=
    procedure(const ARule, AEntryJson: string; const AEnable: TProc)
    begin
      mAsked := ARule;
      AEnable();
    end;
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mModel := TAtlasSettingsModel.Create(TAtlasSettingsSchema.Fields(AtlasSchemaJson), '{}', '', False);
  try
    mDialog := NewDialog(mModel, 'C:\P\atlas.json', mPreview);
    try
      mDialog.Catalog := mCatalog;
      mDialog.HandleNeeded;
      Assert.IsTrue(mDialog.SelectRule('no-with'));
      EditorOf(mDialog).PreviewButton.OnPreview(nil, 'no-with', '');
      Assert.AreEqual('no-with', mAsked);
      Assert.Contains(mModel.ResultText, '"no-with"');
    finally
      mDialog.Free;
    end;
  finally
    mModel.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasRulesSettingsDialogTests.DialogRuleTableChangesOnlyThatRule;
const
  cText = '{' + #13#10 + '  "rules": {' + #13#10 + '    "no-with": "error" // streng' + #13#10 + '  }' + #13#10 + '}';
var
  mModel: TAtlasSettingsModel;
  mDialog: TAtlasRuleSettingsDialog;
  mCatalog: TJSONValue;
begin
  mCatalog := TJSONObject.ParseJSONValue('{"rules": [{"id": "no-with", "name": "Kein with", "category": "code-smell",' +
    ' "severity": "warning"}, {"id": "empty-except", "name": "Leeres except", "category": "bug",' +
    ' "severity": "error"}]}');
  mModel := TAtlasSettingsModel.Create(TAtlasSettingsSchema.Fields(AtlasSchemaJson), cText, '', False);
  try
    mDialog := NewDialog(mModel, 'C:\P\atlas.json');
    try
      mDialog.Catalog := mCatalog;
      // Mit Fenster: Erst dann hat der Behälter seine Breite; ohne war die Prüfung der Breite wertlos.
      mDialog.HandleNeeded;
      Assert.IsTrue(mDialog.SelectPage(mModel.Fields[mModel.IndexOf('rules')].Page));
      Assert.AreEqual(2, Integer(EditorOf(mDialog).List.Items.Count));
      Assert.IsTrue(EditorOf(mDialog).Parent.ClientWidth > 400, 'Behälter breit');
      // AutoSize ohne Align ließ den Editor auf die Breite eines leeren Panels schrumpfen.
      Assert.IsTrue(EditorOf(mDialog).Left + EditorOf(mDialog).Width >= EditorOf(mDialog).Parent.ClientWidth - 50,
        'Regel-Editor in voller Breite');
      Assert.IsTrue(EditorOf(mDialog).SetRuleSeverity('no-with', 'off'));
      Assert.AreEqual(StringReplace(cText, '"error"', '"off"', []), mModel.ResultText);
      Assert.IsFalse(EditorOf(mDialog).SetRuleSeverity('unbekannt', 'off'));
    finally
      mDialog.Free;
    end;
  finally
    mModel.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasRulesSettingsDialogTests.DialogRulesByGroupNodes;
const
  cCatalogText = '{"rules": [{"id": "magic-number", "name": "Magische Zahl", "category": "code-smell",' +
    ' "severity": "hint", "group": "style"}, {"id": "lock-without-finally", "name": "Sperre ohne finally",' +
    ' "category": "bug", "severity": "warning", "group": "threads"}]}';
var
  mModel: TAtlasSettingsModel;
  mDialog: TAtlasRuleSettingsDialog;
  mCatalog: TJSONValue;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mModel := TAtlasSettingsModel.Create(TAtlasSettingsSchema.Fields(AtlasSchemaJson), '{}', '', True);
  try
    mDialog := NewDialog(mModel, 'C:\Users\X\settings.json');
    try
      mDialog.Catalog := mCatalog;
      // Unter der Seite mit "rules" je Gruppe ein Knoten (Aufbau wie früher in Tools › Optionen).
      Assert.IsNotNull(mDialog.GroupNode('threads'));
      Assert.IsNotNull(mDialog.GroupNode('style'));
      Assert.AreEqual(mModel.Fields[mModel.IndexOf('rules')].Page, mDialog.GroupNode('threads').Parent.Text);
      // Knoten der Gruppe: nur ihre Regeln; der Hauptschalter schreibt "group:threads".
      mDialog.HandleNeeded;
      mDialog.PageTree.Selected := mDialog.GroupNode('threads');
      Assert.AreEqual('threads', EditorOf(mDialog).FixedGroup);
      Assert.AreEqual(1, Integer(EditorOf(mDialog).List.Items.Count));
      Assert.IsTrue(EditorOf(mDialog).Left + EditorOf(mDialog).Width >= EditorOf(mDialog).Parent.ClientWidth - 50,
        'Regel-Editor der Gruppe in voller Breite');
      EditorOf(mDialog).Master.Checked := False;
      Assert.Contains(mModel.ResultText, '"group:threads"');
      // „Regel einstellen…“: Knoten der Gruppe der Regel, die Regel markiert.
      Assert.IsTrue(mDialog.SelectRule('magic-number'));
      Assert.AreSame(mDialog.GroupNode('style'), mDialog.PageTree.Selected);
      Assert.AreEqual('style', EditorOf(mDialog).FixedGroup);
      Assert.IsNotNull(EditorOf(mDialog).List.Selected);
      Assert.AreEqual('magic-number', EditorOf(mDialog).List.Selected.Caption);
      Assert.IsFalse(mDialog.SelectRule('unbekannt'));
    finally
      mDialog.Free;
    end;
  finally
    mModel.Free;
    mCatalog.Free;
  end;
end;

/// <summary>Abstand des nächsten Steuerelements unter AEditor zu dessen Unterkante; MaxInt ohne.</summary>
function SpaceBelow(ABox: TWinControl; AEditor: TControl): Integer;
var
  mIndex: Integer;
  mControl: TControl;
begin
  Result := MaxInt;
  for mIndex := 0 to ABox.ControlCount - 1 do
  begin
    mControl := ABox.Controls[mIndex];
    if (mControl <> AEditor) and (mControl.Top > AEditor.Top) then
    begin
      Result := Min(Result, mControl.Top - (AEditor.Top + AEditor.Height));
    end;
  end;
end;

procedure TAtlasRulesSettingsDialogTests.DialogRuleEditorPushesFieldsDown;
const
  cCatalogText = '{"rules": [{"id": "magic-number", "name": "Magische Zahl", "category": "code-smell",' +
    ' "severity": "hint", "group": "style", "description": "Zahl ohne Namen", "bad": "X := 42;",' +
    ' "good": "X := Answer;", "options": [{"name": "ignore", "type": "string-list", "default": ["0"]},' +
    ' {"name": "maxDigits", "type": "integer", "default": 3}], "experimental": true},' +
    ' {"id": "no-with", "name": "Kein with", "category": "code-smell", "severity": "warning"}]}';
var
  mModel: TAtlasSettingsModel;
  mDialog: TAtlasRuleSettingsDialog;
  mCatalog: TJSONValue;
  mEditor: TAtlasRulesEditor;
  mBox: TWinControl;
  mBefore, mSpacing, mBelow: Integer;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mModel := TAtlasSettingsModel.Create(TAtlasSettingsSchema.Fields(AtlasSchemaJson), '{}', '', False);
  try
    mDialog := NewDialog(mModel, 'C:\P\atlas.json');
    try
      mDialog.Catalog := mCatalog;
      mDialog.HandleNeeded;
      Assert.IsTrue(mDialog.SelectPage(mModel.Fields[mModel.IndexOf('rules')].Page));
      mEditor := EditorOf(mDialog);
      mBox := mEditor.Parent;
      // Abstand des ersten Steuerelements unter dem Editor zu seiner Unterkante beim Aufbau.
      mSpacing := SpaceBelow(mBox, mEditor);
      Assert.IsTrue(mSpacing < MaxInt, 'Zustand und Zurücksetzen von "rules" stehen unter dem Editor');
      Assert.IsTrue(mSpacing >= 0);
      mBefore := mEditor.Height;
      Assert.IsTrue(mEditor.SelectRule('magic-number'));
      Assert.IsTrue(mEditor.Height > mBefore, 'Optionen und Beispiele lassen den Editor wachsen');
      mBelow := SpaceBelow(mBox, mEditor);
      Assert.AreEqual(mSpacing, mBelow, 'Felder darunter rücken mit dem Editor nach unten');
      // Zurück zu einer Regel ohne Optionen: Die Felder rücken wieder hoch.
      Assert.IsTrue(mEditor.SelectRule('no-with'));
      mBelow := SpaceBelow(mBox, mEditor);
      Assert.AreEqual(mSpacing, mBelow, 'Felder darunter rücken mit dem Editor wieder hoch');
    finally
      mDialog.Free;
    end;
  finally
    mModel.Free;
    mCatalog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulesSettingsDialogTests);

end.
