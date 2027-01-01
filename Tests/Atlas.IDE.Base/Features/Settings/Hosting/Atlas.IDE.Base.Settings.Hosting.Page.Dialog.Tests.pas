unit Atlas.IDE.Base.Settings.Hosting.Page.Dialog.Tests;

// Tests der Dialoge der Einstellungsdateien ohne das Modul Prüfregeln; mit Regel-Editor in
// Atlas.IDE.Rules.RuleEditor.Hosting.DialogPart.Tests (#1755).

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Regeldialog der Einstellungen.</summary>
  [TestFixture]
  TAtlasSettingsPageDialogTests = class
  public
    [Test]
    procedure DialogShowsOriginAndResetsToGlobal;
    /// <summary>Ohne das Modul Prüfregeln (#1755): "rules" als JSON-Text, keine Knoten je Gruppe, kein Regel-Editor.
    /// </summary>
    [Test]
    procedure DialogWithoutRulesModuleShowsJson;
    [Test]
    procedure DialogValidatesBeforeSaving;
    /// <summary>Treffer der Suche über die Optionen: Der Dialog der globalen Datei zeigt die Seite der Einstellung;
    /// ein Glied eines als Ganzes bearbeiteten Objekts zeigt das Objekt.</summary>
    [Test]
    procedure SelectFieldShowsPageOfSetting;
    /// <summary>Die erste Seite baut schon der Konstruktor: Mit OnChoices zeigt sie die Auswahl trotzdem.</summary>
    [Test]
    procedure ChoicesReachTheFirstPage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Choices,
  Atlas.Plugin.Settings.Scopes,
  Atlas.Vcl.Options.FileDialog,
  Atlas.Plugin.Settings.Schema,
  Atlas.Plugin.Settings.SchemaData,
  Atlas.Plugin.Settings.Layers,
  Atlas.Plugin.Settings.Validation,
  Vcl.Controls,
  Vcl.StdCtrls;

{ TAtlasSettingsPageDialogTests }

procedure TAtlasSettingsPageDialogTests.DialogShowsOriginAndResetsToGlobal;
var
  mModel: TAtlasSettingsModel;
  mDialog: TAtlasProjectSettingsDialog;
begin
  mModel := TAtlasSettingsModel.Create(TAtlasSettingsSchema.Fields(AtlasSchemaJson), '{"language": "en"}',
    '{"language": "de", "encoding": "windows-1252"}', False);
  try
    mDialog := TAtlasProjectSettingsDialog.CreateDialog(nil, mModel, 'C:\P\atlas.json');
    try
      Assert.IsTrue(mDialog.SelectPage('Allgemein'));
      Assert.IsTrue(Pos('Projekt', mDialog.StateText('language')) > 0);
      Assert.IsTrue(Pos('windows-1252', mDialog.StateText('encoding')) > 0, 'global geerbt');
      mModel.Reset(mModel.IndexOf('language'));
      Assert.AreEqual('{}', mModel.ResultText);
    finally
      mDialog.Free;
    end;
  finally
    mModel.Free;
  end;
end;
/// <summary>Ein TMemo unter AParent, dessen Text ATerm enthält.</summary>
function HasMemoWith(AParent: TWinControl; const ATerm: string): Boolean;
var
  mIndex: Integer;
  mControl: TControl;
begin
  Result := False;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mControl := AParent.Controls[mIndex];
    if (mControl is TMemo) and (Pos(ATerm, TMemo(mControl).Lines.Text) > 0) then
    begin
      Exit(True);
    end;
    if (mControl is TWinControl) and HasMemoWith(TWinControl(mControl), ATerm) then
    begin
      Exit(True);
    end;
  end;
end;
procedure TAtlasSettingsPageDialogTests.DialogWithoutRulesModuleShowsJson;
var
  mModel: TAtlasSettingsModel;
  mDialog: TAtlasProjectSettingsDialog;
begin
  mModel := TAtlasSettingsModel.Create(TAtlasSettingsSchema.Fields(AtlasSchemaJson),
    '{"rules": {"no-with": "error"}}', '', False);
  try
    mDialog := TAtlasProjectSettingsDialog.CreateDialog(nil, mModel, 'C:\P\atlas.json');
    try
      mDialog.HandleNeeded;
      Assert.IsNull(mDialog.GroupNode('threads'), 'ohne Modul keine Knoten je Gruppe');
      Assert.IsTrue(mDialog.SelectPage(mModel.Fields[mModel.IndexOf('rules')].Page));
      Assert.IsTrue(HasMemoWith(mDialog, 'no-with'), '"rules" als JSON-Text');
      Assert.IsFalse(mDialog.SelectRule('no-with'));
    finally
      mDialog.Free;
    end;
  finally
    mModel.Free;
  end;
end;
procedure TAtlasSettingsPageDialogTests.DialogValidatesBeforeSaving;
var
  mModel: TAtlasSettingsModel;
  mDialog: TAtlasProjectSettingsDialog;
  mChecked: Integer;
begin
  mModel := TAtlasSettingsModel.Create(TAtlasSettingsSchema.Fields(AtlasSchemaJson), '{}', '', True);
  try
    mDialog := TAtlasProjectSettingsDialog.CreateDialog(nil, mModel, 'C:\Users\X\settings.json');
    try
      mChecked := 0;
      mDialog.OnValidate :=
        function(const AText: string; out AChecked: Boolean): TArray<TAtlasSettingIssue>
        begin
          Inc(mChecked);
          AChecked := True;
          Result := nil;
        end;
      // Unverändert: nichts zu prüfen.
      Assert.IsTrue(mDialog.Validate);
      Assert.AreEqual(0, mChecked);
      mModel.SetValue(mModel.IndexOf('memoryBudgetMb'), '256');
      Assert.IsTrue(mDialog.Validate);
      Assert.AreEqual(1, mChecked);
      mDialog.ServerChecks := False;
      Assert.IsTrue(mDialog.HintLabel.Visible, 'Hinweis: nur Syntax');
      // Eine Zeile Hinweis: Nach dem Anpassen an die Breite bleibt kein hoher leerer Streifen.
      mDialog.HandleNeeded;
      mDialog.Width := mDialog.Width + 10;
      Assert.IsTrue(mDialog.HintLabel.Height < 60, 'Hinweis ohne leeren Streifen');
    finally
      mDialog.Free;
    end;
  finally
    mModel.Free;
  end;
end;

procedure TAtlasSettingsPageDialogTests.SelectFieldShowsPageOfSetting;
var
  mModel: TAtlasSettingsModel;
  mDialog: TAtlasProjectSettingsDialog;
begin
  mModel := TAtlasSettingsModel.Create(TAtlasSettingsSchema.ForScope(TAtlasSettingsSchema.Fields(AtlasSchemaJson),
    True, TAtlasSettingsScopes.IdeManagedPaths), '{}', '', True);
  try
    mDialog := TAtlasProjectSettingsDialog.CreateDialog(nil, mModel, 'C:\Users\X\settings.json');
    try
      Assert.IsTrue(Length(mDialog.Pages) > 1);
      Assert.AreNotEqual('Eingabehilfen', mDialog.Pages[0]);
      Assert.IsTrue(mDialog.SelectPage(mDialog.Pages[0]));
      Assert.AreEqual('', mDialog.StateText('smartIndent.afterEnter'), 'andere Seite');
      Assert.IsTrue(mDialog.SelectField('smartIndent.afterEnter'));
      Assert.AreNotEqual('', mDialog.StateText('smartIndent.afterEnter'), 'Seite Eingabehilfen gezeigt');
      Assert.IsFalse(mDialog.SelectField('gibtEsNicht.wert'));
    finally
      mDialog.Free;
    end;
  finally
    mModel.Free;
  end;
end;

procedure TAtlasSettingsPageDialogTests.ChoicesReachTheFirstPage;
var
  mModel: TAtlasSettingsModel;
  mDialog: TAtlasProjectSettingsDialog;
  mAsked: Integer;
begin
  mAsked := 0;
  mModel := TAtlasSettingsModel.Create(TAtlasSettingsSchema.Fields(AtlasSchemaJson), '{}', '', False);
  try
    mDialog := TAtlasProjectSettingsDialog.CreateDialog(nil, mModel, 'C:\P\atlas.json');
    try
      mDialog.OnChoices :=
        function(const APath: string): TArray<TAtlasSettingChoice>
        begin
          Inc(mAsked);
          Result := nil;
        end;
      Assert.IsTrue(mAsked > 0, 'Die gezeigte Seite fragt nach der Auswahl');
    finally
      mDialog.Free;
    end;
  finally
    mModel.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsPageDialogTests);

end.
