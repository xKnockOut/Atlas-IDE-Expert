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
    /// <summary>Compilermeldung (#3933): Der Fall behält die ganze Routine der Meldung, verliert fremden Code und Namen
    /// und nennt Zeile und Bedeutung der Meldung.</summary>
    [Test]
    procedure CompilerMessageKeepsItsRoutine;
    /// <summary>Was die Routine der Meldung aufruft, bleibt deklariert: Mit E2003 brächte der Compiler die Meldung
    /// nicht mehr.</summary>
    [Test]
    procedure CompilerMessageKeepsCalledRoutine;
    /// <summary>Compilermeldung in einer Zeile ohne Quelltext: kein Fall.</summary>
    [Test]
    procedure CompilerMessageWithoutSiteKeepsText;
    /// <summary>Seit dem Bau verschoben: Die Quellzeile findet die Stelle wieder; steht sie nicht mehr oder nicht
    /// eindeutig da, gibt es keinen Fall statt eines falschen.</summary>
    [Test]
    procedure CompilerMessageFollowsItsSourceLine;
    /// <summary>Compilermeldung in einer Unit mit Punkten im Namen: Die Namen des Projekts werden trotzdem
    /// ersetzt.</summary>
    [Test]
    procedure CompilerMessageInDottedUnitLosesNames;
    /// <summary>Ein Interface mit GUID im Fall: Die Zeichenketten werden trotzdem ersetzt, die GUID bleibt
    /// gültig.</summary>
    [Test]
    procedure CompilerMessageWithGuidLosesStrings;
    /// <summary>Freie Texte in Direktiven gehören zum Projekt und fallen weg.</summary>
    [Test]
    procedure CompilerMessageLosesTextsInDirectives;
    /// <summary>Eigene Bedingungssymbole und Dateinamen in der Routine der Meldung werden neutral, die Meldung behält
    /// ihre Stelle.</summary>
    [Test]
    procedure CompilerMessageLosesNamesInDirectives;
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
  Rules.Internals.Builtin,
  Rules.Contract.CheckContext,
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
  cCallsOther = 'procedure Sammeln;'#10'var'#10'  mWert: Integer;'#10'begin'#10'  mWert := 1;'#10'  Fremd;'#10'end;'#10;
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

/// <summary>Index wie LibraryIndex, dazu System und System.Classes: Erst damit gelten Namen als nicht deklariert.
/// </summary>
function CompleteIndex: ISymbolIndex;
var
  mName: string;
  mUnit: TUnitIndex;
begin
  Result := LibraryIndex;
  for mName in TArray<string>.Create('System', 'System.Classes') do
  begin
    mUnit := TIndexExtractor.ExtractText('unit ' + mName + ';'#10'interface'#10'implementation'#10'end.',
      mName + '.pas', nil);
    mUnit.Library_ := True;
    Result.AddUnit(mUnit);
  end;
end;

/// <summary>Umfeld mit allen Regeln und AIndex als Bibliothek.</summary>
function ContextsWith(const AIndex: ISymbolIndex): TRuleContextProvider;
begin
  Result :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      AContext := Default(TRuleCheckContext);
      AContext.Rules := BuiltinRules;
      AContext.Settings := TServerSettings.Default;
      AContext.Services.Index := AIndex;
      AContext.RelativePath := 'Src\' + ExtractFileName(TDocumentUris.ToPath(AUri));
      Result := True;
    end;
end;

function Contexts: TRuleContextProvider;
begin
  Result := ContextsWith(LibraryIndex);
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

/// <summary>Fall zu ARequest in der Unit mit ABody zwischen Kopf und fremdem Code.</summary>
function BuildRequest(const ABody: string; const ARequest: TRuleMinimalCaseRequest;
  out AAnswer: TRuleMinimalCaseAnswer; out AError: string): Boolean;
var
  mProvider: IRuleMinimalCase;
begin
  mProvider := TRuleMinimalCaseProvider.Create(Contexts(), Reader(cHead + ABody + cTail));
  Result := mProvider.Build(ARequest, AAnswer, AError);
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

procedure TRuleMinimalCaseProviderTests.CompilerMessageKeepsItsRoutine;
var
  mRequest: TRuleMinimalCaseRequest;
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  mRequest := Request('', LineOf(cHead + cSetLength + cTail, 'mNamen[High'), True);
  mRequest.Code := 'E2010';
  Assert.IsTrue(BuildRequest(cSetLength, mRequest, mAnswer, mError), mError);
  Assert.IsTrue(mAnswer.FiresStill, mAnswer.Text);
  Assert.IsTrue(mAnswer.Lines < mAnswer.OriginalLines, mAnswer.Text);
  Assert.Contains(mAnswer.Text, 'SetLength(', 'Routine der Meldung');
  Assert.IsFalse(Pos('Erhoehen', mAnswer.Text) > 0, 'fremde Methode im Fall:'#10 + mAnswer.Text);
  Assert.IsFalse(Pos('mNamen', mAnswer.Text) > 0, 'Name des Projekts im Fall:'#10 + mAnswer.Text);
  Assert.Contains(mAnswer.Text.Split([#10])[mAnswer.FindingLine], '[High(');
  Assert.IsNotEmpty(mAnswer.FindingMessage);
  Assert.AreEqual('Sammeln', mAnswer.Routine);
end;

procedure TRuleMinimalCaseProviderTests.CompilerMessageKeepsCalledRoutine;
var
  mProvider: IRuleMinimalCase;
  mRequest: TRuleMinimalCaseRequest;
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  mRequest := Request('', LineOf(cHead + cCallsOther + cTail, 'mWert := 1'), False);
  mRequest.Code := 'H2077';
  mProvider := TRuleMinimalCaseProvider.Create(ContextsWith(CompleteIndex), Reader(cHead + cCallsOther + cTail));
  Assert.IsTrue(mProvider.Build(mRequest, mAnswer, mError), mError);
  Assert.IsTrue(mAnswer.FiresStill, mAnswer.Text);
  Assert.Contains(mAnswer.Text, 'procedure Fremd;', 'Sammeln ruft Fremd auf');
  Assert.IsFalse(Pos('Summe', mAnswer.Text) > 0, 'fremde Routine im Fall:'#10 + mAnswer.Text);
end;

procedure TRuleMinimalCaseProviderTests.CompilerMessageWithoutSiteKeepsText;
var
  mRequest: TRuleMinimalCaseRequest;
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  mRequest := Request('', 1, True);
  mRequest.Code := 'E2010';
  Assert.IsTrue(BuildRequest(cSetLength, mRequest, mAnswer, mError), mError);
  Assert.IsFalse(mAnswer.FiresStill);
  Assert.AreEqual(cHead + cSetLength + cTail, mAnswer.Text);
end;

procedure TRuleMinimalCaseProviderTests.CompilerMessageFollowsItsSourceLine;
var
  mRequest: TRuleMinimalCaseRequest;
  mAnswer: TRuleMinimalCaseAnswer;
  mError: string;
begin
  mRequest := Request('', 1, True);
  mRequest.Code := 'E2010';
  mRequest.Snippet := 'SetLength(mNamen, Length(mNamen) + 1);';
  Assert.IsTrue(BuildRequest(cSetLength, mRequest, mAnswer, mError), mError);
  Assert.IsTrue(mAnswer.FiresStill, mAnswer.Text);
  Assert.AreEqual('Sammeln', mAnswer.Routine);
  mRequest.Line := LineOf(cHead + cSetLength + cTail, 'mNamen[High');
  mRequest.Snippet := 'Entfernt(mNamen);';
  Assert.IsTrue(BuildRequest(cSetLength, mRequest, mAnswer, mError), mError);
  Assert.IsFalse(mAnswer.FiresStill, 'die Zeile steht nicht mehr da');
  Assert.AreEqual(cHead + cSetLength + cTail, mAnswer.Text);
end;

/// <summary>Neutralisierter Fall zur Meldung ACode in der Zeile mit AMark der Unit AText; keine Stufe darf
/// unterbleiben.</summary>
function NeutralCase(const AText, ACode, AMark: string): TRuleMinimalCaseAnswer;
var
  mProvider: IRuleMinimalCase;
  mRequest: TRuleMinimalCaseRequest;
  mError: string;
begin
  mRequest := Request('', LineOf(AText, AMark), True);
  mRequest.Code := ACode;
  mProvider := TRuleMinimalCaseProvider.Create(Contexts(), Reader(AText));
  Assert.IsTrue(mProvider.Build(mRequest, Result, mError), mError);
  Assert.IsTrue(Result.FiresStill, Result.Text);
  Assert.AreEqual('', string.Join(',', Result.Kept), 'unterblieben: ' + Result.Text);
end;

procedure TRuleMinimalCaseProviderTests.CompilerMessageInDottedUnitLosesNames;
var
  mAnswer: TRuleMinimalCaseAnswer;
begin
  mAnswer := NeutralCase((cHead + cSetLength + cTail).Replace('unit KundenVerwaltung;', 'unit Kunden.Verwaltung;'),
    'E2010', 'mNamen[High');
  Assert.IsFalse(Pos('Kunden', mAnswer.Text) > 0, mAnswer.Text);
  Assert.IsFalse(Pos('mNamen', mAnswer.Text) > 0, mAnswer.Text);
  Assert.IsTrue(mAnswer.Text.StartsWith('unit U1;'), mAnswer.Text);
end;

procedure TRuleMinimalCaseProviderTests.CompilerMessageWithGuidLosesStrings;
const
  cText = 'unit Lohn;'#10#10'interface'#10#10'type'#10'  ILohnMeier = interface'#10 +
    '    [''{6F2C1D4E-0A1B-4C2D-8E3F-1234567890AB}'']'#10 +
    '    function Gehalt(const AKunde: string = ''Meier GmbH''): Integer; deprecated ''nur bis 2024'';'#10 +
    '  end;'#10#10'implementation'#10#10'end.'#10;
var
  mAnswer: TRuleMinimalCaseAnswer;
begin
  mAnswer := NeutralCase(cText, 'W1000', 'function Gehalt');
  Assert.IsFalse(Pos('Meier', mAnswer.Text) > 0, mAnswer.Text);
  Assert.IsFalse(Pos('2024', mAnswer.Text) > 0, mAnswer.Text);
  Assert.IsFalse(Pos('6F2C1D4E', mAnswer.Text) > 0, mAnswer.Text);
end;

procedure TRuleMinimalCaseProviderTests.CompilerMessageLosesTextsInDirectives;
var
  mAnswer: TRuleMinimalCaseAnswer;
begin
  mAnswer := NeutralCase((cHead + cSetLength + cTail).Replace('  mNamen: TArray<string>;'#10'begin'#10,
    '  mNamen: TArray<string>;'#10'begin'#10'  {$REGION ''Lohn Kunde Meier''}'#10 +
    '  {$MESSAGE HINT ''Kennwort geheim''}'#10'  {$ENDREGION}'#10), 'E2010', 'mNamen[High');
  Assert.IsFalse(Pos('Meier', mAnswer.Text) > 0, mAnswer.Text);
  Assert.IsFalse(Pos('geheim', mAnswer.Text) > 0, mAnswer.Text);
end;

procedure TRuleMinimalCaseProviderTests.CompilerMessageLosesNamesInDirectives;
var
  mAnswer: TRuleMinimalCaseAnswer;
begin
  mAnswer := NeutralCase((cHead + cSetLength + cTail).Replace('  mNamen: TArray<string>;'#10'begin'#10,
    '  mNamen: TArray<string>;'#10'begin'#10'  {$I Meier.inc}'#10'  {$IF Defined(KUNDE_MEIER) or Defined(WIN32)}'#10 +
    '  Fremd;'#10'  {$ENDIF KUNDE_MEIER}'#10), 'E2010', 'mNamen[High');
  Assert.IsFalse(Pos('MEIER', UpperCase(mAnswer.Text)) > 0, mAnswer.Text);
  Assert.IsTrue(Pos('{$I File1.inc}', mAnswer.Text) > 0, mAnswer.Text);
  Assert.IsTrue(Pos('{$IF Defined(SYMBOL1) or Defined(WIN32)}', mAnswer.Text) > 0, mAnswer.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleMinimalCaseProviderTests);

end.
