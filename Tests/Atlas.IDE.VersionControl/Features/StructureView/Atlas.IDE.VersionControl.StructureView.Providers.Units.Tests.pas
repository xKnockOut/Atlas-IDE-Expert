unit Atlas.IDE.VersionControl.StructureView.Providers.Units.Tests;

// Andere Units derselben Änderung (#3954): nur beim Unterschied der Arbeitskopie zum Repository, mit altem und neuem
// Stand, höchstens cMaxUnits.

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.StructureView.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasStructureUnitsTests = class
  private
    FFolder: string;
    FVcs: TObject;
    FHold: IAtlasVersionControl;
    /// <summary>Legt AName mit AText im Testordner an und liefert den Pfad.</summary>
    function Write(const AName, AText: string): string;
    /// <summary>Meldet AName als geändert; AOldPath bei Umbenennungen ('' sonst).</summary>
    procedure AddChange(const AName, AOldPath: string);
    /// <summary>Andere Units zu Kasse.pas mit den Ständen AOldText und ANewText; ABuffer: Text im Editor.</summary>
    function ReadVersions(const AOldText, ANewText, ABuffer: string): TArray<TAtlasStructureUnit>;
    /// <summary>Wie ReadVersions mit der gespeicherten Datei als neuem Stand.</summary>
    function Read(const AOldText: string): TArray<TAtlasStructureUnit>;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsOtherChangedUnitsWithBothTexts;
    [Test]
    procedure NewUnitHasNoOldText;
    [Test]
    procedure RenamedUnitReadsItsOldPath;
    [Test]
    procedure LineBreaksDoNotMatter;
    [Test]
    procedure OlderVersionBelongsToNoChange;
    [Test]
    procedure OlderNewVersionBelongsToNoChange;
    [Test]
    procedure UnsavedTextIsTheWorkingCopy;
    [Test]
    procedure MissingFileBelongsToNoChange;
    [Test]
    procedure SkipsOtherAndDeletedFiles;
    [Test]
    procedure ReadsOnlySoManyUnits;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.VersionControl.StructureView.Providers.Units;

const
  cUnit = 'Kasse.pas';
  cOldText = 'unit Kasse;'#13#10'alt'#13#10'end.';
  cNewText = 'unit Kasse;'#13#10'neu'#13#10'end.';

type
  /// <summary>Versionsverwaltung mit festen Ständen je Datei und festen Änderungen.</summary>
  TFixedVcs = class(TAtlasNullVersionControl, IAtlasVersionControl)
  private
    FTexts: TDictionary<string, string>;
    FChanges: TArray<TAtlasVcsChange>;
  public
    constructor Create;
    destructor Destroy; override;
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
  end;

{ TFixedVcs }

constructor TFixedVcs.Create;
begin
  inherited Create(TAtlasVcsOutcome.NoWorkingCopy);
  FTexts := TDictionary<string, string>.Create;
end;

destructor TFixedVcs.Destroy;
begin
  FTexts.Free;
  inherited;
end;

function TFixedVcs.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := FChanges;
  Result := TAtlasVcsOutcome.Ok;
end;

function TFixedVcs.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
var
  mText: string;
begin
  AContent := nil;
  Result := TAtlasVcsOutcome.Failed;
  if (ARevision = '') and FTexts.TryGetValue(AFileName, mText) then
  begin
    AContent := TEncoding.UTF8.GetBytes(mText);
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

{ TAtlasStructureUnitsTests }

procedure TAtlasStructureUnitsTests.SetUp;
var
  mVcs: TFixedVcs;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasStructureUnits-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
  mVcs := TFixedVcs.Create;
  FVcs := mVcs;
  FHold := mVcs;
  mVcs.FTexts.Add(Write(cUnit, cNewText), cOldText);
  AddChange(cUnit, '');
end;

procedure TAtlasStructureUnitsTests.TearDown;
begin
  FVcs := nil;
  FHold := nil;
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TAtlasStructureUnitsTests.Write(const AName, AText: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
  TFile.WriteAllText(Result, AText, TEncoding.UTF8);
end;

procedure TAtlasStructureUnitsTests.AddChange(const AName, AOldPath: string);
var
  mChange: TAtlasVcsChange;
  mVcs: TFixedVcs;
begin
  mChange := Default(TAtlasVcsChange);
  mChange.Path := TPath.Combine(FFolder, AName);
  mChange.OldPath := AOldPath;
  mVcs := TFixedVcs(FVcs);
  mVcs.FChanges := mVcs.FChanges + [mChange];
end;

function TAtlasStructureUnitsTests.ReadVersions(const AOldText, ANewText,
  ABuffer: string): TArray<TAtlasStructureUnit>;
var
  mVersions: TAtlasStructureVersions;
begin
  mVersions := Default(TAtlasStructureVersions);
  mVersions.Old.Text := AOldText;
  mVersions.New.FileName := TPath.Combine(FFolder, cUnit);
  mVersions.New.Text := ANewText;
  Result := (TAtlasStructureUnits.Create as IAtlasStructureUnits).Read(FHold, mVersions, ABuffer);
end;

function TAtlasStructureUnitsTests.Read(const AOldText: string): TArray<TAtlasStructureUnit>;
begin
  Result := ReadVersions(AOldText, cNewText, '');
end;

procedure TAtlasStructureUnitsTests.ReadsOtherChangedUnitsWithBothTexts;
var
  mFile: string;
  mUnits: TArray<TAtlasStructureUnit>;
begin
  mFile := Write('Kasse.Bon.pas', 'unit Bon; // größer');
  TFixedVcs(FVcs).FTexts.Add(mFile, 'unit Bon;');
  AddChange('Kasse.Bon.pas', '');
  mUnits := Read(cOldText);
  Assert.AreEqual(1, Integer(Length(mUnits)));
  Assert.AreEqual(mFile, mUnits[0].FileName);
  Assert.AreEqual('unit Bon;', mUnits[0].OldText);
  Assert.AreEqual('unit Bon; // größer', mUnits[0].NewText);
end;

procedure TAtlasStructureUnitsTests.NewUnitHasNoOldText;
var
  mUnits: TArray<TAtlasStructureUnit>;
begin
  Write('Neu.pas', 'unit Neu;');
  AddChange('Neu.pas', '');
  mUnits := Read(cOldText);
  Assert.AreEqual(1, Integer(Length(mUnits)));
  Assert.AreEqual('', mUnits[0].OldText);
  Assert.AreEqual('unit Neu;', mUnits[0].NewText);
end;

procedure TAtlasStructureUnitsTests.RenamedUnitReadsItsOldPath;
var
  mUnits: TArray<TAtlasStructureUnit>;
begin
  Write('Neu.pas', 'unit Neu;');
  TFixedVcs(FVcs).FTexts.Add('Alt.pas', 'unit Alt;');
  AddChange('Neu.pas', 'Alt.pas');
  mUnits := Read(cOldText);
  Assert.AreEqual(1, Integer(Length(mUnits)));
  Assert.AreEqual('unit Alt;', mUnits[0].OldText);
end;

procedure TAtlasStructureUnitsTests.LineBreaksDoNotMatter;
begin
  Write('Neu.pas', 'unit Neu;');
  AddChange('Neu.pas', '');
  // Das Repository speichert mit LF, die IDE übergibt CRLF.
  Assert.AreEqual(1, Integer(Length(Read(cOldText.Replace(#13#10, #10)))));
end;

procedure TAtlasStructureUnitsTests.OlderVersionBelongsToNoChange;
begin
  Write('Neu.pas', 'unit Neu;');
  AddChange('Neu.pas', '');
  Assert.AreEqual(0, Integer(Length(Read('unit Kasse; // Sicherung'))));
end;

procedure TAtlasStructureUnitsTests.OlderNewVersionBelongsToNoChange;
begin
  Write('Neu.pas', 'unit Neu;');
  AddChange('Neu.pas', '');
  // HEAD gegen eine alte Sicherung: Was heute in anderen Units steht, gehört nicht zu dieser Änderung.
  Assert.AreEqual(0, Integer(Length(ReadVersions(cOldText, 'unit Kasse; // Sicherung', cNewText))));
end;

procedure TAtlasStructureUnitsTests.UnsavedTextIsTheWorkingCopy;
begin
  Write('Neu.pas', 'unit Neu;');
  AddChange('Neu.pas', '');
  Assert.AreEqual(1, Integer(Length(ReadVersions(cOldText, 'unit Kasse; // offen', 'unit Kasse; // offen'))));
end;

procedure TAtlasStructureUnitsTests.MissingFileBelongsToNoChange;
begin
  Write('Neu.pas', 'unit Neu;');
  AddChange('Neu.pas', '');
  TFile.Delete(TPath.Combine(FFolder, cUnit));
  Assert.AreEqual(0, Integer(Length(Read(cOldText))));
end;

procedure TAtlasStructureUnitsTests.SkipsOtherAndDeletedFiles;
begin
  Write('Liesmich.txt', 'x');
  AddChange('Liesmich.txt', '');
  AddChange('Geloescht.pas', '');
  Assert.AreEqual(0, Integer(Length(Read(cOldText))));
end;

procedure TAtlasStructureUnitsTests.ReadsOnlySoManyUnits;
var
  mIndex: Integer;
begin
  for mIndex := 0 to TAtlasStructureUnits.cMaxUnits do
  begin
    Write(Format('U%d.pas', [mIndex]), 'unit U;');
    AddChange(Format('U%d.pas', [mIndex]), '');
  end;
  Assert.AreEqual(TAtlasStructureUnits.cMaxUnits, Integer(Length(Read(cOldText))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStructureUnitsTests);

end.
