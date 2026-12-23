unit Mcp.ChangeCheck.Tests;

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
  Mcp.Server,
  Mcp.Contract,
  Shell.Composition.Mcp,
  Mcp.CodeTools,
  Mcp.ChangeCheck;

const
  cRoot = 'C:\P';
  cSystemFile = 'C:\Lib\System.pas';
  cBasisFile = 'C:\P\Basis.pas';
  cNutzerFile = 'C:\P\Nutzer.pas';
  cPartnerFile = 'C:\P\Partner.pas';
  cErbeFile = 'C:\P\Erbe.pas';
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

type
  TSaved = record
    FileName: string;
    Text: string;
  end;

function SavedFiles: TArray<TSaved>;
const
  cFiles: array[0..4] of string = (cSystemFile, cBasisFile, cNutzerFile, cPartnerFile, cErbeFile);
  cTexts: array[0..4] of string = (cSystem, cBasis, cNutzer, cPartner, cErbe);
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
