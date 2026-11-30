unit Rules.Builtin.ProjectFiles;

// Prüfungen an den Projektdateien (#90): .dpr bzw. .dpk und die .dproj daneben
// beschreiben dasselbe Projekt doppelt (project-files-out-of-sync, #3125).
// Verglichen werden die Einträge "X in 'X.pas' {frmX}" mit den DCCReference der
// .dproj (für Konfiguration und Plattform der Vorgabe, Bedingungen wie im
// DprojReader), MainSource und bei Packages requires mit den DCCReference auf
// .dcp. Pfade werden normalisiert verglichen. Gemeldet wird an der .dpr/.dpk:
// am Eintrag, sonst am Namen hinter program/library/package mit der Zeile der
// .dproj. Ohne .dproj, ohne ReadFile oder bei ungültigem XML schweigt die Regel.

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cProjectFilesOutOfSyncRuleId = 'project-files-out-of-sync';

type
  TProjectFilesOutOfSyncRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

procedure RegisterProjectFileRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.ProjectFileEdits,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TProjectFilesText = (Title, NotInProject, NotInSource, Missing, FormDiffers, NoForm, MainSource, RequiresMissing,
    DcpMissing, AddReference, AlignForm, AddToSource);

const
  cTexts: array[TProjectFilesText] of TAtlasText = (
    (De: '.dpr bzw. .dpk und .dproj passen nicht zusammen: Einträge, Formulare, MainSource oder requires weichen ' +
      'voneinander ab.';
     En: '.dpr or .dpk and .dproj do not match: entries, forms, MainSource or requires differ.'),
    (De: '"%s" steht in %s, aber nicht als DCCReference in %s.';
     En: '"%s" is listed in %s but has no DCCReference in %s.'),
    (De: '"%s" steht als DCCReference in %s (Zeile %d), aber nicht in %s.';
     En: '"%s" has a DCCReference in %s (line %d) but is not listed in %s.'),
    (De: 'DCCReference "%s" in %s (Zeile %d) verweist auf eine Datei, die es nicht gibt, und fehlt in %s.';
     En: 'DCCReference "%s" in %s (line %d) points to a file that does not exist and is missing in %s.'),
    (De: 'Formular von "%s" weicht ab: %s nennt %s, %s nennt %s.';
     En: 'Form of "%s" differs: %s names %s, %s names %s.'),
    (De: 'keines'; En: 'none'),
    (De: '%s nennt als MainSource "%s", nicht diese Datei.';
     En: '%s names "%s" as MainSource, not this file.'),
    (De: 'Package "%s" steht in requires, aber nicht als DCCReference in %s.';
     En: 'Package "%s" is in requires but has no DCCReference in %s.'),
    (De: 'DCCReference "%s.dcp" in %s (Zeile %d) fehlt in requires.';
     En: 'DCCReference "%s.dcp" in %s (line %d) is missing in requires.'),
    (De: '"%s" in %s eintragen'; En: 'Add "%s" to %s'),
    (De: 'Formular in %s angleichen'; En: 'Align form in %s'),
    (De: '"%s" in %s eintragen'; En: 'Add "%s" to %s'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Ein Vergleich von .dpr/.dpk (Text) mit der .dproj daneben.</summary>
  TProjectFilesCompare = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FSource: TPackageSource;
    FEntries: TArray<TPackageEntry>;
    FProject: TProjectInfo;
    FProjectText: string;
    FProjectFile: string;
    FDirectory: string;
    function SourceName: string;
    function ProjectName: string;
    function EntryFile(const AEntry: TPackageEntry): string;
    function FindUnit(const AEntry: TPackageEntry; out AUnit: TProjectUnit): Boolean;
    function FindEntry(const AUnit: TProjectUnit): Boolean;
    function RelativeToSource(const AFileName: string): string;
    function FormText(const AForm: string): string;
    /// <summary>Korrektur, die die .dproj ändert, nicht die geprüfte Datei.</summary>
    function ProjectFix(const ATitle: string; const AEdit: TTextEdit): TRuleFix;
    function AddReferenceFix(const AEntry: TPackageEntry): TRuleFix;
    procedure CheckEntry(const AEntry: TPackageEntry);
    procedure CheckForm(const AEntry: TPackageEntry; const AUnit: TProjectUnit);
    procedure CheckReference(const AUnit: TProjectUnit);
    procedure CheckMainSource;
    procedure CheckRequires;
    procedure CheckPackageReference(const AReference: TProjectUnit);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport; const ASource: TPackageSource;
      const AProject: TProjectInfo; const AProjectText, AProjectFile: string);
    procedure Run;
  end;

function SamePath(const A, B: string): Boolean;
begin
  Result := SameText(TProjectPaths.Normalize(A), TProjectPaths.Normalize(B));
end;

function ReadNeighbour(const AContext: TRuleContext; const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
  mFormat: TFileFormat;
begin
  AText := '';
  Result := Assigned(AContext.ReadFile) and AContext.ReadFile(AFileName, mBytes);
  if Result then
  begin
    AText := TFileEncoding.Decode(mBytes, mFormat);
  end;
end;

{ TProjectFilesCompare }

constructor TProjectFilesCompare.Create(const AContext: TRuleContext; const AReport: IRuleReport;
  const ASource: TPackageSource; const AProject: TProjectInfo; const AProjectText, AProjectFile: string);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FSource := ASource;
  FEntries := ASource.ProjectEntries;
  FProject := AProject;
  FProjectText := AProjectText;
  FProjectFile := AProjectFile;
  FDirectory := TProjectPaths.DirectoryOf(AContext.FileName);
end;

function TProjectFilesCompare.SourceName: string;
begin
  Result := TProjectPaths.BaseName(FContext.FileName) + TProjectPaths.Extension(FContext.FileName);
end;

function TProjectFilesCompare.ProjectName: string;
begin
  Result := TProjectPaths.BaseName(FProjectFile) + '.dproj';
end;

function TProjectFilesCompare.EntryFile(const AEntry: TPackageEntry): string;
begin
  Result := TProjectPaths.Combine(FDirectory, AEntry.Path);
end;

function TProjectFilesCompare.FindUnit(const AEntry: TPackageEntry; out AUnit: TProjectUnit): Boolean;
var
  mUnit: TProjectUnit;
begin
  for mUnit in FProject.Units do
  begin
    if SamePath(mUnit.FileName, EntryFile(AEntry)) then
    begin
      AUnit := mUnit;
      Exit(True);
    end;
  end;
  AUnit := Default(TProjectUnit);
  Result := False;
end;

function TProjectFilesCompare.FindEntry(const AUnit: TProjectUnit): Boolean;
var
  mEntry: TPackageEntry;
begin
  for mEntry in FEntries do
  begin
    // Ohne Pfad sucht der Compiler die Unit über die Suchpfade; der Name genügt dann.
    if ((mEntry.Path <> '') and SamePath(AUnit.FileName, EntryFile(mEntry))) or
      ((mEntry.Path = '') and SameText(mEntry.Name, AUnit.Name)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TProjectFilesCompare.RelativeToSource(const AFileName: string): string;
var
  mDirectory: string;
begin
  mDirectory := TProjectPaths.Normalize(FDirectory);
  Result := TProjectPaths.Normalize(AFileName);
  if (Length(Result) > Length(mDirectory) + 1) and SameText(Copy(Result, 1, Length(mDirectory)), mDirectory) and
    CharInSet(Result[Length(mDirectory) + 1], ['\', '/']) then
  begin
    Result := Copy(Result, Length(mDirectory) + 2, MaxInt);
  end;
end;

function TProjectFilesCompare.FormText(const AForm: string): string;
begin
  Result := cTexts[TProjectFilesText.NoForm].Text;
  if AForm <> '' then
  begin
    Result := '"' + AForm + '"';
  end;
end;

function TProjectFilesCompare.ProjectFix(const ATitle: string; const AEdit: TTextEdit): TRuleFix;
begin
  Result := TRuleFix.Create(ATitle, [AEdit]);
  Result.FileName := FProjectFile;
end;

function TProjectFilesCompare.AddReferenceFix(const AEntry: TPackageEntry): TRuleFix;
var
  mEdit: TTextEdit;
begin
  Result := Default(TRuleFix);
  if TProjectFileEdits.ReferenceEdit(FProjectText, AEntry.Path, AEntry.Form, AEntry.FormClass, mEdit) then
  begin
    Result := ProjectFix(cTexts[TProjectFilesText.AddReference].Fmt([AEntry.Name, ProjectName]), mEdit);
  end;
end;

procedure TProjectFilesCompare.CheckEntry(const AEntry: TPackageEntry);
var
  mUnit: TProjectUnit;
  mFix: TRuleFix;
begin
  if AEntry.Path = '' then
  begin
    Exit;
  end;
  if FindUnit(AEntry, mUnit) then
  begin
    CheckForm(AEntry, mUnit);
    Exit;
  end;
  mFix := AddReferenceFix(AEntry);
  if mFix.Title = '' then
  begin
    FReport.Add(AEntry.Range, cTexts[TProjectFilesText.NotInProject].Fmt([AEntry.Name, SourceName, ProjectName]));
  end
  else
  begin
    FReport.Add(AEntry.Range, cTexts[TProjectFilesText.NotInProject].Fmt([AEntry.Name, SourceName, ProjectName]),
      [mFix]);
  end;
end;

procedure TProjectFilesCompare.CheckForm(const AEntry: TPackageEntry; const AUnit: TProjectUnit);
var
  mMessage: string;
  mEdit: TTextEdit;
begin
  if SameText(AEntry.Form, AUnit.Form) then
  begin
    Exit;
  end;
  mMessage := cTexts[TProjectFilesText.FormDiffers].Fmt([AEntry.Name, SourceName, FormText(AEntry.Form), ProjectName,
    FormText(AUnit.Form)]);
  // Angleichen nur in Richtung der .dpr, wenn sie ein Formular nennt: Ohne Kommentar ist unklar, welche Seite stimmt.
  if (AEntry.Form <> '') and TProjectFileEdits.ReplaceReferenceEdit(FProjectText, AUnit.Line, AEntry.Path,
    AEntry.Form, AEntry.FormClass, mEdit) then
  begin
    FReport.Add(AEntry.Range, mMessage, [ProjectFix(cTexts[TProjectFilesText.AlignForm].Fmt([ProjectName]), mEdit)]);
  end
  else
  begin
    FReport.Add(AEntry.Range, mMessage);
  end;
end;

procedure TProjectFilesCompare.CheckReference(const AUnit: TProjectUnit);
var
  mEdit: TTextEdit;
  mComment: string;
begin
  if FindEntry(AUnit) then
  begin
    Exit;
  end;
  if Assigned(FContext.FileExists) and not FContext.FileExists(AUnit.FileName) then
  begin
    FReport.Add(FSource.NameRange, cTexts[TProjectFilesText.Missing].Fmt([AUnit.Name, ProjectName, AUnit.Line + 1,
      SourceName]));
    Exit;
  end;
  mComment := '';
  if AUnit.Form <> '' then
  begin
    mComment := '{' + AUnit.Form + '}';
  end;
  if TProjectFileEdits.UsesEntryEdit(FContext.Text, AUnit.Name, RelativeToSource(AUnit.FileName), mComment, mEdit)
  then
  begin
    FReport.Add(FSource.NameRange, cTexts[TProjectFilesText.NotInSource].Fmt([AUnit.Name, ProjectName,
      AUnit.Line + 1, SourceName]), [TRuleFix.Create(cTexts[TProjectFilesText.AddToSource].Fmt([AUnit.Name,
      SourceName]), [mEdit])]);
  end
  else
  begin
    FReport.Add(FSource.NameRange, cTexts[TProjectFilesText.NotInSource].Fmt([AUnit.Name, ProjectName,
      AUnit.Line + 1, SourceName]));
  end;
end;

procedure TProjectFilesCompare.CheckMainSource;
begin
  if (FProject.MainSource <> '') and not SamePath(FProject.MainSource, FContext.FileName) then
  begin
    FReport.Add(FSource.NameRange, cTexts[TProjectFilesText.MainSource].Fmt([ProjectName,
      TProjectPaths.BaseName(FProject.MainSource) + TProjectPaths.Extension(FProject.MainSource)]));
  end;
end;

procedure TProjectFilesCompare.CheckPackageReference(const AReference: TProjectUnit);
begin
  if not FSource.RequiresPackage(AReference.Name) then
  begin
    FReport.Add(FSource.NameRange, cTexts[TProjectFilesText.DcpMissing].Fmt([AReference.Name, ProjectName,
      AReference.Line + 1]));
  end;
end;

procedure TProjectFilesCompare.CheckRequires;
var
  mEntry: TPackageEntry;
  mReference: TProjectUnit;
  mKnown: Boolean;
  mEdit: TTextEdit;
begin
  for mEntry in FSource.Requires do
  begin
    mKnown := False;
    for mReference in FProject.PackageReferences do
    begin
      mKnown := mKnown or SameText(mReference.Name, mEntry.Name);
    end;
    if mKnown then
    begin
      Continue;
    end;
    if TProjectFileEdits.ReferenceEdit(FProjectText, mEntry.Name + '.dcp', '', '', mEdit) then
    begin
      FReport.Add(mEntry.Range, cTexts[TProjectFilesText.RequiresMissing].Fmt([mEntry.Name, ProjectName]),
        [ProjectFix(cTexts[TProjectFilesText.AddReference].Fmt([mEntry.Name, ProjectName]), mEdit)]);
    end
    else
    begin
      FReport.Add(mEntry.Range, cTexts[TProjectFilesText.RequiresMissing].Fmt([mEntry.Name, ProjectName]));
    end;
  end;
  for mReference in FProject.PackageReferences do
  begin
    CheckPackageReference(mReference);
  end;
end;

procedure TProjectFilesCompare.Run;
var
  mEntry: TPackageEntry;
  mUnit: TProjectUnit;
begin
  for mEntry in FEntries do
  begin
    CheckEntry(mEntry);
  end;
  for mUnit in FProject.Units do
  begin
    CheckReference(mUnit);
  end;
  CheckMainSource;
  if FSource.IsPackage then
  begin
    CheckRequires;
  end;
end;

{ TProjectFilesOutOfSyncRule }

function TProjectFilesOutOfSyncRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cProjectFilesOutOfSyncRuleId, TRuleSeverity.Warning,
    cTexts[TProjectFilesText.Title].Text);
end;

procedure TProjectFilesOutOfSyncRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSource: TPackageSource;
  mProjectText, mProjectFile: string;
  mProject: TProjectInfo;
  mCompare: TProjectFilesCompare;
begin
  mSource := TPackageReader.Read(AContext.Text);
  if (not mSource.IsPackage and not mSource.IsProgram) or (AContext.FileName = '') or
    not ReadNeighbour(AContext, TProjectPaths.BaseName(AContext.FileName) + '.dproj', mProjectText) then
  begin
    Exit;
  end;
  mProjectFile := TProjectPaths.Combine(TProjectPaths.DirectoryOf(AContext.FileName),
    TProjectPaths.BaseName(AContext.FileName) + '.dproj');
  try
    mProject := TDprojReader.Read(mProjectFile, mProjectText, Default(TDprojOptions));
  except
    on EProjectError do
    begin
      Exit;
    end;
  end;
  mCompare := TProjectFilesCompare.Create(AContext, AReport, mSource, mProject, mProjectText, mProjectFile);
  try
    mCompare.Run;
  finally
    mCompare.Free;
  end;
end;

procedure RegisterProjectFileRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectFilesOutOfSyncRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.ProjectFiles', cTexts);

end.
