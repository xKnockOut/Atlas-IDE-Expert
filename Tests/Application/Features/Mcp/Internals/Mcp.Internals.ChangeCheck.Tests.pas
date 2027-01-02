unit Mcp.Internals.ChangeCheck.Tests;

// Tests für check_changes (#3923): mehrere geplante Dateien zusammen gegen eine Überlagerung des Index, dazu die
// nicht geänderten Verwender geänderter Deklarationen. Die Regeln laufen wie im Server mit dem gespeicherten Index als
// Projekt (ProjectOver); ohne ihn schwiegen gerade die, die den Stand der anderen Units brauchen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpChangeCheckTests = class
  public
    /// <summary>Aufrufer, der nur zur alten Signatur passt, wird gemeldet; der mitgeänderte Aufrufer nicht.</summary>
    [Test]
    procedure ReportsCallsThatFitOnlyTheOldSignature;
    /// <summary>Eine entfernte Routine ist im nicht geänderten Verwender nicht mehr auflösbar.</summary>
    [Test]
    procedure ReportsRemovedRoutine;
    [Test]
    procedure ReportsOverrideWithOldParameterCount;
    /// <summary>Geänderter Feldtyp: Die Verwendungen werden zum Prüfen genannt.</summary>
    [Test]
    procedure ListsUsesOfChangedFieldType;
    /// <summary>Eine neue Routine in einer geplanten Datei ist in der anderen geplanten Datei bekannt.</summary>
    [Test]
    procedure ChecksPlannedFilesAgainstEachOther;
    /// <summary>Passen Deklaration und Aufrufer in den geplanten Dateien zusammen, meldet keine Regel einen Fehler aus
    /// dem gespeicherten Stand.</summary>
    [Test]
    procedure FittingPlannedFilesHaveNoErrors;
    /// <summary>Der Kopf nennt Regeln, die nicht mitlaufen, und verweist auf check_code (#4354).</summary>
    [Test]
    procedure HeaderPointsToCheckCodeForSkippedRules;
    /// <summary>Ein mitgeplanter Aufrufer, der noch die alte Argumentzahl übergibt, ist ein Fehler.</summary>
    [Test]
    procedure ReportsPlannedCallerWithOldArgumentCount;
    /// <summary>Eine Unit in uses, die der Index nicht kennt: Die Regeln melden deshalb nichts Neues.</summary>
    [Test]
    procedure UnknownUnitCausesNoErrors;
    /// <summary>Nur das Nachladen kennt die Unit, unter ihrem Namen mit Namespace: Sie gilt auch für die Regeln.
    /// </summary>
    [Test]
    procedure LoadedUnitIsKnownToTheRules;
    [Test]
    procedure LeavesIndexUnchanged;
    /// <summary>Ein entfernter Typ fehlt auch, wo er nur als Vorfahr, Feld- oder Parametertyp steht.</summary>
    [Test]
    procedure ReportsRemovedTypeWhereItIsOnlyNamed;
    /// <summary>Auch in einer Klasse, deren Vorfahr nicht im Index steht (Formular ohne VCL), fällt der entfernte Typ
    /// eines Feldes auf.</summary>
    [Test]
    procedure ReportsRemovedTypeBelowUnknownAncestor;
    /// <summary>Ein umgezogener Typ fehlt nur dem Verwender, der die neue Unit nicht einbindet.</summary>
    [Test]
    procedure MovedTypeIsStillKnown;
    /// <summary>Ein Mitglied, das nur noch privat ist, steht noch in der Klasse, ist aber nicht erreichbar.</summary>
    [Test]
    procedure ReportsUseOfMemberMadePrivate;
    /// <summary>Klassen, die eine geänderte Interface-Methode in der alten Form umsetzen, auch über ein abgeleitetes
    /// Interface.</summary>
    [Test]
    procedure ReportsImplementationsOfChangedInterfaceMethod;
    /// <summary>Geänderter Parametertyp bei gleicher Zahl: Der alte Override passt nicht mehr.</summary>
    [Test]
    procedure ReportsOverrideWithOldParameterType;
    /// <summary>Entfernte virtuelle Methode: Der Override hat kein Ziel mehr; eine gleichnamige Methode einer fremden
    /// Klasse bleibt unerwähnt.</summary>
    [Test]
    procedure ReportsOverrideOfRemovedMethod;
    /// <summary>Zuweisung einer Routine ohne Klammer: zu prüfen, denn eine Argumentzahl gibt es dort nicht.</summary>
    [Test]
    procedure ReportsAssignmentOfChangedRoutine;
    /// <summary>Eine Variable mit dem Namen der Routine ist keine Zuweisung der Routine.</summary>
    [Test]
    procedure SkipsVariableNamedLikeChangedRoutine;
    /// <summary>Aufruf mit Typargumenten: Die Klammer steht hinter der spitzen.</summary>
    [Test]
    procedure ReportsGenericCallWithOldArgumentCount;
    /// <summary>Eine entfernte Überladung ist eine geänderte Deklaration; ihre Aufrufe sind zu prüfen.</summary>
    [Test]
    procedure ReportsRemovedOverload;
    /// <summary>Ein Aufruf, dessen Argumentzahl zu keiner Fassung mehr passt.</summary>
    [Test]
    procedure ReportsCallsThatFitNoOverloadAnyMore;
    /// <summary>Eine weitere Überladung ändert an den vorhandenen Aufrufen nichts.</summary>
    [Test]
    procedure AddedOverloadIsNoChange;
    /// <summary>Ein Konstruktor ohne Klammer ist kein Methodenzeiger: „TSport.Create“ meint einen anderen Typ. Ebenso
    /// wenig der Aufruf „M.Stopp;“ einer gleichnamigen Methode ohne Parameter.</summary>
    [Test]
    procedure SkipsForeignCallsWithoutParentheses;
    /// <summary>„K.Zahl“ meint nie die Variable Zahl derselben Unit.</summary>
    [Test]
    procedure ReportsQualifiedCallBesideVariableOfThatName;
    /// <summary>Andere Zahl und anderer Typ zugleich: Die Argumentzahl passt noch, der Typ nicht.</summary>
    [Test]
    procedure ReportsOldTypeWhenTheCountStillFits;
    /// <summary>Eine neue Methode im Interface fehlt den Klassen, die es umsetzen; in einer Klasse stört sie niemanden.
    /// </summary>
    [Test]
    procedure ReportsClassesWithoutNewInterfaceMethod;
    /// <summary>Ohne Fund behauptet der Bericht nicht, dass alles passt.</summary>
    [Test]
    procedure NamesWhatWasLookedFor;
    [Test]
    procedure SkipsDependentsWhenTurnedOff;
    [Test]
    procedure StopsWhenCancelled;
    /// <summary>Unveränderte Signatur: kein Verwender wird gemeldet.</summary>
    [Test]
    procedure ReportsNothingWithoutDeclarationChanges;
    [Test]
    procedure ParsesFilesAndDefaults;
    [Test]
    procedure RejectsInvalidArguments;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Mcp.Contract.Errors,
  Mcp.Internals.RuleScope,
  Shell.Composition.Mcp,
  Mcp.Internals.CodeTools,
  Mcp.Internals.ChangeCheck;

const
  cRoot = 'C:\P';
  cSystemFile = 'C:\Lib\System.pas';
  cBasisFile = 'C:\P\Basis.pas';
  cNutzerFile = 'C:\P\Nutzer.pas';
  cPartnerFile = 'C:\P\Partner.pas';
  cErbeFile = 'C:\P\Erbe.pas';
  cLagerFile = 'C:\P\Lager.pas';
  cKundeFile = 'C:\P\Kunde.pas';
  cSystem =
    'unit System;'#10 +
    'interface'#10 +
    'type'#10 +
    '  Integer = -2147483648..2147483647;'#10 +
    '  TObject = class'#10 +
    '    constructor Create;'#10 +
    '  end;'#10 +
    '  IInterface = interface'#10 +
    '  end;'#10 +
    '  TInterfacedObject = class(TObject, IInterface)'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'constructor TObject.Create;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBox = class'#10 +
    '  public'#10 +
    '    Wert: Integer;'#10 +
    '    procedure Lauf(A: Integer); virtual;'#10 +
    '  end;'#10 +
    'procedure Melde(A: Integer);'#10 +
    'procedure Zaehle;'#10 +
    'implementation'#10 +
    'procedure TBox.Lauf(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Melde(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Zaehle;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cNutzer =
    'unit Nutzer;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Basis;'#10 +
    'procedure Start;'#10 +
    'var'#10 +
    '  B: TBox;'#10 +
    'begin'#10 +
    '  Melde(1);'#10 +
    '  Zaehle;'#10 +
    '  B := TBox.Create;'#10 +
    '  B.Wert := 2;'#10 +
    'end;'#10 +
    'initialization'#10 +
    '  Start;'#10 +
    'end.';
  cPartner =
    'unit Partner;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Basis;'#10 +
    'procedure Los;'#10 +
    'begin'#10 +
    '  Melde(1);'#10 +
    'end;'#10 +
    'initialization'#10 +
    '  Los;'#10 +
    'end.';
  cErbe =
    'unit Erbe;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'type'#10 +
    '  TErbe = class(TBox)'#10 +
    '  public'#10 +
    '    procedure Lauf(A: Integer); override;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TErbe.Lauf(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cLager =
    'unit Lager;'#10 +
    'interface'#10 +
    'type'#10 +
    '  IStore = interface'#10 +
    '    procedure Save(A: Integer);'#10 +
    '  end;'#10 +
    '  IArchiv = interface(IStore)'#10 +
    '  end;'#10 +
    '  TMotor = class'#10 +
    '  public'#10 +
    '    procedure Start(A: Integer); virtual;'#10 +
    '    procedure Stopp;'#10 +
    '  end;'#10 +
    '  TWerkzeug = class'#10 +
    '  public'#10 +
    '    procedure Exec<T>(A: T);'#10 +
    '  end;'#10 +
    '  TMarke = class'#10 +
    '  public'#10 +
    '    constructor Create(A: Integer);'#10 +
    '    procedure Stopp(A: Integer);'#10 +
    '    function Zahl: Integer;'#10 +
    '  end;'#10 +
    'function Wahl(A: Integer): Integer; overload;'#10 +
    'function Wahl(A: string): Integer; overload;'#10 +
    'procedure Sende(A: Integer);'#10 +
    'implementation'#10 +
    'procedure TMotor.Start(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TMotor.Stopp;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TWerkzeug.Exec<T>(A: T);'#10 +
    'begin'#10 +
    'end;'#10 +
    'constructor TMarke.Create(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TMarke.Stopp(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'function TMarke.Zahl: Integer;'#10 +
    'begin'#10 +
    '  Result := 1;'#10 +
    'end;'#10 +
    'function Wahl(A: Integer): Integer;'#10 +
    'begin'#10 +
    '  Result := A;'#10 +
    'end;'#10 +
    'function Wahl(A: string): Integer;'#10 +
    'begin'#10 +
    '  Result := 0;'#10 +
    'end;'#10 +
    'procedure Sende(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cKunde =
    'unit Kunde;'#10 +
    'interface'#10 +
    'uses Lager;'#10 +
    'type'#10 +
    '  TKiste = class(TInterfacedObject, IStore)'#10 +
    '  public'#10 +
    '    procedure Save(A: Integer);'#10 +
    '  end;'#10 +
    '  TMappe = class(TInterfacedObject, IArchiv)'#10 +
    '  public'#10 +
    '    procedure Save(A: Integer);'#10 +
    '  end;'#10 +
    '  TSport = class(TMotor)'#10 +
    '  private'#10 +
    '    FStore: IStore;'#10 +
    '  public'#10 +
    '    procedure Start(A: Integer); override;'#10 +
    '    procedure Nimm(const S: IStore);'#10 +
    '  end;'#10 +
    '  TBasis = class'#10 +
    '    procedure Start(A: Integer); virtual;'#10 +
    '  end;'#10 +
    '  TFremd = class(TBasis)'#10 +
    '    procedure Start(A: Integer); override;'#10 +
    '  end;'#10 +
    '  TMelder = procedure(A: Integer);'#10 +
    'implementation'#10 +
    'procedure TKiste.Save(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TMappe.Save(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TSport.Start(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TSport.Nimm(const S: IStore);'#10 +
    'begin'#10 +
    '  FStore := S;'#10 +
    'end;'#10 +
    'procedure TBasis.Start(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TFremd.Start(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Zeige(Start: Integer);'#10 +
    'var'#10 +
    '  Ende: Integer;'#10 +
    '  Zahl: Integer;'#10 +
    'begin'#10 +
    '  Zahl := 1;'#10 +
    '  Ende := Start;'#10 +
    'end;'#10 +
    'procedure Los;'#10 +
    'var'#10 +
    '  M: TSport;'#10 +
    '  W: TWerkzeug;'#10 +
    '  F: TMelder;'#10 +
    '  K: TMarke;'#10 +
    'begin'#10 +
    '  K := TMarke.Create(1);'#10 +
    '  K.Stopp(1);'#10 +
    '  M := TSport.Create;'#10 +
    '  W := TWerkzeug.Create;'#10 +
    '  M.Stopp;'#10 +
    '  W.Exec<Integer>(1);'#10 +
    '  F := Sende;'#10 +
    '  F(Wahl(''abc''));'#10 +
    '  F(K.Zahl);'#10 +
    'end;'#10 +
    'initialization'#10 +
    '  Los;'#10 +
    'end.';

type
  TSaved = record
    FileName: string;
    Text: string;
  end;

function SavedFiles: TArray<TSaved>;
const
  cFiles: array[0..6] of string = (cSystemFile, cBasisFile, cNutzerFile, cPartnerFile, cErbeFile, cLagerFile,
    cKundeFile);
  cTexts: array[0..6] of string = (cSystem, cBasis, cNutzer, cPartner, cErbe, cLager, cKunde);
var
  mIndex: Integer;
begin
  SetLength(Result, Length(cFiles));
  for mIndex := 0 to High(cFiles) do
  begin
    Result[mIndex].FileName := cFiles[mIndex];
    Result[mIndex].Text := cTexts[mIndex];
  end;
end;

function ReadSaved(const AFileName: string; out AText: string): Boolean;
var
  mSaved: TSaved;
begin
  for mSaved in SavedFiles do
  begin
    if SameText(mSaved.FileName, AFileName) then
    begin
      AText := mSaved.Text;
      Exit(True);
    end;
  end;
  Result := False;
end;

function NewIndex: ISymbolIndex;
var
  mSaved: TSaved;
begin
  Result := TSymbolIndex.Create;
  for mSaved in SavedFiles do
  begin
    Result.AddUnit(TIndexExtractor.ExtractText(mSaved.Text, mSaved.FileName, nil));
  end;
end;

function Planned(const AFileName, AText: string): TMcpPlannedFile;
begin
  Result := Default(TMcpPlannedFile);
  Result.FileName := AFileName;
  Result.Text := AText;
end;

function RequestOf(const AFiles: array of TMcpPlannedFile): TMcpChangeCheckRequest;
var
  mIndex: Integer;
begin
  Result := Default(TMcpChangeCheckRequest);
  SetLength(Result.Files, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    Result.Files[mIndex] := AFiles[mIndex];
  end;
  Result.Dependents := True;
end;

/// <summary>Projekt der Regeln mit dem gespeicherten Index AIndex und den Namespaces ANamespaces, wie es der Server je
/// Datei liefert.</summary>
function ProjectOver(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>): TCheckProjectFunc;
begin
  Result :=
    function(const AFileName: string): TCheckProject
    begin
      Result := Default(TCheckProject);
      Result.FileName := AFileName;
      Result.Services.Index := AIndex;
      Result.Services.Namespaces := ANamespaces;
    end;
end;

/// <summary>Bericht von check_changes über den gespeicherten Stand in AIndex mit dem Nachladen AEnsure und den
/// Namespaces ANamespaces.</summary>
function RunLoading(const AIndex: ISymbolIndex; const ARequest: TMcpChangeCheckRequest;
  const AEnsure: TEnsureUnitFunc; const ANamespaces: TArray<string>): string;
var
  mCode: TMcpCodeTools;
  mCheck: TMcpChangeCheck;
begin
  mCode := TMcpCodeTools.Create(AIndex, ReadSaved, nil, AEnsure);
  try
    mCode.Namespaces := ANamespaces;
    mCheck := TMcpChangeCheck.Create(mCode, AIndex, ReadSaved);
    try
      Result := mCheck.Run(TMcpRuleScope.Checking(TMcpComposition.TextChecks(ProjectOver(AIndex, ANamespaces), nil),
        TServerSettings.Default, cRoot), ARequest);
    finally
      mCheck.Free;
    end;
  finally
    mCode.Free;
  end;
end;

/// <summary>Wie RunLoading ohne Nachladen und Namespaces.</summary>
function RunWith(const AIndex: ISymbolIndex; const ARequest: TMcpChangeCheckRequest): string;
begin
  Result := RunLoading(AIndex, ARequest, nil, nil);
end;

function Run(const ARequest: TMcpChangeCheckRequest): string;
begin
  Result := RunWith(NewIndex, ARequest);
end;

function BasisWith(const AOld, ANew: string): string;
begin
  Result := StringReplace(cBasis, AOld, ANew, [rfReplaceAll]);
end;

/// <summary>Basis mit einer weiteren Routine Neu.</summary>
function BasisWithNew: string;
begin
  Result := BasisWith('implementation', 'procedure Neu;'#10'implementation'#10'procedure Neu;'#10'begin'#10'end;');
end;

/// <summary>Bericht zu Lager mit ANew statt AOld (überall); AOld muss vorkommen. Kunde bleibt unverändert.</summary>
function RunLager(const AOld, ANew: string): string;
begin
  Assert.IsTrue(cLager.Contains(AOld), AOld);
  Result := Run(RequestOf([Planned(cLagerFile, StringReplace(cLager, AOld, ANew, [rfReplaceAll]))]));
end;

/// <summary>Lager ohne die Überladung von Wahl mit einem String.</summary>
function LagerWithOneChoice: string;
begin
  Result := cLager.Replace('function Wahl(A: string): Integer; overload;'#10, '')
    .Replace('function Wahl(A: string): Integer;'#10'begin'#10'  Result := 0;'#10'end;'#10, '');
  Assert.IsFalse(Result.Contains('A: string'), Result);
end;

{ TMcpChangeCheckTests }

procedure TMcpChangeCheckTests.ReportsCallsThatFitOnlyTheOldSignature;
var
  mText: string;
begin
  mText := Run(RequestOf([
    Planned(cBasisFile, BasisWith('Melde(A: Integer)', 'Melde(A, B: Integer)')),
    Planned(cPartnerFile, StringReplace(cPartner, 'Melde(1)', 'Melde(1, 2)', []))]));
  Assert.Contains(mText, 'Nutzer.pas(9): Melde(1);', mText);
  Assert.DoesNotContain(mText, 'error [', mText);
  Assert.Contains(mText, 'Melde(A, B: Integer)', mText);
  Assert.IsFalse(mText.Contains('Partner.pas('), mText);
end;

procedure TMcpChangeCheckTests.ReportsRemovedRoutine;
var
  mText: string;
begin
  mText := Run(RequestOf([Planned(cBasisFile, BasisWith('procedure Zaehle;', ''))]));
  Assert.Contains(mText, 'Nutzer.pas(10)', mText);
  Assert.Contains(mText, 'Zaehle', mText);
end;

procedure TMcpChangeCheckTests.ReportsOverrideWithOldParameterCount;
var
  mText: string;
begin
  mText := Run(RequestOf([Planned(cBasisFile, BasisWith('Lauf(A: Integer)', 'Lauf(A, B: Integer)'))]));
  Assert.Contains(mText, 'Erbe.pas(7)', mText);
  Assert.Contains(mText, 'override', mText);
end;

procedure TMcpChangeCheckTests.ListsUsesOfChangedFieldType;
var
  mText: string;
begin
  mText := Run(RequestOf([Planned(cBasisFile, BasisWith('Wert: Integer', 'Wert: string'))]));
  Assert.Contains(mText, 'Nutzer.pas(12): B.Wert := 2;', mText);
  Assert.Contains(mText, 'string', mText);
end;

procedure TMcpChangeCheckTests.ChecksPlannedFilesAgainstEachOther;
var
  mText: string;
begin
  mText := Run(RequestOf([
    Planned(cBasisFile, BasisWithNew),
    Planned(cPartnerFile, StringReplace(cPartner, 'Melde(1);', 'Neu;', []))]));
  Assert.IsFalse(mText.Contains('"Neu"'), mText);
  Assert.DoesNotContain(mText, 'error [', mText);
  Assert.Contains(mText, 'Partner.pas', mText);
end;

procedure TMcpChangeCheckTests.FittingPlannedFilesHaveNoErrors;
var
  mText: string;
begin
  mText := Run(RequestOf([
    Planned(cBasisFile, BasisWith('Lauf(A: Integer)', 'Lauf(A, B: Integer)')),
    Planned(cErbeFile, cErbe.Replace('Lauf(A: Integer)', 'Lauf(A, B: Integer)'))]));
  Assert.DoesNotContain(mText, 'error [', mText);
  Assert.DoesNotContain(mText, 'Erbe.pas(', mText);
end;

procedure TMcpChangeCheckTests.HeaderPointsToCheckCodeForSkippedRules;
var
  mText: string;
begin
  mText := Run(RequestOf([Planned(cErbeFile, cErbe)]));
  Assert.Contains(mText, 'field-not-freed', mText);
  Assert.Contains(mText, 'virtual-call-in-constructor', mText);
  Assert.Contains(mText, 'check_code', mText);
end;

procedure TMcpChangeCheckTests.ReportsPlannedCallerWithOldArgumentCount;
var
  mText: string;
begin
  mText := Run(RequestOf([
    Planned(cBasisFile, BasisWith('Melde(A: Integer)', 'Melde(A, B: Integer)')),
    Planned(cPartnerFile, cPartner + #10)]));
  Assert.Contains(mText, '7:3: error [argument-count-mismatch]', mText);
end;

procedure TMcpChangeCheckTests.UnknownUnitCausesNoErrors;
var
  mText: string;
begin
  mText := Run(RequestOf([
    Planned(cBasisFile, BasisWithNew),
    Planned(cPartnerFile, cPartner.Replace('uses Basis;', 'uses Basis, Fremd;').Replace('Melde(1);',
      'Neu;'#10'  FremdesTun(1);'#10'  TFremdes.Create;'))]));
  Assert.DoesNotContain(mText, 'error [', mText);
  // Die Namensprüfung selbst meldet weiter „nicht auflösbar“; die Regel hielte die Namen für nicht deklariert.
  Assert.DoesNotContain(mText, 'nicht deklariert', mText);
end;

procedure TMcpChangeCheckTests.LoadedUnitIsKnownToTheRules;
const
  cKern = 'unit System.Kern;'#10'interface'#10'procedure Trage(A: Integer);'#10'implementation'#10 +
    'procedure Trage(A: Integer);'#10'begin'#10'end;'#10'end.';
var
  mIndex: ISymbolIndex;
  mText: string;
begin
  mIndex := NewIndex;
  mText := RunLoading(mIndex, RequestOf([Planned(cPartnerFile, cPartner.Replace('uses Basis;', 'uses Basis, Kern;')
    .Replace('Melde(1);', 'Melde(1);'#10'  Trage(1, 2);'))]),
    function(const AUnitName: string): Boolean
    begin
      Result := SameText(AUnitName, 'Kern');
      if Result then
      begin
        mIndex.AddUnit(TIndexExtractor.ExtractText(cKern, 'C:\Lib\System.Kern.pas', nil));
      end;
    end, ['System']);
  Assert.Contains(mText, 'error [argument-count-mismatch] [Konfidenz hoch] Trage erwartet', mText);
end;

procedure TMcpChangeCheckTests.ReportsRemovedTypeWhereItIsOnlyNamed;
var
  mText: string;
begin
  mText := RunLager('IStore', 'IDing');
  Assert.Contains(mText, 'Kunde.pas(5): TKiste = class(TInterfacedObject, IStore)', 'Vorfahr: ' + mText);
  Assert.Contains(mText, 'Kunde.pas(15): FStore: IStore;', 'Feld: ' + mText);
  Assert.Contains(mText, 'Kunde.pas(18): procedure Nimm(const S: IStore);', 'Parameter: ' + mText);
  mText := RunLager('TWerkzeug', 'TGeraet');
  Assert.Contains(mText, 'W: TWerkzeug;', 'lokale Variable: ' + mText);
  Assert.Contains(mText, 'W := TWerkzeug.Create;', 'Ausdruck: ' + mText);
end;

procedure TMcpChangeCheckTests.ReportsRemovedTypeBelowUnknownAncestor;
var
  mText: string;
begin
  mText := Run(RequestOf([Planned(cLagerFile, cLager.Replace('IStore', 'IDing').Replace('TMotor', 'TAntrieb'))]));
  Assert.Contains(mText, 'Kunde.pas(13): TSport = class(TMotor)', 'Vorfahr: ' + mText);
  Assert.Contains(mText, 'Kunde.pas(15): FStore: IStore;', 'Feld in der Klasse ohne bekannten Vorfahren: ' + mText);
end;

procedure TMcpChangeCheckTests.MovedTypeIsStillKnown;
var
  mText: string;
begin
  mText := Run(RequestOf([
    Planned(cLagerFile, cLager.Replace('TWerkzeug', 'TGeraet')),
    Planned(cBasisFile, cBasis.Replace('type'#10, 'type'#10'  TWerkzeug = class'#10'  end;'#10))]));
  Assert.Contains(mText, 'W: TWerkzeug;', 'Kunde bindet Basis nicht ein: ' + mText);
  mText := Run(RequestOf([
    Planned(cLagerFile, cLager.Replace('TWerkzeug', 'TGeraet')),
    Planned(cBasisFile, cBasis.Replace('type'#10, 'type'#10'  TWerkzeug = class'#10'  end;'#10)),
    Planned(cKundeFile, cKunde.Replace('uses Lager;', 'uses Lager, Basis;'))]));
  Assert.DoesNotContain(mText, '"TWerkzeug" gibt es nicht mehr', mText);
end;

procedure TMcpChangeCheckTests.ReportsUseOfMemberMadePrivate;
var
  mText: string;
begin
  mText := RunLager('    procedure Stopp;'#10, '  private'#10'    procedure Stopp;'#10);
  Assert.Contains(mText, 'TMotor.Stopp entfernt', mText);
  Assert.Contains(mText, ': M.Stopp;', mText);
end;

procedure TMcpChangeCheckTests.ReportsImplementationsOfChangedInterfaceMethod;
var
  mText: string;
begin
  mText := RunLager('Save(A: Integer)', 'Save(A, B: Integer)');
  Assert.Contains(mText, 'Kunde.pas(7): procedure Save(A: Integer);', mText);
  Assert.Contains(mText, 'Kunde.pas(11): procedure Save(A: Integer);', 'abgeleitetes Interface: ' + mText);
  mText := RunLager('Save(A: Integer)', 'Save(A: Int64)');
  Assert.Contains(mText, 'Kunde.pas(7): procedure Save(A: Integer);', 'anderer Typ: ' + mText);
end;

procedure TMcpChangeCheckTests.ReportsOverrideWithOldParameterType;
var
  mText: string;
begin
  mText := RunLager('Start(A: Integer)', 'Start(A: Int64)');
  Assert.Contains(mText, 'Kunde.pas(17): procedure Start(A: Integer); override;', mText);
  Assert.DoesNotContain(mText, 'TFremd.Start', mText);
end;

procedure TMcpChangeCheckTests.ReportsOverrideOfRemovedMethod;
var
  mText: string;
begin
  mText := RunLager('Start(', 'Beginne(');
  Assert.Contains(mText, 'Kunde.pas(17): procedure Start(A: Integer); override;', mText);
  Assert.DoesNotContain(mText, 'Kunde.pas(24)', mText);
end;

procedure TMcpChangeCheckTests.ReportsAssignmentOfChangedRoutine;
var
  mText: string;
begin
  mText := RunLager('Sende(A: Integer)', 'Sende(A, B: Integer)');
  Assert.Contains(mText, ': F := Sende; – prüfen', mText);
end;

procedure TMcpChangeCheckTests.SkipsVariableNamedLikeChangedRoutine;
var
  mText: string;
begin
  mText := RunLager('Start(A: Integer)', 'Start(A, B: Integer)');
  Assert.Contains(mText, 'Kunde.pas(17)', mText);
  Assert.DoesNotContain(mText, 'Ende := Start;', mText);
end;

procedure TMcpChangeCheckTests.ReportsGenericCallWithOldArgumentCount;
var
  mText: string;
begin
  mText := RunLager('Exec<T>(A: T)', 'Exec<T>(A: T; B: Integer)');
  Assert.Contains(mText, ': W.Exec<Integer>(1); – 1 Argumente', mText);
end;

procedure TMcpChangeCheckTests.ReportsRemovedOverload;
var
  mText: string;
begin
  mText := Run(RequestOf([Planned(cLagerFile, LagerWithOneChoice)]));
  Assert.Contains(mText, 'Geänderte Deklarationen im interface: 1', mText);
  Assert.Contains(mText, 'Wahl(A: string)', mText);
  Assert.Contains(mText, ': F(Wahl(''abc'')); – prüfen', mText);
end;

procedure TMcpChangeCheckTests.ReportsCallsThatFitNoOverloadAnyMore;
var
  mText: string;
begin
  mText := Run(RequestOf([Planned(cLagerFile, LagerWithOneChoice.Replace('Wahl(A: Integer)',
    'Wahl(A, B: Integer)'))]));
  Assert.Contains(mText, 'Geänderte Deklarationen im interface: 2', mText);
  Assert.Contains(mText, ': F(Wahl(''abc'')); – 1 Argumente', mText);
end;

procedure TMcpChangeCheckTests.AddedOverloadIsNoChange;
var
  mText: string;
begin
  mText := RunLager('procedure Sende(A: Integer);', 'procedure Sende(A: Integer); overload;'#10 +
    'procedure Sende(A, B: Integer); overload;');
  Assert.Contains(mText, 'Keine geänderten Deklarationen', mText);
end;

procedure TMcpChangeCheckTests.SkipsForeignCallsWithoutParentheses;
var
  mText: string;
begin
  mText := RunLager('Create(A: Integer)', 'Create(A, B: Integer)');
  Assert.Contains(mText, ': K := TMarke.Create(1); – 1 Argumente', mText);
  Assert.DoesNotContain(mText, 'TSport.Create', mText);
  mText := RunLager('Stopp(A: Integer)', 'Stopp(A, B: Integer)');
  Assert.Contains(mText, ': K.Stopp(1); – 1 Argumente', mText);
  Assert.DoesNotContain(mText, 'M.Stopp;', mText);
end;

procedure TMcpChangeCheckTests.ReportsQualifiedCallBesideVariableOfThatName;
var
  mText: string;
begin
  mText := RunLager('Zahl: Integer', 'Zahl(A: Integer): Integer');
  Assert.Contains(mText, ': F(K.Zahl); – 0 Argumente', mText);
  Assert.DoesNotContain(mText, 'Zahl := 1;', mText);
end;

procedure TMcpChangeCheckTests.ReportsOldTypeWhenTheCountStillFits;
var
  mText: string;
begin
  mText := Run(RequestOf([Planned(cBasisFile, BasisWith('Melde(A: Integer)', 'Melde(A: string; B: Integer = 0)'))]));
  Assert.Contains(mText, 'Nutzer.pas(9): Melde(1); – prüfen', mText);
  mText := Run(RequestOf([Planned(cBasisFile, BasisWith('Melde(A: Integer)', 'Melde(A: Integer; B: string = '''')'))]));
  Assert.DoesNotContain(mText, 'Nutzer.pas(9)', 'weiterer Parameter mit Vorgabe: ' + mText);
  mText := Run(RequestOf([Planned(cBasisFile, BasisWith('Lauf(A: Integer)', 'Lauf(A: string = '''')'))]));
  Assert.Contains(mText, 'Erbe.pas(7)', 'Override: ' + mText);
  mText := Run(RequestOf([Planned(cBasisFile, BasisWith('Lauf(A: Integer)', 'Lauf(A: Integer = 0)'))]));
  Assert.DoesNotContain(mText, 'Erbe.pas(', 'nur ein Vorgabewert: ' + mText);
end;

procedure TMcpChangeCheckTests.ReportsClassesWithoutNewInterfaceMethod;
const
  cSave = '    procedure Save(A: Integer);'#10;
  cStopp = '    procedure Stopp;'#10;
var
  mText: string;
begin
  mText := RunLager(cSave, cSave + '    procedure Load;'#10);
  Assert.Contains(mText, 'Geänderte Deklarationen im interface: 1', mText);
  Assert.Contains(mText, 'Kunde.pas(5): TKiste = class(TInterfacedObject, IStore)', mText);
  Assert.Contains(mText, 'Kunde.pas(9): TMappe = class(TInterfacedObject, IArchiv)', 'abgeleitet: ' + mText);
  // An der gleichnamigen Methode: Ihr Kopf passt zu einer der beiden Fassungen nicht.
  mText := RunLager(cSave, '    procedure Save(A: Integer); overload;'#10 +
    '    procedure Save(A, B: Integer); overload;'#10);
  Assert.Contains(mText, 'Kunde.pas(7)', 'weitere Überladung: ' + mText);
  mText := RunLager(cStopp, cStopp + '    procedure Warte;'#10);
  Assert.Contains(mText, 'Keine geänderten Deklarationen', 'Klasse: ' + mText);
end;

procedure TMcpChangeCheckTests.NamesWhatWasLookedFor;
var
  mText: string;
begin
  mText := RunLager('    procedure Stopp;', '    procedure Stopp(A: Integer = 0);');
  Assert.Contains(mText, 'keine unpassende Stelle gefunden', mText);
end;

procedure TMcpChangeCheckTests.LeavesIndexUnchanged;
var
  mIndex: ISymbolIndex;
  mLocations: TArray<TSymbolLocation>;
begin
  mIndex := NewIndex;
  RunWith(mIndex, RequestOf([Planned(cBasisFile, BasisWith('Melde(A: Integer)', 'Melde(A, B: Integer)'))]));
  mLocations := mIndex.FindSymbols('Melde');
  Assert.IsTrue(Length(mLocations) > 0);
  Assert.AreEqual(1, mLocations[0].Symbol.MaxArgs);
  Assert.AreEqual(Integer(Length(SavedFiles)), mIndex.UnitCount);
end;

procedure TMcpChangeCheckTests.SkipsDependentsWhenTurnedOff;
var
  mRequest: TMcpChangeCheckRequest;
  mText: string;
begin
  mRequest := RequestOf([Planned(cBasisFile, BasisWith('Melde(A: Integer)', 'Melde(A, B: Integer)'))]);
  mRequest.Dependents := False;
  mText := Run(mRequest);
  Assert.IsFalse(mText.Contains('Nutzer.pas('), mText);
  Assert.Contains(mText, 'dependents', mText);
end;

procedure TMcpChangeCheckTests.StopsWhenCancelled;
var
  mRequest: TMcpChangeCheckRequest;
  mText: string;
begin
  mRequest := RequestOf([Planned(cBasisFile, BasisWith('Melde(A: Integer)', 'Melde(A, B: Integer)'))]);
  mRequest.Cancelled :=
    function: Boolean
    begin
      Result := True;
    end;
  mText := Run(mRequest);
  Assert.IsFalse(mText.Contains('Nutzer.pas('), mText);
  Assert.Contains(mText, 'Abgebrochen', mText);
end;

procedure TMcpChangeCheckTests.ReportsNothingWithoutDeclarationChanges;
var
  mText: string;
begin
  mText := Run(RequestOf([Planned(cBasisFile, cBasis)]));
  Assert.IsFalse(mText.Contains('Nutzer.pas('), mText);
  Assert.Contains(mText, 'Keine geänderten Deklarationen', mText);
end;

function Arguments(const AJson: string): TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
end;

function Same: TFunc<string, string>;
begin
  Result :=
    function(AName: string): string
    begin
      Result := AName;
    end;
end;

procedure TMcpChangeCheckTests.ParsesFilesAndDefaults;
var
  mArguments: TJSONObject;
  mRequest: TMcpChangeCheckRequest;
begin
  mArguments := Arguments('{"files":[{"file":"A.pas","text":"x"},{"file":"B.pas","text":"y","startLine":3}]}');
  try
    mRequest := TMcpChangeCheckRequest.Parse(mArguments, Same());
  finally
    mArguments.Free;
  end;
  Assert.AreEqual(2, Integer(Length(mRequest.Files)));
  Assert.AreEqual('B.pas', mRequest.Files[1].FileName);
  Assert.AreEqual(3, mRequest.Files[1].EndLine);
  Assert.AreEqual(0, mRequest.Files[0].StartLine);
  Assert.IsTrue(mRequest.Dependents);
end;

procedure ExpectToolError(const AJson: string);
var
  mArguments: TJSONObject;
begin
  mArguments := Arguments(AJson);
  try
    Assert.WillRaise(
      procedure
      begin
        TMcpChangeCheckRequest.Parse(mArguments, Same());
      end, EMcpToolError, AJson);
  finally
    mArguments.Free;
  end;
end;

procedure TMcpChangeCheckTests.RejectsInvalidArguments;
var
  mFiles: string;
  mIndex: Integer;
begin
  ExpectToolError('{}');
  ExpectToolError('{"files":[]}');
  ExpectToolError('{"files":[{"file":"A.pas"}]}');
  ExpectToolError('{"files":[{"file":"A.pas","text":"x"},{"file":"a.pas","text":"y"}]}');
  mFiles := '';
  for mIndex := 0 to 20 do
  begin
    mFiles := mFiles + Format(',{"file":"F%d.pas","text":""}', [mIndex]);
  end;
  ExpectToolError('{"files":[' + Copy(mFiles, 2, MaxInt) + ']}');
end;

end.
