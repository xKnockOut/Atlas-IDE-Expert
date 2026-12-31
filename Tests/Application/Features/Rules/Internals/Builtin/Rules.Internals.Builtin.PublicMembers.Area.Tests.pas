/// <summary>Tests zu TPublicMemberArea, dem Suchbereich von unused-public-member über die Dateien der Projekte.</summary>
unit Rules.Internals.Builtin.PublicMembers.Area.Tests;

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.Group,
  Rules.Internals.Builtin.PublicMembers.Files,
  Rules.Internals.Builtin.PublicMembers.Area;

type
  /// <summary>Suchbereich über eine Anwendung und ein Testprojekt mit Texten aus dem Speicher.</summary>
  [TestFixture]
  TPublicMemberAreaTests = class
  private
    FIndex: ISymbolIndex;
    FTexts: TDictionary<string, string>;
    FReads: Integer;
    /// <summary>True: Jeder Lesezugriff scheitert mit EInOutError.</summary>
    FLocked: Boolean;
    FNames: TPublicMemberNames;
    /// <summary>Legt die Datei AFileName mit dem Text AText an; Units kommen auch in den Index.</summary>
    procedure Put(const AFileName, AText: string);
    /// <summary>Anwendung mit Eins, Zwei und einem Formular, dazu ein Testprojekt mit Zwei und Probe.</summary>
    function Projects: TArray<TGroupProject>;
    /// <summary>Dienste eines Laufs über FTexts; zählt die Lesezugriffe in FReads.</summary>
    function RunFiles: IProjectGroupFiles;
    /// <summary>Suchbereich über Projects, an die Dienste eines Laufs gebunden; gehört dem Aufrufer.</summary>
    function NewArea: TPublicMemberArea;
  public
    /// <summary>Texte und Index der Projekte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Texte und Index frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jede Unit steht einmal im Suchbereich; nur wer in keiner Anwendung steht, gilt als Test.</summary>
    [Test]
    procedure FileOfApplicationIsNoTest;
    /// <summary>Literale der geprüften Unit zählen nicht, die der anderen schon.</summary>
    [Test]
    procedure StringsSkipOwnFile;
    /// <summary>Registrierungen der geprüften Unit zählen nicht, die der anderen schon.</summary>
    [Test]
    procedure RegistersSkipsOwnFile;
    /// <summary>Eine Unit ohne Eintrag im Index kann jede Klasse registrieren, außer sie ist die geprüfte.</summary>
    [Test]
    procedure UnknownFileRegistersEverything;
    /// <summary>Ein nicht lesbares Formular wird erkannt.</summary>
    [Test]
    procedure MissingFormIsUnreadable;
    /// <summary>Der nächste Lauf fragt dieselben Dateien, ohne sie noch einmal zu lesen.</summary>
    [Test]
    procedure NextRunReadsNothingAgain;
    /// <summary>Scheitert das Lesen der Formulare mit einer Ausnahme, fragt der nächste Aufruf neu.</summary>
    [Test]
    procedure FailedFormReadIsRepeated;
    /// <summary>Scheitert die Suche nach Registrierungen mit einer Ausnahme, bleibt keine halbe Liste stehen.
    /// </summary>
    [Test]
    procedure FailedRegisterSearchIsRepeated;
    /// <summary>Andere Projekte, anderer Suchbereich.</summary>
    [Test]
    procedure KeyNamesProjects;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Architecture.Adapters.GroupFiles,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex;

const
  cOne = 'C:\P\Eins.pas';
  cTwo = 'C:\P\Zwei.pas';
  cProbe = 'C:\P\Probe.pas';
  cForm = 'C:\P\Eins.dfm';

/// <summary>Projekt AFileName mit den Units ASources und den Formularen AForms.</summary>
function Project(const AFileName: string; AIsTest: Boolean; const ASources, AForms: TArray<string>): TGroupProject;
begin
  Result := Default(TGroupProject);
  Result.FileName := AFileName;
  Result.IsTest := AIsTest;
  Result.Sources := ASources;
  Result.Forms := AForms;
end;

/// <summary>Unit AName mit der Anweisung ABody.</summary>
function UnitText(const AName, ABody: string): string;
begin
  Result := 'unit ' + AName + ';'#13#10'interface'#13#10'procedure Lauf;'#13#10'implementation'#13#10 +
    'procedure Lauf;'#13#10'begin'#13#10 + ABody + #13#10'end;'#13#10'end.';
end;

{ TPublicMemberAreaTests }

procedure TPublicMemberAreaTests.Setup;
begin
  FReads := 0;
  FLocked := False;
  FNames := TPublicMemberNames.Create;
  FIndex := TSymbolIndex.Create;
  FTexts := TDictionary<string, string>.Create;
  Put(cOne, UnitText('Eins', '  Rufe(''Melde''); RegisterClass(TEins);'));
  Put(cTwo, UnitText('Zwei', '  Rufe(''Zeige'');'));
  Put(cProbe, UnitText('Probe', '  Rufe(''Pruefe'');'));
  Put(cForm, 'object Eins: TEins'#13#10'  OnClick = EinsClick'#13#10'end');
end;

procedure TPublicMemberAreaTests.TearDown;
begin
  FIndex := nil;
  FreeAndNil(FTexts);
  FreeAndNil(FNames);
end;

procedure TPublicMemberAreaTests.Put(const AFileName, AText: string);
begin
  FTexts.AddOrSetValue(UpperCase(AFileName), AText);
  if AFileName.EndsWith('.pas') then
  begin
    FIndex.AddUnit(TIndexExtractor.ExtractText(AText, AFileName, nil, nil, True));
  end;
end;

function TPublicMemberAreaTests.Projects: TArray<TGroupProject>;
begin
  SetLength(Result, 2);
  Result[0] := Project('C:\P\App.dproj', False, TArray<string>.Create(cOne, cTwo), TArray<string>.Create(cForm));
  Result[1] := Project('C:\P\AppTests.dproj', True, TArray<string>.Create(cTwo, cProbe), nil);
end;

function TPublicMemberAreaTests.RunFiles: IProjectGroupFiles;
begin
  Result := TProjectGroupFiles.Create(Projects, FIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(FReads);
      if FLocked then
      begin
        raise EInOutError.Create('gesperrt');
      end;
      Result := FTexts.TryGetValue(UpperCase(AFileName), AText);
    end, nil);
end;

function TPublicMemberAreaTests.NewArea: TPublicMemberArea;
begin
  Result := TPublicMemberArea.Create(Projects, FNames);
  Result.Bind(FIndex, RunFiles);
end;

procedure TPublicMemberAreaTests.FileOfApplicationIsNoTest;
var
  mArea: TPublicMemberArea;
begin
  mArea := NewArea;
  try
    Assert.AreEqual(3, Integer(mArea.Files.Count));
    Assert.IsFalse(mArea.Files[1].OnlyTests, 'Zwei steht auch in der Anwendung');
    Assert.IsTrue(mArea.Files[2].OnlyTests, 'Probe steht nur im Testprojekt');
    Assert.AreEqual('AppTests', mArea.Files[2].TestProject);
    Assert.AreEqual(1, Integer(mArea.Forms.Count));
  finally
    mArea.Free;
  end;
end;

procedure TPublicMemberAreaTests.StringsSkipOwnFile;
var
  mArea: TPublicMemberArea;
begin
  mArea := NewArea;
  try
    Assert.IsTrue(mArea.InStrings('melde', cTwo));
    Assert.IsFalse(mArea.InStrings('Melde', cOne));
    Assert.IsFalse(mArea.InStrings('Lauf', cTwo), 'nur Literale');
  finally
    mArea.Free;
  end;
end;

procedure TPublicMemberAreaTests.RegistersSkipsOwnFile;
var
  mArea: TPublicMemberArea;
begin
  mArea := NewArea;
  try
    Assert.IsTrue(mArea.Registers('TEins', cTwo));
    Assert.IsFalse(mArea.Registers('TZwei', cTwo));
    Assert.IsFalse(mArea.Registers('TEins', cOne));
  finally
    mArea.Free;
  end;
end;

procedure TPublicMemberAreaTests.UnknownFileRegistersEverything;
var
  mArea: TPublicMemberArea;
begin
  FIndex := TSymbolIndex.Create;
  Put(cOne, UnitText('Eins', '  Rufe;'));
  Put(cProbe, UnitText('Probe', '  Rufe;'));
  FTexts.Remove(UpperCase(cTwo));
  mArea := NewArea;
  try
    Assert.IsTrue(mArea.Registers('TEins', cOne), 'Zwei ist weder im Index noch lesbar');
    Assert.IsFalse(mArea.Registers('TEins', cTwo), 'die geprüfte Unit selbst zählt nicht');
  finally
    mArea.Free;
  end;
end;

procedure TPublicMemberAreaTests.MissingFormIsUnreadable;
var
  mArea: TPublicMemberArea;
begin
  mArea := NewArea;
  try
    Assert.IsFalse(mArea.FormUnreadable);
  finally
    mArea.Free;
  end;
  FTexts.Remove(UpperCase(cForm));
  mArea := NewArea;
  try
    Assert.IsTrue(mArea.FormUnreadable);
  finally
    mArea.Free;
  end;
end;

procedure TPublicMemberAreaTests.NextRunReadsNothingAgain;
var
  mArea: TPublicMemberArea;
  mReads: Integer;
begin
  mArea := NewArea;
  try
    Assert.IsTrue(mArea.InForms('EinsClick'));
    Assert.IsFalse(mArea.InStrings('Fehlt', cOne));
    Assert.IsFalse(mArea.FormUnreadable);
    mReads := FReads;
    Assert.AreEqual(4, mReads, 'drei Units und ein Formular');
    mArea.Bind(nil, nil);
    mArea.Bind(FIndex, RunFiles);
    Assert.IsTrue(mArea.InForms('EinsClick'));
    Assert.IsFalse(mArea.InStrings('Fehlt', cTwo));
    Assert.IsFalse(mArea.FormUnreadable);
    Assert.AreEqual(mReads, FReads);
  finally
    mArea.Free;
  end;
end;

procedure TPublicMemberAreaTests.FailedFormReadIsRepeated;
var
  mArea: TPublicMemberArea;
begin
  mArea := NewArea;
  try
    FLocked := True;
    Assert.WillRaise(
      procedure
      begin
        mArea.FormUnreadable;
      end, EInOutError);
    FLocked := False;
    FTexts.Remove(UpperCase(cForm));
    Assert.IsTrue(mArea.FormUnreadable);
  finally
    mArea.Free;
  end;
end;

procedure TPublicMemberAreaTests.FailedRegisterSearchIsRepeated;
var
  mArea: TPublicMemberArea;
begin
  // Eins steht nicht im Index: Die Suche liest ihren Text.
  FIndex := TSymbolIndex.Create;
  Put(cTwo, UnitText('Zwei', '  Rufe;'));
  Put(cProbe, UnitText('Probe', '  Rufe;'));
  mArea := NewArea;
  try
    FLocked := True;
    Assert.WillRaise(
      procedure
      begin
        mArea.Registers('TEins', cTwo);
      end, EInOutError);
    FLocked := False;
    Assert.IsTrue(mArea.Registers('TEins', cTwo), 'RegisterClass(TEins) steht in Eins');
  finally
    mArea.Free;
  end;
end;

procedure TPublicMemberAreaTests.KeyNamesProjects;
var
  mProjects: TArray<TGroupProject>;
begin
  mProjects := Projects;
  Assert.AreEqual(TPublicMemberArea.KeyOf(mProjects), TPublicMemberArea.KeyOf(Projects));
  SetLength(mProjects, 1);
  Assert.AreNotEqual(TPublicMemberArea.KeyOf(mProjects), TPublicMemberArea.KeyOf(Projects));
end;

initialization
  TDUnitX.RegisterTestFixture(TPublicMemberAreaTests);

end.
