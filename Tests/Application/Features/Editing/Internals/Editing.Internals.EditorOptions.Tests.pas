unit Editing.Internals.EditorOptions.Tests;

// Optionen der Befehle am Editor: Schalter aus den Einstellungen, Einrückung aus dem Formatstil samt Editor-Optionen.

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Editing.Internals.EditorOptions;

type
  [TestFixture]
  TEditingEditorOptionsTests = class
  private
    FSettings: TServerSettings;
    FOptions: TEditingEditorOptions;
    function SettingsFor(const AUri: string): TServerSettings;
    /// <summary>Einrückung aus tabSize, sonst die Vorgabe.</summary>
    function StyleWith(const AUri: string; const AEditorOptions: TJSONValue): TFormatStyle;
    function NewNamesFor(const AUri: string): TPascalNamePrefixes;
    function ProjectOf(const AUri: string; out AKey: string): TArray<string>;
    function ReadFile(const AFileName: string; out AText: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Einrückung beim Tippen (#1827): Schalter aus den Einstellungen, Ebene aus den Editor-Optionen.
    /// </summary>
    [Test]
    procedure SmartIndentFollowsSettingsAndEditor;
    /// <summary>Hinter then/else/do ohne eigene Beispiele gilt der Stil des Projekts (#3317).</summary>
    [Test]
    procedure ThenDoFollowsTheProject;
    [Test]
    procedure MethodOrderReadsClassCompletion;
    [Test]
    procedure LearnedAndPasteTakeEditorIndent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Semantics.ClassCompletion.Settings,
  Atlas.Common.Semantics.Contract,
  Editing.Contract.EditorCommands,
  Editing.Internals.LearnedSuggestions,
  Editing.Internals.MethodOrder,
  Editing.Internals.PasteAsTypes.Code,
  Editing.Internals.SmartIndent,
  Editing.Internals.SmartIndent.Settings;

const
  cUri = 'file:///C:/Projekt/A.pas';

{ TEditingEditorOptionsTests }

function TEditingEditorOptionsTests.SettingsFor(const AUri: string): TServerSettings;
begin
  Result := FSettings;
end;

function TEditingEditorOptionsTests.StyleWith(const AUri: string; const AEditorOptions: TJSONValue): TFormatStyle;
begin
  Result := FSettings.Formatting;
  if AEditorOptions <> nil then
  begin
    Result.IndentSize := AEditorOptions.GetValue<Integer>('tabSize');
  end;
end;

function TEditingEditorOptionsTests.NewNamesFor(const AUri: string): TPascalNamePrefixes;
begin
  Result := Default(TPascalNamePrefixes);
  Result.FieldPrefix := 'F';
end;

function TEditingEditorOptionsTests.ProjectOf(const AUri: string; out AKey: string): TArray<string>;
begin
  AKey := 'Projekt';
  Result := nil;
end;

function TEditingEditorOptionsTests.ReadFile(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

procedure TEditingEditorOptionsTests.Setup;
var
  mSources: TEditingEditorOptionSources;
begin
  FSettings := TServerSettings.Default;
  mSources := Default(TEditingEditorOptionSources);
  mSources.SettingsFor := SettingsFor;
  mSources.StyleWith := StyleWith;
  mSources.NewNamesFor := NewNamesFor;
  mSources.ProjectOf := ProjectOf;
  mSources.ReadFile := ReadFile;
  FOptions := TEditingEditorOptions.Create(mSources);
end;

procedure TEditingEditorOptionsTests.TearDown;
begin
  FreeAndNil(FOptions);
  FSettings := Default(TServerSettings);
end;

procedure TEditingEditorOptionsTests.SmartIndentFollowsSettingsAndEditor;
var
  mOptions: TSmartIndentOptions;
  mSmartIndent: TSmartIndentSettings;
  mEditor: TJSONValue;
begin
  mEditor := TJSONObject.ParseJSONValue('{"tabSize":4,"insertSpaces":true}');
  try
    Assert.IsTrue(FOptions.SmartIndentFor(cUri, mEditor, mOptions));
    Assert.AreEqual(4, mOptions.IndentSize);
    Assert.IsTrue(FOptions.SmartIndentFor(cUri, nil, mOptions));
    Assert.AreEqual(TServerSettings.Default.Formatting.IndentSize, mOptions.IndentSize);
    mSmartIndent := TSmartIndentSettings.From(FSettings);
    mSmartIndent.Enabled := False;
    mSmartIndent.StoreIn(FSettings);
    Assert.IsFalse(FOptions.SmartIndentFor(cUri, mEditor, mOptions));
  finally
    mEditor.Free;
  end;
end;

procedure TEditingEditorOptionsTests.ThenDoFollowsTheProject;
var
  mOptions: TSmartIndentOptions;
begin
  Assert.IsTrue(FOptions.SmartIndentFor(cUri, nil, mOptions));
  Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Auto, mOptions.AfterThenDo, 'Vorgabe');
  Assert.IsTrue(Assigned(mOptions.ProjectAfterThenDo));
  Assert.AreEqual<TThenDoIndent>(TThenDoIndent.Indent, mOptions.ProjectAfterThenDo(), 'ohne Projekt');
end;

procedure TEditingEditorOptionsTests.MethodOrderReadsClassCompletion;
var
  mCompletion: TClassCompletionSettings;
  mOrder: TMethodOrderOptions;
begin
  mCompletion := TClassCompletionSection.From(FSettings);
  mCompletion.LifecycleFirst := not mCompletion.LifecycleFirst;
  TClassCompletionSection.StoreIn(FSettings, mCompletion);
  FSettings.Formatting.MaxLineLength := 77;
  mOrder := FOptions.MethodOrderFor(cUri);
  Assert.AreEqual(mCompletion.LifecycleFirst, mOrder.LifecycleFirst);
  Assert.AreEqual(77, mOrder.LineLength);
end;

procedure TEditingEditorOptionsTests.LearnedAndPasteTakeEditorIndent;
var
  mEditor: TJSONValue;
begin
  mEditor := TJSONObject.ParseJSONValue('{"tabSize":3}');
  try
    Assert.AreEqual(3, FOptions.LearnedFor(cUri, mEditor).IndentSize);
    Assert.AreEqual(3, FOptions.PasteAsFor(cUri, mEditor).IndentSize);
    Assert.AreEqual('F', FOptions.PasteAsFor(cUri, mEditor).Prefixes.FieldPrefix);
  finally
    mEditor.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingEditorOptionsTests);

end.
