unit Rules.Providers.MinimalCase.Tests;

// Tests des Minimalfalls zu einem Befund (#2604) mit den eingebauten Regeln: Je Regelgruppe eine Regel, deren Befund
// in einer Unit mit fremdem Code steht. Der Fall muss die Regel behalten, den fremden Code verlieren und die
// Namen des Projekts neutralisieren; ohne Neutralisieren bleiben sie. Dazu die Fehlerwege (unbekannte Regel, Datei
// nicht lesbar, Regel schlägt nicht mehr an).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleMinimalCaseProviderTests = class
  public
    [Test]
    procedure StyleRuleRedundantAssignedFree;
    [Test]
    procedure ExceptionsRuleEmptyExcept;
    [Test]
    procedure FindBugsRuleResultNotSet;
    [Test]
    procedure PerformanceRuleSetLengthInLoop;
    [Test]
    procedure RobustnessRuleFormatWithoutSettings;
    [Test]
    procedure ThreadsRuleLockWithoutFinally;
    [Test]
    procedure KeepsNamesWithoutNeutralize;
    [Test]
    procedure RefusesUnknownRule;
    [Test]
    procedure RefusesUnreadableFile;
    [Test]
    procedure RuleThatDoesNotFireKeepsText;
    [Test]
    procedure ReportsRoutineAndFinding;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Rules.Builtin,
  Rules.CheckContext,
  Rules.Contract.Api,
  Rules.Providers.MinimalCase;

const
  /// <summary>Fremder Code vor und nach dem Befund; die Namen verraten, was ein Projekt ist.</summary>
  cHead = 'unit KundenVerwaltung;'#10#10'interface'#10#10'uses'#10'  System.Classes, System.SysUtils;'#10#10 +
    'type'#10'  TKundenZaehler = class'#10'  private'#10'    FAnzahl: Integer;'#10'  public'#10 +
    '    procedure Erhoehen(AWert: Integer);'#10'    property Anzahl: Integer read FAnzahl;'#10'  end;'#10#10 +
    'procedure Aufraeumen(AListe: TStringList);'#10'function Summe(AWerte: TArray<Integer>): Integer;'#10 +
    'procedure Fremd;'#10#10'implementation'#10#10 +
    'procedure TKundenZaehler.Erhoehen(AWert: Integer);'#10'begin'#10'  Inc(FAnzahl, AWert);'#10'end;'#10#10 +
    'function Summe(AWerte: TArray<Integer>): Integer;'#10'var'#10'  mWert: Integer;'#10'begin'#10'  Result := 0;'#10 +
    '  for mWert in AWerte do'#10'  begin'#10'    Inc(Result, mWert);'#10'  end;'#10'end;'#10#10;
  cTail = #10'procedure Fremd;'#10'begin'#10'  Writeln(''Kunde angelegt'');'#10'end;'#10#10'end.'#10;

  cAssignedFree = 'procedure Aufraeumen(AListe: TStringList);'#10'begin'#10'  if Assigned(AListe) then'#10 +
    '    AListe.Free;'#10'end;'#10;
  cEmptyExcept = 'procedure Aufraeumen(AListe: TStringList);'#10'begin'#10'  try'#10'    AListe.Clear;'#10 +
    '  except'#10'  end;'#10'end;'#10;
  cResultNotSet = 'function Gesamt(AListe: TStringList): Integer;'#10'begin'#10'  if AListe.Count > 0 then'#10 +
    '  begin'#10'    AListe.Clear;'#10'  end;'#10'end;'#10;
  cSetLength = 'procedure Sammeln(AListe: TStringList);'#10'var'#10'  mIndex: Integer;'#10 +
    '  mNamen: TArray<string>;'#10'begin'#10'  for mIndex := 0 to AListe.Count - 1 do'#10'  begin'#10 +
    '    SetLength(mNamen, Length(mNamen) + 1);'#10'    mNamen[High(mNamen)] := AListe[mIndex];'#10'  end;'#10 +
    'end;'#10;
  cFormat = 'function Betrag(AWert: Double): string;'#10'begin'#10'  Result := Format(''%.2f'', [AWert]);'#10'end;'#10;
  cLock = 'procedure Sperren(ALock: TObject);'#10'begin'#10'  TMonitor.Enter(ALock);'#10'  Writeln(''x'');'#10 +
    '  TMonitor.Exit(ALock);'#10'end;'#10;

  /// <summary>Die Bibliothek des Arbeitsbereichs im Kleinen: Die Cloud hat keine RTL im Index.</summary>
  cLibrary = 'unit System.SysUtils;'#10#10'interface'#10#10'type'#10'  TMonitor = record'#10 +
    '    class procedure Enter(AObject: TObject); static;'#10'    class procedure Exit(AObject: TObject); static;'#10 +
    '  end;'#10'  TArray<T> = array of T;'#10'  TStringList = class'#10'    function Count: Integer;'#10'  end;'#10 +
    'function Format(const AFormat: string; const AArgs: array of const): string;'#10#10'implementation'#10#10'end.'#10;

/// <summary>Index mit der Bibliothek cLibrary (Library_).</summary>
function LibraryIndex: ISymbolIndex;
var
  mUnit: TUnitIndex;
begin
  mUnit := TIndexExtractor.ExtractText(cLibrary, 'System.SysUtils.pas', nil);
  mUnit.Library_ := True;
  Result := TSymbolIndex.Create;
  Result.AddUnit(mUnit);
end;

function Contexts: TRuleContextProvider;
begin
  Result :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      AContext := Default(TRuleCheckContext);
      AContext.Rules := BuiltinRules;
      AContext.Settings := TServerSettings.Default;
      AContext.Services.Index := LibraryIndex;
      AContext.RelativePath := 'Src\' + ExtractFileName(TDocumentUris.ToPath(AUri));
      Result := True;
    end;
end;

function Reader(const AText: string): TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AReadText: string): Boolean
    begin
      AReadText := AText;
      Result := SameText(ExtractFileExt(AFileName), '.pas');
    end;
end;

function Request(const ARuleId: string; ALine: Integer; ANeutralize: Boolean): TRuleMinimalCaseRequest;
begin
  Result := Default(TRuleMinimalCaseRequest);
  Result.FileName := 'C:\P\Src\KundenVerwaltung.pas';
  Result.RuleId := ARuleId;
  Result.Line := ALine;
  Result.Neutralize := ANeutralize;
end;

/// <summary>Zeile (ab 0) des ersten Vorkommens von AMark in AText.</summary>
function LineOf(const AText, AMark: string): Integer;
begin
  Result := Length(Copy(AText, 1, Pos(AMark, AText) - 1).Split([#10])) - 1;
end;

function Build(const ABody, ARuleId, AMark: string; ANeutralize: Boolean; out AAnswer: TRuleMinimalCaseAnswer;
  out AError: string): Boolean;
var
  mText: string;
  mProvider: IRuleMinimalCase;
begin
  mText := cHead + ABody + cTail;
  mProvider := TRuleMinimalCaseProvider.Create(Contexts(), Reader(mText));
  Result := mProvider.Build(Request(ARuleId, LineOf(mText, AMark), ANeutralize), AAnswer, AError);
end;

/// <summary>Der Fall zu ABody: Die Regel schlägt an, der fremde Code ist weg, der Fall ist kürzer.</summary>
procedure CheckCase(const ABody, ARuleId, AMark: string);
var
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  Assert.IsTrue(Build(ABody, ARuleId, AMark, True, mAnswer, mError), mError);
  Assert.IsTrue(mAnswer.FiresStill, ARuleId + ' schlägt im Fall nicht an:'#10 + mAnswer.Text);
  Assert.IsTrue(mAnswer.Reduced, ARuleId);
  Assert.IsTrue(mAnswer.Lines < mAnswer.OriginalLines, ARuleId);
  Assert.IsFalse(Pos('Erhoehen', mAnswer.Text) > 0, 'fremde Methode im Fall:'#10 + mAnswer.Text);
  Assert.IsFalse(Pos('Fremd', mAnswer.Text) > 0, 'fremde Routine im Fall:'#10 + mAnswer.Text);
  Assert.IsFalse(Pos('Kunde', mAnswer.Text) > 0, 'Name des Projekts im Fall (angewendet ' +
    string.Join(',', mAnswer.Applied) + ', unterblieben ' + string.Join(',', mAnswer.Kept) + '):'#10 + mAnswer.Text);
  Assert.IsTrue(mAnswer.Checks > 0, ARuleId);
end;

{ TRuleMinimalCaseProviderTests }

procedure TRuleMinimalCaseProviderTests.StyleRuleRedundantAssignedFree;
begin
  CheckCase(cAssignedFree, 'redundant-assigned-free', 'Assigned(AListe)');
end;

procedure TRuleMinimalCaseProviderTests.ExceptionsRuleEmptyExcept;
begin
  CheckCase(cEmptyExcept, 'empty-except', 'except');
end;

procedure TRuleMinimalCaseProviderTests.FindBugsRuleResultNotSet;
begin
  CheckCase(cResultNotSet, 'result-not-set', 'function Gesamt');
end;

procedure TRuleMinimalCaseProviderTests.PerformanceRuleSetLengthInLoop;
begin
  CheckCase(cSetLength, 'setlength-in-loop', 'SetLength(mNamen');
end;

procedure TRuleMinimalCaseProviderTests.RobustnessRuleFormatWithoutSettings;
begin
  CheckCase(cFormat, 'format-without-settings', 'Format(');
end;

procedure TRuleMinimalCaseProviderTests.ThreadsRuleLockWithoutFinally;
begin
  CheckCase(cLock, 'lock-without-finally', 'TMonitor.Enter');
end;

procedure TRuleMinimalCaseProviderTests.KeepsNamesWithoutNeutralize;
var
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  Assert.IsTrue(Build(cAssignedFree, 'redundant-assigned-free', 'Assigned(AListe)', False, mAnswer, mError), mError);
  Assert.IsTrue(mAnswer.FiresStill, mAnswer.Text);
  Assert.IsTrue(mAnswer.Reduced);
  Assert.IsTrue(Pos('Aufraeumen', mAnswer.Text) > 0, mAnswer.Text);
  Assert.IsFalse(Pos('names', string.Join(',', mAnswer.Applied)) > 0);
end;

procedure TRuleMinimalCaseProviderTests.RefusesUnknownRule;
var
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  Assert.IsFalse(Build(cAssignedFree, 'gibt-es-nicht', 'Assigned(AListe)', True, mAnswer, mError));
  Assert.Contains(mError, 'gibt-es-nicht');
end;

procedure TRuleMinimalCaseProviderTests.RefusesUnreadableFile;
var
  mProvider: IRuleMinimalCase;
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  mProvider := TRuleMinimalCaseProvider.Create(Contexts(),
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := False;
    end);
  Assert.IsFalse(mProvider.Build(Request('empty-except', 3, True), mAnswer, mError));
  Assert.AreNotEqual('', mError);
end;

procedure TRuleMinimalCaseProviderTests.RuleThatDoesNotFireKeepsText;
var
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  // Ohne den Befund der Regel gibt es nichts zu verkleinern: unveränderter Text, firesStill False.
  Assert.IsTrue(Build(cFormat, 'empty-except', 'Format(', True, mAnswer, mError), mError);
  Assert.IsFalse(mAnswer.FiresStill);
  Assert.IsFalse(mAnswer.Reduced);
  Assert.AreEqual(cHead + cFormat + cTail, mAnswer.Text);
end;

procedure TRuleMinimalCaseProviderTests.ReportsRoutineAndFinding;
var
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  Assert.IsTrue(Build(cAssignedFree, 'redundant-assigned-free', 'Assigned(AListe)', True, mAnswer, mError), mError);
  Assert.IsTrue(mAnswer.FiresStill, mAnswer.Text);
  Assert.AreEqual('Aufraeumen', mAnswer.Routine);
  Assert.AreNotEqual('', mAnswer.FindingMessage);
  Assert.IsTrue(mAnswer.FindingLine >= 0);
  Assert.IsTrue(mAnswer.FindingLine < mAnswer.Lines);
  Assert.IsTrue(mAnswer.OriginalLines > mAnswer.Lines);
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleMinimalCaseProviderTests);

end.
