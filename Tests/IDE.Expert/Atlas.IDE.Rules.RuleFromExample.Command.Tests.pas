unit Atlas.IDE.Rules.RuleFromExample.Command.Tests;

// Tests für den Ablauf von „Regel daraus …“ (#2609): Stelle des Cursors an den Server, Antwort lesen, Dialog zeigen,
// je nach Wahl nichts tun, in die Projektdatei (ohne Projekt in die globale) eintragen oder danach den Regel-Editor
// öffnen, und das Eintragen in eine vorhandene Datei, in der Kommentare und andere Schlüssel bleiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRuleFromExampleCommandTests = class
  private
    FLanguage: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsHaveFileLineAndCharacter;
    [Test]
    procedure AnswerWithSymbolIsRead;
    [Test]
    procedure AnswerWithUsedUnitIsRead;
    [Test]
    procedure AnswerWithoutSuggestionIsRead;
    [Test]
    procedure TextThatIsNoAnswerIsRefused;
    [Test]
    procedure WithoutEditorSaysSo;
    [Test]
    procedure AsksServerForTheCaret;
    [Test]
    procedure ServerNotStartedIsReported;
    [Test]
    procedure NoAnswerIsReported;
    [Test]
    procedure NothingAtTheCaretIsReported;
    [Test]
    procedure DialogGetsExampleDraftAndTarget;
    [Test]
    procedure CancelWritesNothing;
    [Test]
    procedure WriteGoesIntoProjectFile;
    [Test]
    procedure WriteAndOpenShowsTheRule;
    [Test]
    procedure WithoutProjectGoesIntoGlobalFileWithHint;
    [Test]
    procedure WithoutAnyFileSaysSoAndShowsNoDialog;
    [Test]
    procedure FailedWriteIsReported;
    [Test]
    procedure WriteKeepsCommentsAndOtherKeysOfExistingFile;
    [Test]
    procedure WriteEnablesDisabledRuleInExistingFile;
    [Test]
    procedure UsesDraftBecomesLayerInProjectFile;
    [Test]
    procedure DialogProbeCountsOnlyTheDraft;
    [Test]
    procedure DialogProbeSkipsUnusableDraft;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Localization.Strings,
  System.JSON,
  Atlas.Plugin.Settings.JsonText,
  Atlas.IDE.Rules.RuleFromExample.Contract,
  Atlas.IDE.Rules.RuleFromExample.Command;

const
  cSymbolAnswer =
    '{"kind":"symbol","name":"System.Classes.TThread.Queue","written":"TThread.Queue","symbolKind":"routine",' +
    '"firstArgument":"nil","overloads":2,"unit":"System.Classes"}';
  cUsesAnswer = '{"kind":"uses","name":"Vcl.Dialogs","written":"Vcl.Dialogs","unit":"Vcl.Dialogs"}';
  cProjectFile = '/work/Demo/atlas.json';
  cGlobalFile = '/home/user/settings.json';

type
  /// <summary>Spielt Server, Dialog, Dateien und Meldungsansicht und hält fest, was der Ablauf damit tut.</summary>
  TFake = class
  public
    Commands: TList<string>;
    Arguments: TList<string>;
    Answer: string;
    Accepts: Boolean;
    HasEditor: Boolean;
    Namespace: string;
    ProjectFile: string;
    GlobalFile: string;
    ProjectText: string;
    GlobalText: string;
    WriteResult: Boolean;
    Choice: TAtlasRuleDraftChoice;
    Messages: TList<string>;
    ShownExample: TAtlasRuleExample;
    ShownDraft: TAtlasRuleDraft;
    ShownTarget: TAtlasRuleDraftTarget;
    ShownNewRun: TAtlasRuleDraftNewRun;
    Probes: TList<string>;
    Shown: Integer;
    Written: TList<string>;
    WrittenTo: TList<string>;
    ShownRule: string;
    constructor Create;
    destructor Destroy; override;
    function Services: TAtlasRuleFromExampleServices;
    procedure AddServerServices(var AServices: TAtlasRuleFromExampleServices);
    procedure AddFileServices(var AServices: TAtlasRuleFromExampleServices);
    procedure AddDialogServices(var AServices: TAtlasRuleFromExampleServices);
  end;

constructor TFake.Create;
begin
  inherited Create;
  Commands := TList<string>.Create;
  Arguments := TList<string>.Create;
  Messages := TList<string>.Create;
  Written := TList<string>.Create;
  WrittenTo := TList<string>.Create;
  Probes := TList<string>.Create;
  Accepts := True;
  HasEditor := True;
  Namespace := 'Demo.UI.*';
  ProjectFile := cProjectFile;
  GlobalFile := cGlobalFile;
  ProjectText := '{}';
  GlobalText := '{}';
  WriteResult := True;
  Choice := TAtlasRuleDraftChoice.Write;
  Answer := cSymbolAnswer;
end;

destructor TFake.Destroy;
begin
  Probes.Free;
  WrittenTo.Free;
  Written.Free;
  Messages.Free;
  Arguments.Free;
  Commands.Free;
  inherited Destroy;
end;

/// <summary>Rules aus dem Text einer Einstellungsdatei: Wert von "rules" als JSON-Text; '' ohne.</summary>
function RulesOf(const AText: string): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TAtlasJsonText.Parse(AText);
  try
    Result := TAtlasJsonText.ValueAt(mRoot, 'rules');
  finally
    mRoot.Free;
  end;
end;

procedure TFake.AddServerServices(var AServices: TAtlasRuleFromExampleServices);
var
  mSelf: TFake;
begin
  mSelf := Self;
  AServices.Ask :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      mSelf.Commands.Add(ACommand);
      mSelf.Arguments.Add(AArgumentsJson);
      Result := mSelf.Accepts;
      if Result then
      begin
        ADone(mSelf.Answer);
      end;
    end;
  AServices.Caret :=
    function(out AFileName: string; out ALine, ACharacter: Integer): Boolean
    begin
      AFileName := '/work/Demo/Demo.UI.Kunden.pas';
      ALine := 211;
      ACharacter := 14;
      Result := mSelf.HasEditor;
    end;
  AServices.ActiveNamespace :=
    function: string
    begin
      Result := mSelf.Namespace;
    end;
end;

procedure TFake.AddFileServices(var AServices: TAtlasRuleFromExampleServices);
var
  mSelf: TFake;
begin
  mSelf := Self;
  AServices.ProjectFile :=
    function: string
    begin
      Result := mSelf.ProjectFile;
    end;
  AServices.ProjectRules :=
    function: string
    begin
      Result := RulesOf(mSelf.ProjectText);
    end;
  AServices.WriteProject :=
    function(const APath, AJson: string): Boolean
    begin
      Result := mSelf.WriteResult;
      if Result then
      begin
        mSelf.ProjectText := TAtlasJsonText.SetValue(mSelf.ProjectText, APath, AJson);
        mSelf.Written.Add(APath);
        mSelf.WrittenTo.Add('project');
      end;
    end;
  AServices.GlobalFile :=
    function: string
    begin
      Result := mSelf.GlobalFile;
    end;
  AServices.GlobalRules :=
    function: string
    begin
      Result := RulesOf(mSelf.GlobalText);
    end;
  AServices.WriteGlobal :=
    function(const APath, AJson: string): Boolean
    begin
      Result := mSelf.WriteResult;
      if Result then
      begin
        mSelf.GlobalText := TAtlasJsonText.SetValue(mSelf.GlobalText, APath, AJson);
        mSelf.Written.Add(APath);
        mSelf.WrittenTo.Add('global');
      end;
    end;
end;

procedure TFake.AddDialogServices(var AServices: TAtlasRuleFromExampleServices);
var
  mSelf: TFake;
begin
  mSelf := Self;
  AServices.NewRun :=
    function(const ARule, AEntryJson: string): IAtlasRuleDraftRun
    begin
      Result := nil;
      mSelf.Probes.Add(ARule + ' ' + AEntryJson);
    end;
  AServices.Show :=
    function(const AExample: TAtlasRuleExample; var ADraft: TAtlasRuleDraft; const ATarget: TAtlasRuleDraftTarget;
      const ANewRun: TAtlasRuleDraftNewRun): TAtlasRuleDraftChoice
    begin
      Inc(mSelf.Shown);
      mSelf.ShownExample := AExample;
      mSelf.ShownDraft := ADraft;
      mSelf.ShownTarget := ATarget;
      mSelf.ShownNewRun := ANewRun;
      ADraft.Message := 'Hauptthread-Dienst verwenden';
      if ADraft.Kind = TAtlasRuleExampleKind.Symbol then
      begin
        ADraft.Units := 'Demo.UI.*; !Demo.Core.MainThread';
      end;
      Result := mSelf.Choice;
    end;
  AServices.ShowRule :=
    procedure(ARule: string)
    begin
      mSelf.ShownRule := ARule;
    end;
  AServices.Message :=
    procedure(AText: string)
    begin
      mSelf.Messages.Add(AText);
    end;
end;

function TFake.Services: TAtlasRuleFromExampleServices;
begin
  Result := Default(TAtlasRuleFromExampleServices);
  AddServerServices(Result);
  AddFileServices(Result);
  AddDialogServices(Result);
end;

procedure TAtlasRuleFromExampleCommandTests.Setup;
begin
  FLanguage := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasRuleFromExampleCommandTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FLanguage);
end;

procedure TAtlasRuleFromExampleCommandTests.ArgumentsHaveFileLineAndCharacter;
var
  mJson: string;
begin
  mJson := TAtlasRuleFromExampleCommand.ArgumentsJson('C:\Demo\A.pas', 4, 9);
  Assert.IsTrue(mJson.StartsWith('[{'), 'eine Liste mit einem Objekt');
  Assert.IsTrue(mJson.Contains('"file":"C:\\Demo\\A.pas"'));
  Assert.IsTrue(mJson.Contains('"line":4'));
  Assert.IsTrue(mJson.Contains('"character":9'));
end;

procedure TAtlasRuleFromExampleCommandTests.AnswerWithSymbolIsRead;
var
  mExample: TAtlasRuleExample;
begin
  Assert.IsTrue(TAtlasRuleFromExampleCommand.ParseAnswer(cSymbolAnswer, mExample));
  Assert.IsTrue(mExample.Kind = TAtlasRuleExampleKind.Symbol);
  Assert.AreEqual('System.Classes.TThread.Queue', mExample.Name);
  Assert.AreEqual('TThread.Queue', mExample.Written);
  Assert.AreEqual('routine', mExample.SymbolKind);
  Assert.AreEqual('nil', mExample.FirstArgument);
  Assert.AreEqual(2, mExample.Overloads);
  Assert.AreEqual('System.Classes', mExample.DeclaringUnit);
end;

procedure TAtlasRuleFromExampleCommandTests.AnswerWithUsedUnitIsRead;
var
  mExample: TAtlasRuleExample;
begin
  Assert.IsTrue(TAtlasRuleFromExampleCommand.ParseAnswer(cUsesAnswer, mExample));
  Assert.IsTrue(mExample.Kind = TAtlasRuleExampleKind.UsedUnit);
  Assert.AreEqual('Vcl.Dialogs', mExample.Name);
  Assert.AreEqual(1, mExample.Overloads, 'ohne Angabe eine Deklaration');
end;

procedure TAtlasRuleFromExampleCommandTests.AnswerWithoutSuggestionIsRead;
var
  mExample: TAtlasRuleExample;
begin
  Assert.IsTrue(TAtlasRuleFromExampleCommand.ParseAnswer('{"kind":"none"}', mExample));
  Assert.IsTrue(mExample.Kind = TAtlasRuleExampleKind.None);
  Assert.IsTrue(TAtlasRuleFromExampleCommand.ParseAnswer('{"kind":"was-anderes"}', mExample));
  Assert.IsTrue(mExample.Kind = TAtlasRuleExampleKind.None, 'Eine unbekannte Art ist kein Vorschlag');
end;

procedure TAtlasRuleFromExampleCommandTests.TextThatIsNoAnswerIsRefused;
var
  mExample: TAtlasRuleExample;
begin
  Assert.IsFalse(TAtlasRuleFromExampleCommand.ParseAnswer('', mExample));
  Assert.IsFalse(TAtlasRuleFromExampleCommand.ParseAnswer('kein json', mExample));
  Assert.IsFalse(TAtlasRuleFromExampleCommand.ParseAnswer('[1,2]', mExample));
end;

procedure TAtlasRuleFromExampleCommandTests.WithoutEditorSaysSo;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.HasEditor := False;
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(0, Integer(mFake.Commands.Count), 'ohne Editor keine Anfrage');
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.IsTrue(mFake.Messages[0].Contains('Editor'));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.AsksServerForTheCaret;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(1, Integer(mFake.Commands.Count));
    Assert.AreEqual('atlas.server.ruleExample', mFake.Commands[0]);
    Assert.IsTrue(mFake.Arguments[0].Contains('"line":211'));
    Assert.IsTrue(mFake.Arguments[0].Contains('"character":14'));
    Assert.IsTrue(mFake.Arguments[0].Contains('Demo.UI.Kunden.pas'));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.ServerNotStartedIsReported;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Accepts := False;
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(0, mFake.Shown);
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.IsTrue(mFake.Messages[0].Contains('Server'));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.NoAnswerIsReported;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Answer := '';
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(0, mFake.Shown);
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.IsTrue(mFake.Messages[0].Contains('Server'));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.NothingAtTheCaretIsReported;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Answer := '{"kind":"none"}';
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(0, mFake.Shown, 'Ohne Vorschlag kein Dialog');
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.IsTrue(mFake.Messages[0].Contains('kein Symbol'));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.DialogGetsExampleDraftAndTarget;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(1, mFake.Shown);
    Assert.AreEqual('TThread.Queue', mFake.ShownExample.Written);
    Assert.AreEqual('System.Classes.TThread.Queue', mFake.ShownDraft.Name);
    Assert.IsTrue(mFake.ShownDraft.OnlyWithArgument);
    Assert.AreEqual(cProjectFile, mFake.ShownTarget.FileName);
    Assert.IsFalse(mFake.ShownTarget.IsGlobal);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.CancelWritesNothing;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRuleDraftChoice.Cancel;
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(1, mFake.Shown);
    Assert.AreEqual(0, Integer(mFake.Written.Count));
    Assert.AreEqual(0, Integer(mFake.Messages.Count));
    Assert.AreEqual('{}', mFake.ProjectText);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.WriteGoesIntoProjectFile;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(1, Integer(mFake.Written.Count));
    Assert.AreEqual('rules.forbidden-symbol', mFake.Written[0]);
    Assert.AreEqual('project', mFake.WrittenTo[0]);
    Assert.IsTrue(mFake.ProjectText.Contains('"System.Classes.TThread.Queue"'));
    Assert.IsTrue(mFake.ProjectText.Contains('Hauptthread-Dienst verwenden'), 'Der Eintrag ist der aus dem Dialog');
    Assert.IsTrue(mFake.ProjectText.Contains('!Demo.Core.MainThread'));
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.IsTrue(mFake.Messages[0].Contains('atlas.json'));
    Assert.AreEqual('', mFake.ShownRule, 'Der Regel-Editor öffnet sich nur auf Wunsch');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.WriteAndOpenShowsTheRule;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRuleDraftChoice.WriteAndOpen;
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(1, Integer(mFake.Written.Count));
    Assert.AreEqual('forbidden-symbol', mFake.ShownRule);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.WithoutProjectGoesIntoGlobalFileWithHint;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.ProjectFile := '';
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.IsTrue(mFake.ShownTarget.IsGlobal, 'Der Dialog sagt, dass der Eintrag für alle Projekte gilt');
    Assert.AreEqual(cGlobalFile, mFake.ShownTarget.FileName);
    Assert.AreEqual('global', mFake.WrittenTo[0]);
    Assert.AreEqual('{}', mFake.ProjectText);
    Assert.IsTrue(mFake.GlobalText.Contains('"System.Classes.TThread.Queue"'));
    Assert.IsTrue(mFake.Messages[0].Contains('alle Projekte'), 'Hinweis in der Meldungsansicht');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.WithoutAnyFileSaysSoAndShowsNoDialog;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.ProjectFile := '';
    mFake.GlobalFile := '';
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(0, mFake.Shown);
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.IsTrue(mFake.Messages[0].Contains('Einstellungsdatei'));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.FailedWriteIsReported;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.WriteResult := False;
    mFake.Choice := TAtlasRuleDraftChoice.WriteAndOpen;
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.IsTrue(mFake.Messages[0].Contains('nicht geschrieben'));
    Assert.IsTrue(mFake.Messages[0].Contains('atlas.json'));
    Assert.AreEqual('', mFake.ShownRule, 'Ohne Eintrag gibt es nichts zu öffnen');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.WriteKeepsCommentsAndOtherKeysOfExistingFile;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.ProjectText := '{' + #10 +
      '  // Regeln des Projekts' + #10 +
      '  "profile": "strict",' + #10 +
      '  "rules": {' + #10 +
      '    "forbidden-symbol": {"severity": "hint", "symbols": [{"name": "System.SysUtils.Sleep"}]},' + #10 +
      '    "unit-length": "warning"' + #10 +
      '  }' + #10 +
      '}';
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual(1, Integer(mFake.Written.Count));
    Assert.IsTrue(mFake.ProjectText.Contains('"profile": "strict"'), 'andere Schlüssel bleiben');
    Assert.IsTrue(mFake.ProjectText.Contains('"unit-length": "warning"'), 'andere Regeln bleiben');
    Assert.IsTrue(mFake.ProjectText.Contains('System.SysUtils.Sleep'), 'der vorhandene Eintrag bleibt');
    Assert.IsTrue(mFake.ProjectText.Contains('System.Classes.TThread.Queue'), 'der neue steht dabei');
    Assert.IsTrue(mFake.ProjectText.IndexOf('System.SysUtils.Sleep') <
      mFake.ProjectText.IndexOf('System.Classes.TThread.Queue'), 'der neue steht hinter dem alten');
    Assert.IsTrue(mFake.ProjectText.Contains('"severity":"hint"') or mFake.ProjectText.Contains('"severity": "hint"'),
      'der Schweregrad der Regel bleibt');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.WriteEnablesDisabledRuleInExistingFile;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.ProjectText := '{"rules": {"forbidden-symbol": "off"}}';
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.IsFalse(mFake.ProjectText.Contains('"off"'), 'Die abgeschaltete Regel ist eingeschaltet');
    Assert.IsTrue(mFake.ProjectText.Contains('"severity":"warning"'));
    Assert.IsTrue(mFake.ProjectText.Contains('System.Classes.TThread.Queue'));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.UsesDraftBecomesLayerInProjectFile;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Answer := cUsesAnswer;
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    Assert.AreEqual('Demo.UI.*', mFake.ShownDraft.Units, 'Die Schicht gilt im Namensraum der Unit im Editor');
    Assert.AreEqual('rules.forbidden-uses', mFake.Written[0]);
    Assert.IsTrue(mFake.ProjectText.Contains('"from":"Demo.UI.*"'));
    Assert.IsTrue(mFake.ProjectText.Contains('"deny":["Vcl.Dialogs"]'));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.DialogProbeCountsOnlyTheDraft;
var
  mFake: TFake;
  mDraft: TAtlasRuleDraft;
begin
  mFake := TFake.Create;
  try
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    mDraft := mFake.ShownDraft;
    Assert.IsNull(mFake.ShownNewRun(mDraft), 'Der Dienst der Shell liefert hier keinen Lauf');
    Assert.AreEqual(1, Integer(mFake.Probes.Count), 'Der Dialog fragt über den Dienst der Shell');
    Assert.IsTrue(mFake.Probes[0].StartsWith('forbidden-symbol {'), 'die Regel und ihr Eintrag');
    Assert.IsTrue(mFake.Probes[0].Contains('"symbols":[{'), 'nur der Entwurf, keine vorhandenen Einträge');
    Assert.IsTrue(mFake.Probes[0].Contains('"System.Classes.TThread.Queue"'));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRuleFromExampleCommandTests.DialogProbeSkipsUnusableDraft;
var
  mFake: TFake;
  mDraft: TAtlasRuleDraft;
begin
  mFake := TFake.Create;
  try
    TAtlasRuleFromExampleCommand.Run(mFake.Services);
    mDraft := mFake.ShownDraft;
    mDraft.Name := '';
    Assert.IsNull(mFake.ShownNewRun(mDraft));
    Assert.AreEqual(0, Integer(mFake.Probes.Count), 'Für einen unbrauchbaren Entwurf wird nichts gezählt');
  finally
    mFake.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuleFromExampleCommandTests);

end.
