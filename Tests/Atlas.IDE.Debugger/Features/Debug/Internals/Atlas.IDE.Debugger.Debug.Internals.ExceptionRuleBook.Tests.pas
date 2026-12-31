unit Atlas.IDE.Debugger.Debug.Internals.ExceptionRuleBook.Tests;

// Tests für die geltenden Exception-Regeln (#838, #2549): Vorrang und Schalter, Treffer je Sitzung, Vorfahren,
// Anlegen und Entfernen mit Meldung, Regeln des Projekts lesen und schreiben. IDE und Server sind gefälscht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  /// <summary>Gefälschte IDE: merkt Regeln und Meldungen, zählt die Fragen nach Klassen.</summary>
  TAtlasRuleHostFake = class(TInterfacedObject, IAtlasExceptionRuleHost, IAtlasExceptionClassQuery)
  public
    Rules: TAtlasExceptionRuleList;
    /// <summary>Text von "exceptionRules" des Projekts.</summary>
    Project: string;
    FileName: string;
    Messages: Boolean;
    Places: Boolean;
    /// <summary>Meldungen in Reihenfolge, durch „;“ getrennt.</summary>
    Log: string;
    Queries: Integer;
    function Personal: TAtlasExceptionRuleList;
    procedure SavePersonal(const ARules: TAtlasExceptionRuleList; const ASaid: string);
    function ProjectText: string;
    function ProjectFile: string;
    procedure RefreshProject;
    function MessageRulesOn: Boolean;
    function PlaceRulesOn: Boolean;
    function ClassQuery: IAtlasExceptionClassQuery;
    function Said(ASaid: TAtlasExceptionRuleSaid; const AArgs: array of const): string;
    function Symbols(const AClass: string; ATimeoutMs: Cardinal): TArray<TAtlasSymbol>;
    function Entries(const ASymbol: TAtlasSymbol): TArray<TAtlasHierarchyItem>;
    function Supertypes(const AItem: TAtlasHierarchyItem): TArray<TAtlasHierarchyItem>;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasExceptionRuleBookTests = class
  private
    FFolder: string;
    FFake: TAtlasRuleHostFake;
    FHost: IAtlasExceptionRuleHost;
    FBook: IAtlasExceptionRuleBook;
    /// <summary>Aktion für AClass mit der Meldung „kein Wert“; „-“ ohne passende Regel.</summary>
    function Decided(const AClass: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PersonalBeforeProject;
    [Test]
    procedure SwitchesDecideWhichRulesApply;
    [Test]
    procedure CountsHitsPerSession;
    [Test]
    procedure AsksAncestorsOncePerSession;
    [Test]
    procedure AddRuleSavesAndSays;
    [Test]
    procedure RemoveMessageRulesSaysOnlyOnChange;
    [Test]
    procedure IgnoreHereUsesOwnRoutine;
    [Test]
    procedure SaveProjectWritesFile;
    [Test]
    procedure SaveProjectOffOrFailedIsSaid;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.TypInfo,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionAncestors,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionRuleBook;

const
  cProjectRule = '[{"class": "EConvertError", "action": "log"}, {"class": "EProjekt", "action": "continue"}]';

/// <summary>Regel für AClass mit Muster AMessage.</summary>
function Rule(const AClass, AMessage: string; AAction: TAtlasExceptionAction): TAtlasExceptionRule;
begin
  Result := TAtlasExceptionRule.Create(AClass, AMessage, TAtlasMessageMatch.Matches, AAction);
end;

/// <summary>Stapel mit einem eigenen Rahmen unter der RTL.</summary>
function Frames: TAtlasDebugFrames;
begin
  Result := [TAtlasDebugFrame.Create('System.SysUtils.StrToInt', '', 0),
    TAtlasDebugFrame.Create('Kunden.TImport.Lies', 'C:\P\Kunden.pas', 41)];
  Result[1].Own := True;
end;

{ TAtlasRuleHostFake }

function TAtlasRuleHostFake.Personal: TAtlasExceptionRuleList;
begin
  Result := Copy(Rules);
end;

procedure TAtlasRuleHostFake.SavePersonal(const ARules: TAtlasExceptionRuleList; const ASaid: string);
begin
  Rules := Copy(ARules);
  Log := Log + ASaid + ';';
end;

function TAtlasRuleHostFake.ProjectText: string;
begin
  Result := Project;
end;

function TAtlasRuleHostFake.ProjectFile: string;
begin
  Result := FileName;
end;

procedure TAtlasRuleHostFake.RefreshProject;
begin
  Log := Log + 'Refresh;';
end;

function TAtlasRuleHostFake.MessageRulesOn: Boolean;
begin
  Result := Messages;
end;

function TAtlasRuleHostFake.PlaceRulesOn: Boolean;
begin
  Result := Places;
end;

function TAtlasRuleHostFake.ClassQuery: IAtlasExceptionClassQuery;
begin
  Inc(Queries);
  Result := Self;
end;

function TAtlasRuleHostFake.Said(ASaid: TAtlasExceptionRuleSaid; const AArgs: array of const): string;
begin
  Result := GetEnumName(TypeInfo(TAtlasExceptionRuleSaid), Ord(ASaid));
  if ASaid = TAtlasExceptionRuleSaid.ProjectSaved then
  begin
    Result := Result + Format(' %s/%d', AArgs);
  end
  else if Length(AArgs) = 2 then
  begin
    Result := Result + Format(' %s/%s', AArgs);
  end;
end;

function TAtlasRuleHostFake.Symbols(const AClass: string; ATimeoutMs: Cardinal): TArray<TAtlasSymbol>;
var
  mSymbol: TAtlasSymbol;
begin
  mSymbol := Default(TAtlasSymbol);
  mSymbol.Name := AClass;
  mSymbol.Kind := TAtlasExceptionAncestors.cSymbolClass;
  Result := [mSymbol];
end;

function TAtlasRuleHostFake.Entries(const ASymbol: TAtlasSymbol): TArray<TAtlasHierarchyItem>;
var
  mItem: TAtlasHierarchyItem;
begin
  mItem := Default(TAtlasHierarchyItem);
  mItem.Name := ASymbol.Name;
  mItem.Kind := ASymbol.Kind;
  Result := [mItem];
end;

function TAtlasRuleHostFake.Supertypes(const AItem: TAtlasHierarchyItem): TArray<TAtlasHierarchyItem>;
var
  mItem: TAtlasHierarchyItem;
begin
  Result := nil;
  if AItem.Name <> 'EBasis' then
  begin
    mItem := AItem;
    mItem.Name := 'EBasis';
    Result := [mItem];
  end;
end;

{ TAtlasExceptionRuleBookTests }

function TAtlasExceptionRuleBookTests.Decided(const AClass: string): string;
var
  mAction: TAtlasExceptionAction;
begin
  Result := '-';
  if FBook.Decide(FFake.Rules, TAtlasExceptionFacts.Create(AClass, 'kein Wert', 'Kunden.TImport.Lies'), mAction) then
  begin
    Result := GetEnumName(TypeInfo(TAtlasExceptionAction), Ord(mAction));
  end;
end;

procedure TAtlasExceptionRuleBookTests.Setup;
begin
  FFolder := '';
  FFake := TAtlasRuleHostFake.Create;
  FHost := FFake;
  FFake.Messages := True;
  FFake.Places := True;
  FBook := TAtlasExceptionRuleBook.Create(FHost);
end;

procedure TAtlasExceptionRuleBookTests.TearDown;
begin
  FBook := nil;
  FHost := nil;
  FFake := nil;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

procedure TAtlasExceptionRuleBookTests.PersonalBeforeProject;
var
  mAll: TAtlasExceptionRuleList;
begin
  FFake.Rules := [Rule('EConvertError', '', TAtlasExceptionAction.Continue)];
  FFake.Project := cProjectRule;
  Assert.AreEqual(2, Integer(Length(FBook.ProjectRules)));
  mAll := FBook.All;
  Assert.AreEqual(3, Integer(Length(mAll)));
  Assert.IsTrue(mAll[0].Origin = TAtlasExceptionRuleOrigin.Personal);
  Assert.IsTrue(mAll[1].Origin = TAtlasExceptionRuleOrigin.Project);
  Assert.AreEqual('Continue', Decided('EConvertError'));
  Assert.AreEqual('Continue', Decided('EProjekt'));
  Assert.AreEqual('-', Decided('EAbort'));
  FFake.Rules := nil;
  Assert.AreEqual('Log', Decided('EConvertError'));
  // Ein neuer Text der Projektdatei gilt sofort.
  FFake.Project := '';
  Assert.AreEqual('-', Decided('EConvertError'));
end;

procedure TAtlasExceptionRuleBookTests.SwitchesDecideWhichRulesApply;
begin
  FFake.Rules := [Rule('EConvertError', 'kein', TAtlasExceptionAction.Continue),
    Rule('EAbort', '', TAtlasExceptionAction.Log)];
  FFake.Project := cProjectRule;
  FFake.Places := False;
  Assert.AreEqual('Continue', Decided('EConvertError'));
  Assert.AreEqual('-', Decided('EAbort'));
  Assert.AreEqual('-', Decided('EProjekt'), 'Regeln des Projekts nur mit debug.exceptionRules');
  FFake.Places := True;
  FFake.Messages := False;
  Assert.AreEqual('Log', Decided('EConvertError'), 'die Regel des Projekts');
  Assert.AreEqual('Log', Decided('EAbort'));
end;

procedure TAtlasExceptionRuleBookTests.CountsHitsPerSession;
begin
  FFake.Rules := [Rule('EAbort', '', TAtlasExceptionAction.Log)];
  Decided('EAbort');
  Decided('EAbort');
  Decided('EFremd');
  Assert.AreEqual(1, Integer(Length(FBook.Hits.Keys)));
  Assert.AreEqual(2, FBook.Hits.Counts[0]);
  FBook.SessionStarted;
  Assert.AreEqual(0, Integer(Length(FBook.Hits.Keys)));
end;

procedure TAtlasExceptionRuleBookTests.AsksAncestorsOncePerSession;
var
  mRule: TAtlasExceptionRule;
begin
  mRule := Rule('EBasis', '', TAtlasExceptionAction.Continue);
  FFake.Rules := [mRule];
  Assert.AreEqual('-', Decided('EKunde'));
  Assert.AreEqual(0, FFake.Queries, 'Ohne Regel mit Nachfahren fragt Atlas nicht');
  mRule.Descendants := True;
  FFake.Rules := [mRule];
  Assert.AreEqual('Continue', Decided('EKunde'));
  Assert.AreEqual('Continue', Decided('EKunde'));
  Assert.AreEqual(1, FFake.Queries);
  FBook.SessionStarted;
  Assert.AreEqual('Continue', Decided('EKunde'));
  Assert.AreEqual(2, FFake.Queries);
end;

procedure TAtlasExceptionRuleBookTests.AddRuleSavesAndSays;
var
  mRule: TAtlasExceptionRule;
begin
  Assert.IsTrue(FBook.AddRule(Rule('EConvertError', 'kein', TAtlasExceptionAction.Continue)));
  Assert.IsFalse(FBook.AddRule(Rule('EConvertError', 'kein', TAtlasExceptionAction.Continue)));
  Assert.IsFalse(FBook.AddRule(Rule('', 'kein', TAtlasExceptionAction.Continue)));
  mRule := Rule('EAbort', '', TAtlasExceptionAction.Log);
  mRule.Location := 'Kunden.*';
  Assert.IsTrue(FBook.AddRule(mRule));
  Assert.AreEqual('MessageRule EConvertError/kein;PlaceRule EAbort/Kunden.*;', FFake.Log);
  Assert.AreEqual(2, Integer(Length(FFake.Rules)));
end;

procedure TAtlasExceptionRuleBookTests.RemoveMessageRulesSaysOnlyOnChange;
begin
  FFake.Rules := [Rule('EConvertError', 'kein', TAtlasExceptionAction.Continue),
    Rule('EConvertError', '', TAtlasExceptionAction.Log)];
  FBook.RemoveMessageRules('EAbort');
  Assert.AreEqual('', FFake.Log);
  FBook.RemoveMessageRules('EConvertError');
  Assert.AreEqual('MessageRulesRemoved;', FFake.Log);
  Assert.AreEqual(1, Integer(Length(FFake.Rules)));
  Assert.AreEqual('', FFake.Rules[0].Message);
end;

procedure TAtlasExceptionRuleBookTests.IgnoreHereUsesOwnRoutine;
begin
  Assert.IsFalse(FBook.IgnoreHere('EConvertError', nil), 'ohne eigene Methode');
  Assert.IsFalse(FBook.IgnoreHere(' ', Frames));
  FFake.Places := False;
  Assert.IsFalse(FBook.IgnoreHere('EConvertError', Frames));
  Assert.AreEqual('', FFake.Log);
  FFake.Places := True;
  Assert.IsTrue(FBook.IgnoreHere('EConvertError', Frames));
  Assert.IsTrue(FBook.IgnoreHere('EConvertError', Frames), 'schon vorhanden zählt auch');
  Assert.AreEqual(1, Integer(Length(FFake.Rules)));
  Assert.AreEqual('Kunden.TImport.Lies', FFake.Rules[0].Location);
  Assert.IsTrue(FFake.Rules[0].Action = TAtlasExceptionAction.Log);
end;

procedure TAtlasExceptionRuleBookTests.SaveProjectWritesFile;
var
  mText: string;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasRuleBook' + IntToStr(Random(1000000)));
  ForceDirectories(FFolder);
  FFake.FileName := TPath.Combine(FFolder, '.atlas');
  FFake.Rules := [Rule('EAbort', '', TAtlasExceptionAction.Log)];
  FBook.SaveProject([Rule('EConvertError', 'kein', TAtlasExceptionAction.Continue)]);
  mText := TFile.ReadAllText(FFake.FileName, TEncoding.UTF8);
  Assert.IsTrue(mText.Contains('"exceptionRules"') and mText.Contains('EConvertError'), mText);
  Assert.AreEqual('Refresh;ProjectSaved ' + FFake.FileName + '/1;', FFake.Log);
  // Vorhandenes bleibt; geschrieben werden nur die Regeln.
  TFile.WriteAllText(FFake.FileName, '{' + sLineBreak + '  // Kommentar' + sLineBreak + '  "x": 1' + sLineBreak + '}',
    TEncoding.UTF8);
  FBook.SaveProject([Rule('EProjekt', '', TAtlasExceptionAction.Log)]);
  mText := TFile.ReadAllText(FFake.FileName, TEncoding.UTF8);
  Assert.IsTrue(mText.Contains('// Kommentar') and mText.Contains('EProjekt'), mText);
  Assert.AreEqual(1, Integer(Length(FFake.Rules)), 'Die persönlichen Regeln bleiben');
end;

procedure TAtlasExceptionRuleBookTests.SaveProjectOffOrFailedIsSaid;
begin
  FBook.SaveProject(nil);
  Assert.AreEqual('ProjectOff;', FFake.Log);
  FFake.Log := '';
  // Ein Ordner statt einer Datei lässt sich nicht schreiben.
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasRuleBook' + IntToStr(Random(1000000)));
  ForceDirectories(FFolder);
  FFake.FileName := FFolder;
  FBook.SaveProject(nil);
  Assert.AreEqual('ProjectFailed;', FFake.Log);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExceptionRuleBookTests);

end.
