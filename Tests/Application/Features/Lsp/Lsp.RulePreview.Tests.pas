unit Lsp.RulePreview.Tests;

// Tests für die Befehle atlas.server.rulePreview und atlas.baselineRule (#2602): Der Probelauf antwortet scheibenweise
// (ein Befehl bleibt unter dem Zeitlimit und lässt sich zwischen den Scheiben abbrechen), zählt Treffer, sicher
// Korrigierbares, Tests und Baseline, nennt die ersten drei Stellen und reicht den Eintrag der Regel unverändert an
// die Prüfregeln. atlas.baselineRule schreibt die Baseline nur für die eine Regel. Prüfregeln, Dateien und Platte
// sind ersetzt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspRulePreviewTests = class
  public
    /// <summary>Globale Testdaten leeren: Der Leckmonitor zählte sie sonst dem Test an.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Abnahme: Ohne Zeitgrenze zählt eine Scheibe alle Dateien.</summary>
    [Test]
    procedure AnswersCountsOfAllFiles;
    [Test]
    procedure SlicesByTimeBudgetWithAtLeastOneFile;
    [Test]
    procedure TotalsOfSlicesEqualTheWholeRun;
    [Test]
    procedure KeepsTheFirstThreeSamples;
    [Test]
    procedure PassesEntryAsJson;
    [Test]
    procedure PassesRuleWithoutEntryAsRemoval;
    [Test]
    procedure RefusesUnknownRule;
    [Test]
    procedure RefusesMissingArguments;
    [Test]
    procedure RefusesWithoutProjectFiles;
    [Test]
    procedure StopsWhenRequestIsCancelled;
    [Test]
    procedure SkippedFilesAreCounted;
    /// <summary>Abnahme: „Einschalten und Baseline anlegen“ ersetzt nur die Einträge der einen Regel.</summary>
    [Test]
    procedure BaselineRuleReplacesOnlyThatRule;
    [Test]
    procedure BaselineRuleWithoutPreviousBaselineWritesOne;
    [Test]
    procedure BaselineRuleRefusesUnknownRule;
    [Test]
    procedure BaselineRulePassesEntry;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Findings.Contract,
  Atlas.Text.Json,
  Lsp.Contract,
  Lsp.Metrics,
  Lsp.Baseline,
  Lsp.RulePreview;

const
  cRoot = 'C:\Projekt';
  cText =
    'unit A;' + #10 +
    'interface' + #10 +
    'implementation' + #10 +
    'procedure TFoo.Bar;' + #10 +
    'begin' + #10 +
    '  X.Free;' + #10 +
    'end;' + #10 +
    'end.';

type
  /// <summary>Unechte Prüfregeln: je Datei fest vorgegebene Zähler; merkt sich den Eintrag der letzten Anfrage.
  /// </summary>
  TFakePreview = class(TInterfacedObject, ILspRulePreview)
  public
    function Preview(const AFileName, ARuleId, AEntryJson: string; out AFile: TLspRulePreviewFile;
      out AError: string): Boolean;
    function Findings(const AFileName, ARuleId, AEntryJson: string; out AResult: TLspRuleOverlayFindings;
      out AError: string): Boolean;
  end;

  /// <summary>Abbruchsignal, das nach AAfter Abfragen ausgelöst wird.</summary>
  TFakeToken = class(TInterfacedObject, IJsonRpcCancellationToken)
  private
    FAfter: Integer;
    FAsked: Integer;
  public
    constructor Create(AAfter: Integer);
    function IsCancellationRequested: Boolean;
    procedure ThrowIfCancellationRequested;
  end;

var
  /// <summary>Unechte Platte: voller Pfad → Inhalt.</summary>
  Disk: TDictionary<string, string>;
  /// <summary>Datei → Ergebnis des Probelaufs; fehlt sie, ist sie nicht lesbar.</summary>
  Results: TDictionary<string, TLspRulePreviewFile>;
  /// <summary>Datei → Zeilen mit einem Treffer der Regel für die Baseline.</summary>
  Hits: TDictionary<string, TArray<Integer>>;
  LastEntry: string;
  LastRule: string;
  ProjectFiles: TArray<string>;
  HasProject: Boolean;

constructor TFakeToken.Create(AAfter: Integer);
begin
  inherited Create;
  FAfter := AAfter;
end;

function TFakeToken.IsCancellationRequested: Boolean;
begin
  Inc(FAsked);
  Result := FAsked > FAfter;
end;

procedure TFakeToken.ThrowIfCancellationRequested;
begin
  if IsCancellationRequested then
  begin
    raise EJsonRpcRequestCancelled.Create;
  end;
end;

function TFakePreview.Preview(const AFileName, ARuleId, AEntryJson: string; out AFile: TLspRulePreviewFile;
  out AError: string): Boolean;
begin
  AFile := Default(TLspRulePreviewFile);
  AError := '';
  LastRule := ARuleId;
  LastEntry := AEntryJson;
  Result := not SameText(ARuleId, 'gibt-es-nicht');
  if not Result then
  begin
    AError := 'Unbekannte Regel "' + ARuleId + '"';
    Exit;
  end;
  Results.TryGetValue(AFileName, AFile);
end;

function TFakePreview.Findings(const AFileName, ARuleId, AEntryJson: string; out AResult: TLspRuleOverlayFindings;
  out AError: string): Boolean;
var
  mLines: TArray<Integer>;
  mLine: Integer;
  mFinding: TRuleFinding;
begin
  AResult := Default(TLspRuleOverlayFindings);
  AError := '';
  LastRule := ARuleId;
  LastEntry := AEntryJson;
  Result := not SameText(ARuleId, 'gibt-es-nicht');
  if not Result then
  begin
    AError := 'Unbekannte Regel "' + ARuleId + '"';
    Exit;
  end;
  if not Disk.TryGetValue(AFileName, AResult.Text) then
  begin
    Exit;
  end;
  AResult.Checked := True;
  AResult.RelativePath := Copy(AFileName, Length(cRoot) + 2, MaxInt);
  if Hits.TryGetValue(AFileName, mLines) then
  begin
    for mLine in mLines do
    begin
      mFinding := Default(TRuleFinding);
      mFinding.RuleId := ARuleId;
      mFinding.Range := TTextRange.Create(TTextPosition.Create(mLine, 2), TTextPosition.Create(mLine, 8));
      AResult.Findings := AResult.Findings + [mFinding];
    end;
  end;
end;

function FullPath(const ARelative: string): string;
begin
  Result := cRoot + PathDelim + ARelative;
end;

function Counts(ABefore, AAfter, AFixable, AInTests, AInBaseline: Integer): TLspRulePreviewFile;
begin
  Result := Default(TLspRulePreviewFile);
  Result.Checked := True;
  Result.Before := ABefore;
  Result.After := AAfter;
  Result.Fixable := AFixable;
  Result.InTests := AInTests;
  Result.InBaseline := AInBaseline;
end;

function WithSamples(const AFile: TLspRulePreviewFile; const AFileName: string;
  const ALines: TArray<Integer>): TLspRulePreviewFile;
var
  mLine: Integer;
  mSample: TLspRulePreviewSample;
begin
  Result := AFile;
  for mLine in ALines do
  begin
    mSample.FileName := AFileName;
    mSample.Range := TTextRange.Create(TTextPosition.Create(mLine, 2), TTextPosition.Create(mLine, 8));
    mSample.Message := 'Treffer in Zeile ' + IntToStr(mLine + 1);
    Result.Samples := Result.Samples + [mSample];
  end;
end;

/// <summary>Frischer Stand: A, B und C mit je 1, 2 und 3 Treffern (vorher 0, 1 und 1).</summary>
procedure Reset;
begin
  Disk.Clear;
  Results.Clear;
  Hits.Clear;
  LastEntry := '';
  LastRule := '';
  HasProject := True;
  ProjectFiles := [FullPath('A.pas'), FullPath('B.pas'), FullPath('C.pas')];
  Disk.Add(FullPath('A.pas'), cText);
  Disk.Add(FullPath('B.pas'), cText);
  Disk.Add(FullPath('C.pas'), cText);
  Results.Add(FullPath('A.pas'), WithSamples(Counts(0, 1, 1, 0, 0), FullPath('A.pas'), [5]));
  Results.Add(FullPath('B.pas'), WithSamples(Counts(1, 2, 1, 1, 1), FullPath('B.pas'), [5, 6]));
  Results.Add(FullPath('C.pas'), WithSamples(Counts(1, 3, 0, 0, 2), FullPath('C.pas'), [5, 6, 7]));
  Hits.Add(FullPath('A.pas'), [5]);
  Hits.Add(FullPath('B.pas'), [5]);
end;

function Files: TLspBaselineFiles;
begin
  Result := Default(TLspBaselineFiles);
  Result.Exists :=
    function(const AFileName: string): Boolean
    begin
      Result := Disk.ContainsKey(AFileName);
    end;
  Result.Read :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := Disk.TryGetValue(AFileName, AText);
    end;
  Result.Write :=
    procedure(const AFileName, AText: string)
    begin
      Disk.AddOrSetValue(AFileName, AText);
    end;
end;

function SourceFor(const AFileName: string; AProject: Boolean; out ASource: TLspMetricsSource): Boolean;
begin
  ASource := Default(TLspMetricsSource);
  ASource.Settings := TServerSettings.Default;
  ASource.Root := cRoot;
  ASource.Files := ProjectFiles;
  Result := AProject and HasProject;
end;

/// <summary>Befehl über den unechten Prüfregeln; der Aufrufer gibt Befehl und Baseline frei.</summary>
function MakeCommand(out ABaseline: TLspBaseline): TLspRulePreview;
begin
  ABaseline := TLspBaseline.Create(SourceFor,
    function(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean
    begin
      ACheck := Default(TLspBaselineCheck);
      Result := False;
    end, Files);
  Result := TLspRulePreview.Create(SourceFor, TFakePreview.Create, ABaseline);
end;

/// <summary>Argumente des Probelaufs; AEntry '' lässt "entry" weg.</summary>
function PreviewArguments(const ARule, AEntry: string; AFrom, ABudgetMs: Integer): TJSONArray;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  mObject.AddPair('rule', ARule);
  mObject.AddPair('file', 'file:///C:/Projekt/Projekt.dproj');
  if AEntry <> '' then
  begin
    mObject.AddPair('entry', TJSONObject.ParseJSONValue(AEntry));
  end;
  if AFrom >= 0 then
  begin
    mObject.AddPair('from', TJSONNumber.Create(AFrom));
  end;
  if ABudgetMs >= 0 then
  begin
    mObject.AddPair('budgetMs', TJSONNumber.Create(ABudgetMs));
  end;
  Result := TJSONArray.Create;
  Result.AddElement(mObject);
end;

function Preview(ACommand: TLspRulePreview; const AArguments: TJSONArray;
  const AToken: IJsonRpcCancellationToken = nil): TJSONObject;
var
  mValue: TJSONValue;
begin
  try
    mValue := ACommand.Execute(AArguments, AToken);
  finally
    AArguments.Free;
  end;
  Assert.IsTrue(mValue is TJSONObject);
  Result := TJSONObject(mValue);
end;

function SamplesOf(AAnswer: TJSONObject): TJSONArray;
begin
  Assert.IsTrue(AAnswer.GetValue('samples') is TJSONArray);
  Result := TJSONArray(AAnswer.GetValue('samples'));
end;

function BaselineArguments(const ARule, AEntry: string): TJSONArray;
begin
  Result := PreviewArguments(ARule, AEntry, -1, -1);
end;

function RunBaseline(ACommand: TLspRulePreview; const AArguments: TJSONArray): TJSONObject;
var
  mValue: TJSONValue;
begin
  try
    mValue := ACommand.ExecuteBaseline(AArguments);
  finally
    AArguments.Free;
  end;
  Assert.IsTrue(mValue is TJSONObject);
  Result := TJSONObject(mValue);
end;

{ TLspRulePreviewTests }

procedure TLspRulePreviewTests.TearDown;
begin
  Disk.Clear;
  Results.Clear;
  Hits.Clear;
  ProjectFiles := nil;
  LastEntry := '';
  LastRule := '';
end;

procedure TLspRulePreviewTests.AnswersCountsOfAllFiles;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mAnswer: TJSONObject;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    mAnswer := Preview(mCommand, PreviewArguments('metric-method-length', '{"severity": "hint", "max": 3}', -1,
      100000));
    try
      Assert.AreEqual('metric-method-length', TJsonRead.Text(mAnswer, 'rule'));
      Assert.AreEqual(3, TJsonRead.IntOr(mAnswer, 'total', -1));
      Assert.AreEqual(3, TJsonRead.IntOr(mAnswer, 'next', -1));
      Assert.IsTrue(TJsonRead.Flag(mAnswer, 'done'));
      Assert.AreEqual(3, TJsonRead.IntOr(mAnswer, 'checked', -1));
      Assert.AreEqual(0, TJsonRead.IntOr(mAnswer, 'skipped', -1));
      Assert.AreEqual(2, TJsonRead.IntOr(TJsonRead.Obj(mAnswer, 'before'), 'findings', -1));
      Assert.AreEqual(2, TJsonRead.IntOr(TJsonRead.Obj(mAnswer, 'before'), 'files', -1));
      Assert.AreEqual(6, TJsonRead.IntOr(TJsonRead.Obj(mAnswer, 'after'), 'findings', -1));
      Assert.AreEqual(3, TJsonRead.IntOr(TJsonRead.Obj(mAnswer, 'after'), 'files', -1));
      Assert.AreEqual(2, TJsonRead.IntOr(mAnswer, 'fixable', -1));
      Assert.AreEqual(1, TJsonRead.IntOr(mAnswer, 'inTests', -1));
      Assert.AreEqual(3, TJsonRead.IntOr(mAnswer, 'inBaseline', -1));
    finally
      mAnswer.Free;
    end;
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.SlicesByTimeBudgetWithAtLeastOneFile;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mAnswer: TJSONObject;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    // Budget 0: je Scheibe genau eine Datei, damit jede Anfrage vorankommt.
    mAnswer := Preview(mCommand, PreviewArguments('a', '"hint"', 0, 0));
    try
      Assert.AreEqual(1, TJsonRead.IntOr(mAnswer, 'checked', -1));
      Assert.AreEqual(1, TJsonRead.IntOr(mAnswer, 'next', -1));
      Assert.IsFalse(TJsonRead.Flag(mAnswer, 'done'));
      Assert.AreEqual(3, TJsonRead.IntOr(mAnswer, 'total', -1));
      Assert.AreEqual(1, TJsonRead.IntOr(TJsonRead.Obj(mAnswer, 'after'), 'findings', -1));
    finally
      mAnswer.Free;
    end;
    mAnswer := Preview(mCommand, PreviewArguments('a', '"hint"', 1, 0));
    try
      Assert.AreEqual(2, TJsonRead.IntOr(mAnswer, 'next', -1));
      Assert.AreEqual(2, TJsonRead.IntOr(TJsonRead.Obj(mAnswer, 'after'), 'findings', -1), 'nur Datei B');
    finally
      mAnswer.Free;
    end;
    mAnswer := Preview(mCommand, PreviewArguments('a', '"hint"', 2, 0));
    try
      Assert.AreEqual(3, TJsonRead.IntOr(mAnswer, 'next', -1));
      Assert.IsTrue(TJsonRead.Flag(mAnswer, 'done'));
    finally
      mAnswer.Free;
    end;
    // Hinter dem Ende: nichts mehr, fertig.
    mAnswer := Preview(mCommand, PreviewArguments('a', '"hint"', 3, 0));
    try
      Assert.IsTrue(TJsonRead.Flag(mAnswer, 'done'));
      Assert.AreEqual(0, TJsonRead.IntOr(mAnswer, 'checked', -1));
    finally
      mAnswer.Free;
    end;
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.TotalsOfSlicesEqualTheWholeRun;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mAnswer: TJSONObject;
  mFrom, mAfter: Integer;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    mAfter := 0;
    mFrom := 0;
    repeat
      mAnswer := Preview(mCommand, PreviewArguments('a', '"hint"', mFrom, 0));
      try
        Inc(mAfter, TJsonRead.IntOr(TJsonRead.Obj(mAnswer, 'after'), 'findings', -1));
        mFrom := TJsonRead.IntOr(mAnswer, 'next', -1);
        if TJsonRead.Flag(mAnswer, 'done') then
        begin
          Break;
        end;
      finally
        mAnswer.Free;
      end;
    until mFrom >= 3;
    Assert.AreEqual(6, mAfter);
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.KeepsTheFirstThreeSamples;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mAnswer: TJSONObject;
  mSample: TJSONObject;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    mAnswer := Preview(mCommand, PreviewArguments('a', '"hint"', -1, 100000));
    try
      Assert.AreEqual(3, SamplesOf(mAnswer).Count, '1 + 2 + 3 Stellen, die ersten drei');
      mSample := SamplesOf(mAnswer).Items[0] as TJSONObject;
      Assert.AreEqual(FullPath('A.pas'), TJsonRead.Text(mSample, 'file'));
      Assert.AreEqual(5, TJsonRead.IntOr(mSample, 'line', -1));
      Assert.AreEqual(2, TJsonRead.IntOr(mSample, 'character', -1));
      Assert.AreEqual(5, TJsonRead.IntOr(mSample, 'endLine', -1));
      Assert.AreEqual(8, TJsonRead.IntOr(mSample, 'endCharacter', -1));
      Assert.AreEqual('Treffer in Zeile 6', TJsonRead.Text(mSample, 'message'));
      mSample := SamplesOf(mAnswer).Items[2] as TJSONObject;
      Assert.AreEqual(FullPath('B.pas'), TJsonRead.Text(mSample, 'file'));
      Assert.AreEqual(6, TJsonRead.IntOr(mSample, 'line', -1));
    finally
      mAnswer.Free;
    end;
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.PassesEntryAsJson;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mAnswer: TJSONObject;
  mEntry: TJSONValue;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    Preview(mCommand, PreviewArguments('metric-method-length', '{"severity": "hint", "max": 40}', -1, 100000)).Free;
    mEntry := TJSONObject.ParseJSONValue(LastEntry);
    try
      Assert.IsTrue(mEntry is TJSONObject, LastEntry);
      Assert.AreEqual('hint', TJsonRead.Text(TJSONObject(mEntry), 'severity'));
      Assert.AreEqual(40, TJsonRead.IntOr(TJSONObject(mEntry), 'max', -1));
    finally
      mEntry.Free;
    end;
    Assert.AreEqual('metric-method-length', LastRule);
    mAnswer := Preview(mCommand, PreviewArguments('empty-except', '"warning"', -1, 100000));
    mAnswer.Free;
    Assert.AreEqual('"warning"', LastEntry);
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.PassesRuleWithoutEntryAsRemoval;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    LastEntry := 'vorher';
    Preview(mCommand, PreviewArguments('empty-except', '', -1, 100000)).Free;
    Assert.AreEqual('', LastEntry, 'ohne "entry": Eintrag der Regel entfernt');
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.RefusesUnknownRule;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mRaised: Boolean;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    mRaised := False;
    try
      Preview(mCommand, PreviewArguments('gibt-es-nicht', '"hint"', -1, 100000)).Free;
    except
      on E: EJsonRpcError do
      begin
        mRaised := True;
        Assert.Contains(E.Message, 'gibt-es-nicht');
      end;
    end;
    Assert.IsTrue(mRaised);
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.RefusesMissingArguments;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mArguments: TJSONArray;
  mRaised: Boolean;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    mRaised := False;
    try
      mCommand.Execute(nil, nil).Free;
    except
      on EJsonRpcError do
        mRaised := True;
    end;
    Assert.IsTrue(mRaised, 'ohne Argumente');
    mRaised := False;
    mArguments := TJSONArray.Create;
    try
      mArguments.AddElement(TJSONObject.Create);
      try
        mCommand.Execute(mArguments, nil).Free;
      except
        on EJsonRpcError do
          mRaised := True;
      end;
    finally
      mArguments.Free;
    end;
    Assert.IsTrue(mRaised, 'ohne Regel');
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.RefusesWithoutProjectFiles;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mRaised: Boolean;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    HasProject := False;
    mRaised := False;
    try
      Preview(mCommand, PreviewArguments('a', '"hint"', -1, 100000)).Free;
    except
      on EJsonRpcError do
        mRaised := True;
    end;
    Assert.IsTrue(mRaised, 'ohne Arbeitsbereich');
    HasProject := True;
    ProjectFiles := nil;
    mRaised := False;
    try
      Preview(mCommand, PreviewArguments('a', '"hint"', -1, 100000)).Free;
    except
      on EJsonRpcError do
        mRaised := True;
    end;
    Assert.IsTrue(mRaised, 'ohne Projektdateien');
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.StopsWhenRequestIsCancelled;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mRaised: Boolean;
  mToken: IJsonRpcCancellationToken;
begin
  Reset;
  mToken := TFakeToken.Create(1);
  mCommand := MakeCommand(mBaseline);
  try
    mRaised := False;
    try
      Preview(mCommand, PreviewArguments('a', '"hint"', -1, 100000), mToken).Free;
    except
      on EJsonRpcRequestCancelled do
        mRaised := True;
    end;
    Assert.IsTrue(mRaised);
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.SkippedFilesAreCounted;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mAnswer: TJSONObject;
begin
  Reset;
  Results.Remove(FullPath('B.pas'));
  mCommand := MakeCommand(mBaseline);
  try
    mAnswer := Preview(mCommand, PreviewArguments('a', '"hint"', -1, 100000));
    try
      Assert.AreEqual(2, TJsonRead.IntOr(mAnswer, 'checked', -1));
      Assert.AreEqual(1, TJsonRead.IntOr(mAnswer, 'skipped', -1));
      Assert.AreEqual(3, TJsonRead.IntOr(mAnswer, 'total', -1));
    finally
      mAnswer.Free;
    end;
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.BaselineRuleReplacesOnlyThatRule;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mAnswer: TJSONObject;
  mWritten: IRuleBaseline;
  mSource: TBaselineSource;
  mFinding: TRuleFinding;
begin
  Reset;
  // Bisherige Baseline: Regel "b" in A.pas, Regel "a" in C.pas (kommt im neuen Lauf nicht mehr vor).
  mSource.Path := 'A.pas';
  mSource.Text := cText;
  mFinding := Default(TRuleFinding);
  mFinding.RuleId := 'b';
  mFinding.Range := TTextRange.Create(TTextPosition.Create(5, 2), TTextPosition.Create(5, 8));
  mSource.Findings := [mFinding];
  mWritten := TRuleBaseline.FromJson(TRuleBaseline.Build([mSource]));
  Disk.Add(FullPath(cBaselineFileName), TRuleBaseline.Build([mSource]));
  mCommand := MakeCommand(mBaseline);
  try
    mAnswer := RunBaseline(mCommand, BaselineArguments('a', '"hint"'));
    try
      Assert.AreEqual('a', TJsonRead.Text(mAnswer, 'rule'));
      Assert.AreEqual(FullPath(cBaselineFileName), TJsonRead.Text(mAnswer, 'file'));
      Assert.AreEqual('valid', TJsonRead.Text(mAnswer, 'previous'));
      Assert.AreEqual(3, TJsonRead.IntOr(mAnswer, 'total', -1), 'b in A, a in A und B');
      Assert.AreEqual(2, TJsonRead.IntOr(mAnswer, 'added', -1));
      Assert.AreEqual(0, TJsonRead.IntOr(mAnswer, 'removed', -1));
    finally
      mAnswer.Free;
    end;
    mWritten := TRuleBaseline.FromJson(Disk[FullPath(cBaselineFileName)]);
    Assert.AreEqual(3, Integer(mWritten.Count));
    Assert.AreEqual<NativeInt>(0, Length(mWritten.Filter('A.pas', cText, [mFinding])), 'b bleibt');
    Assert.AreEqual('hint', LastEntry.Replace('"', ''));
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.BaselineRuleWithoutPreviousBaselineWritesOne;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mAnswer: TJSONObject;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    mAnswer := RunBaseline(mCommand, BaselineArguments('a', '"warning"'));
    try
      Assert.AreEqual('none', TJsonRead.Text(mAnswer, 'previous'));
      Assert.AreEqual(2, TJsonRead.IntOr(mAnswer, 'total', -1));
      Assert.AreEqual(2, TJsonRead.IntOr(mAnswer, 'added', -1));
    finally
      mAnswer.Free;
    end;
    Assert.IsTrue(Disk.ContainsKey(FullPath(cBaselineFileName)));
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.BaselineRuleRefusesUnknownRule;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
  mRaised: Boolean;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    mRaised := False;
    try
      RunBaseline(mCommand, BaselineArguments('gibt-es-nicht', '"hint"')).Free;
    except
      on E: EJsonRpcError do
      begin
        mRaised := True;
        Assert.Contains(E.Message, 'gibt-es-nicht');
      end;
    end;
    Assert.IsTrue(mRaised);
    Assert.IsFalse(Disk.ContainsKey(FullPath(cBaselineFileName)), 'nichts geschrieben');
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

procedure TLspRulePreviewTests.BaselineRulePassesEntry;
var
  mCommand: TLspRulePreview;
  mBaseline: TLspBaseline;
begin
  Reset;
  mCommand := MakeCommand(mBaseline);
  try
    RunBaseline(mCommand, BaselineArguments('metric-method-length', '{"severity": "hint", "max": 40}')).Free;
    Assert.Contains(LastEntry, '"max"');
    Assert.AreEqual('metric-method-length', LastRule);
  finally
    mCommand.Free;
    mBaseline.Free;
  end;
end;

initialization
  // Mit Vorrat: Ein Test, der die Tabellen wachsen ließe, zählte sonst als Leck.
  Disk := TDictionary<string, string>.Create(64);
  Results := TDictionary<string, TLspRulePreviewFile>.Create(64);
  Hits := TDictionary<string, TArray<Integer>>.Create(64);
  TDUnitX.RegisterTestFixture(TLspRulePreviewTests);

finalization
  Hits.Free;
  Results.Free;
  Disk.Free;

end.
