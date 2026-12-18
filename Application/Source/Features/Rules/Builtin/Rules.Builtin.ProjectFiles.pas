/// <summary>Prüfungen an den Projektdateien: .dpr bzw. .dpk und .dproj passen nicht zusammen, ungültige
/// Suchpfade.</summary>
/// <remarks>
/// Prüfungen an den Projektdateien (#90): .dpr bzw. .dpk und die .dproj daneben
/// beschreiben dasselbe Projekt doppelt (project-files-out-of-sync, #3125).
/// Verglichen werden die Einträge "X in 'X.pas' {frmX}" mit den DCCReference der
/// .dproj (für Konfiguration und Plattform der Vorgabe, Bedingungen wie im
/// DprojReader), MainSource und bei Packages requires mit den DCCReference auf
/// .dcp. Pfade werden normalisiert verglichen. Gemeldet wird an der .dpr/.dpk:
/// am Eintrag, sonst am Namen hinter program/library/package mit der Zeile der
/// .dproj. Dazu doppelte und nicht vorhandene Suchpfade der .dproj je
/// Konfiguration und Plattform (search-path-invalid, #3127). Ohne .dproj, ohne
/// ReadFile oder bei ungültigem XML schweigen die Regeln.
/// </remarks>
unit Rules.Builtin.ProjectFiles;

interface

uses
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.PackageReader,
  Rules.Contract,
  Rules.Registry;

const
  cProjectFilesOutOfSyncRuleId = 'project-files-out-of-sync';
  cSearchPathInvalidRuleId = 'search-path-invalid';

type
  TProjectFilesOutOfSyncRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TSearchPathInvalidRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>.dpr bzw. .dpk (Text des Kontexts) und die .dproj daneben lesen, für alle Regeln der Projektdateien;
/// False ohne Programm oder Package, ohne .dproj oder bei ungültigem XML.</summary>
function ReadProjectFiles(const AContext: TRuleContext; out ASource: TPackageSource; out AProjectText,
  AProjectFile: string; out AProject: TProjectInfo): Boolean;

/// <summary>Trägt die Regeln TProjectFilesOutOfSyncRule und TSearchPathInvalidRule in ARegistry ein.</summary>
procedure RegisterProjectFileRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.DprojEditor,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.ProjectFileEdits,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TProjectFilesText = (Title, NotInProject, NotInSource, Missing, FormDiffers, NoForm, MainSource, RequiresMissing,
    DcpMissing, AddReference, AlignForm, AddToSource, PathTitle, PathTwice, PathMissing, RemovePath, FormByComment);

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
    (De: '"%s" in %s eintragen'; En: 'Add "%s" to %s'),
    (De: 'Suchpfad der .dproj doppelt oder nicht vorhanden.'; En: 'Search path of the .dproj duplicated or missing.'),
    (De: 'Suchpfad "%s" steht doppelt in %s (%s).'; En: 'Search path "%s" appears twice in %s (%s).'),
    (De: 'Suchpfad "%s" in %s gibt es nicht (%s).'; En: 'Search path "%s" in %s does not exist (%s).'),
    (De: '"%s" aus %s entfernen'; En: 'Remove "%s" from %s'),
    (De: '%s Den Kommentar in %s korrigiert project-form-comment anhand der Formulardatei, die .dproj mit.';
     En: '%s project-form-comment fixes the comment in %s from the form file, along with the .dproj.'));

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
    /// <summary>Units der .dproj nach Pfad (PathKey), die erste je Pfad; FindUnit ohne Suche über alle Units.
    /// </summary>
    FUnitsByPath: TDictionary<string, TProjectUnit>;
    /// <summary>Pfade (PathKey) der Einträge der .dpr mit Pfad und Namen (groß) der Einträge ohne Pfad.</summary>
    FEntryKeys: TDictionary<string, Boolean>;
    /// <summary>Schlüssel eines Pfads wie SamePath: normalisiert, Groß-/Kleinschreibung egal.</summary>
    class function PathKey(const APath: string): string; static;
    /// <summary>Füllt FUnitsByPath und FEntryKeys: Mit 800 Units kostete die Suche je Eintrag über alle Units
    /// Sekunden (#3957).</summary>
    procedure IndexEntries;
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
    destructor Destroy; override;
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
  FUnitsByPath := TDictionary<string, TProjectUnit>.Create;
  FEntryKeys := TDictionary<string, Boolean>.Create;
  IndexEntries;
end;

destructor TProjectFilesCompare.Destroy;
begin
  FEntryKeys.Free;
  FUnitsByPath.Free;
  inherited Destroy;
end;

class function TProjectFilesCompare.PathKey(const APath: string): string;
begin
  Result := UpperCase(TProjectPaths.Normalize(APath));
end;

procedure TProjectFilesCompare.IndexEntries;
var
  mUnit: TProjectUnit;
  mEntry: TPackageEntry;
begin
  for mUnit in FProject.Units do
  begin
    FUnitsByPath.TryAdd(PathKey(mUnit.FileName), mUnit);
  end;
  for mEntry in FEntries do
  begin
    // Ohne Pfad sucht der Compiler die Unit über die Suchpfade; der Name genügt dann (Präfix trennt beide Arten).
    if mEntry.Path <> '' then
    begin
      FEntryKeys.AddOrSetValue('P|' + PathKey(EntryFile(mEntry)), True);
    end
    else
    begin
      FEntryKeys.AddOrSetValue('N|' + UpperCase(mEntry.Name), True);
    end;
  end;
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
begin
  Result := FUnitsByPath.TryGetValue(PathKey(EntryFile(AEntry)), AUnit);
  if not Result then
  begin
    AUnit := Default(TProjectUnit);
  end;
end;

function TProjectFilesCompare.FindEntry(const AUnit: TProjectUnit): Boolean;
begin
  Result := FEntryKeys.ContainsKey('P|' + PathKey(AUnit.FileName)) or
    FEntryKeys.ContainsKey('N|' + UpperCase(AUnit.Name));
end;

function TProjectFilesCompare.RelativeToSource(const AFileName: string): string;
begin
  Result := TProjectPaths.RelativeTo(FDirectory, AFileName);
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
  Result.FileBaseText := FProjectText;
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
    // Ohne eigene Korrektur auf die Regel verweisen, die den Kommentar aus der Formulardatei kennt (Handtest
    // 08.12.2026: „0 Korrekturen, 1 ohne Korrektur“ ohne Hinweis, wie es weitergeht).
    FReport.Add(AEntry.Range, cTexts[TProjectFilesText.FormByComment].Fmt([mMessage, SourceName]));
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

type
  /// <summary>Ein Befund von search-path-invalid: derselbe Pfad derselben Liste, gesammelt über alle Ziele.</summary>
  TSearchPathFinding = record
    Duplicate: Boolean;
    List: string;
    Path: string;
    Normalized: string;
    Targets: TArray<string>;
  end;

  /// <summary>Ein Lauf von search-path-invalid über alle Konfigurationen und Plattformen der .dproj.</summary>
  TSearchPathCheck = class
  private
    FContext: TRuleContext;
    FProjectText: string;
    FProjectFile: string;
    FDirectory: string;
    FLists: TArray<string>;
    FOutputRoots: TArray<string>;
    FFindings: TList<TSearchPathFinding>;
    function IsBuildOutput(const ANormalized: string): Boolean;
    procedure Note(ADuplicate: Boolean; const AList, APath, ANormalized, ATarget: string);
    procedure CheckList(const AProject: TProjectInfo; const AList, ATarget: string);
    procedure CheckTarget(const AConfig, APlatform: string);
    function Fix(const AFinding: TSearchPathFinding): TRuleFix;
  public
    constructor Create(const AContext: TRuleContext; const AProjectText, AProjectFile: string);
    destructor Destroy; override;
    procedure Run(const AReport: IRuleReport; const ARange: TTextRange);
  end;

/// <summary>AValues, ohne Einträge die Vorgabe der Datei ('').</summary>
function OrDefault(const AValues: TArray<string>): TArray<string>;
begin
  Result := AValues;
  if Result = nil then
  begin
    SetLength(Result, 1);
    Result[0] := '';
  end;
end;

/// <summary>Oberster Ordner, den der Bau für AOutput anlegt: der erste Ordner auf dem Weg dorthin, der
/// den Projektordner ADirectory nicht enthält ("..\Output\Win32\Dcu" gibt den Ordner Output neben dem
/// Projektordner, ".\Win32\Debug" den Ordner Win32 darin); '' ohne Ausgabeordner.</summary>
function OutputRoot(const AOutput, ADirectory: string): string;
var
  mOutput, mCommon: string;
  mParts: TArray<string>;
  mMacro: Integer;
begin
  Result := '';
  mOutput := AOutput;
  // Was nach einem unbekannten Makro kommt, legt der Bau je nach Umgebung an.
  mMacro := Pos('$(', mOutput);
  if mMacro > 0 then
  begin
    mOutput := Copy(mOutput, 1, mMacro - 1);
  end;
  mOutput := TProjectPaths.Normalize(mOutput);
  mCommon := TProjectPaths.Normalize(TProjectPaths.CommonFolder(mOutput, ADirectory));
  if (mCommon = '') or (Length(mOutput) <= Length(mCommon)) then
  begin
    Exit;
  end;
  mParts := Copy(mOutput, Length(mCommon) + 1, MaxInt).Split(['\', '/'], TStringSplitOptions.ExcludeEmpty);
  if mParts <> nil then
  begin
    Result := UpperCase(TProjectPaths.Combine(mCommon, mParts[0]));
  end;
end;

function TargetName(const AConfig, APlatform: string): string;
begin
  Result := AConfig;
  if APlatform <> '' then
  begin
    Result := Result + '/' + APlatform;
  end;
end;

{ TSearchPathCheck }

constructor TSearchPathCheck.Create(const AContext: TRuleContext; const AProjectText, AProjectFile: string);
begin
  inherited Create;
  FContext := AContext;
  FProjectText := AProjectText;
  FProjectFile := AProjectFile;
  FDirectory := TProjectPaths.DirectoryOf(AProjectFile);
  // Ohne Option paths alle vier Pfadlisten.
  FLists := TRuleOptions.Strings(AContext.Options, 'paths', TArray<string>.Create('DCC_UnitSearchPath',
    'DCC_IncludePath', 'DCC_ResourcePath', 'DCC_ObjPath'));
  FFindings := TList<TSearchPathFinding>.Create;
end;

destructor TSearchPathCheck.Destroy;
begin
  FFindings.Free;
  inherited;
end;

procedure TSearchPathCheck.Note(ADuplicate: Boolean; const AList, APath, ANormalized, ATarget: string);
var
  mIndex: Integer;
  mFinding: TSearchPathFinding;
begin
  for mIndex := 0 to FFindings.Count - 1 do
  begin
    mFinding := FFindings[mIndex];
    if (mFinding.Duplicate = ADuplicate) and SameText(mFinding.List, AList) and
      SameText(mFinding.Normalized, ANormalized) then
    begin
      if IndexStr(ATarget, mFinding.Targets) < 0 then
      begin
        mFinding.Targets := mFinding.Targets + [ATarget];
        FFindings[mIndex] := mFinding;
      end;
      Exit;
    end;
  end;
  mFinding.Duplicate := ADuplicate;
  mFinding.List := AList;
  mFinding.Path := APath;
  mFinding.Normalized := ANormalized;
  mFinding.Targets := [ATarget];
  FFindings.Add(mFinding);
end;

procedure TSearchPathCheck.CheckList(const AProject: TProjectInfo; const AList, ATarget: string);
var
  mSeen: TArray<string>;
  mItem, mPath, mNormalized: string;
begin
  mSeen := nil;
  for mItem in TProjectPaths.SplitList(TProjectPaths.PropertyOf(AProject, AList)) do
  begin
    mPath := Trim(mItem);
    // Unaufgelöste Makros ($(BDS) ohne Installation, geerbtes $(DCC_UnitSearchPath)) zählen nicht.
    if (mPath = '') or (Pos('$(', mPath) > 0) then
    begin
      Continue;
    end;
    mNormalized := UpperCase(TProjectPaths.Normalize(TProjectPaths.Combine(FDirectory, mPath)));
    if IndexStr(mNormalized, mSeen) >= 0 then
    begin
      Note(True, AList, mPath, mNormalized, ATarget);
    end
    else
    begin
      mSeen := mSeen + [mNormalized];
      if Assigned(FContext.FolderExists) and not IsBuildOutput(mNormalized) and
        not FContext.FolderExists(TProjectPaths.Combine(FDirectory, mPath)) then
      begin
        Note(False, AList, mPath, mNormalized, ATarget);
      end;
    end;
  end;
end;

function TSearchPathCheck.IsBuildOutput(const ANormalized: string): Boolean;
var
  mRoot: string;
begin
  for mRoot in FOutputRoots do
  begin
    if SameText(ANormalized, mRoot) or ANormalized.StartsWith(mRoot + '\') or
      ANormalized.StartsWith(mRoot + '/') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TSearchPathCheck.CheckTarget(const AConfig, APlatform: string);
const
  // Ordner, die der Bau anlegt: Suchpfade dorthin (etwa DCUs anderer Packages) fehlen vor dem ersten Bau.
  cOutputs: array[0..6] of string = ('DCC_DcuOutput', 'DCC_ExeOutput', 'DCC_BplOutput', 'DCC_DcpOutput',
    'DCC_BpiOutput', 'DCC_HppOutput', 'DCC_ObjOutput');
var
  mOptions: TDprojOptions;
  mProject: TProjectInfo;
  mList, mRoot: string;
begin
  mOptions := Default(TDprojOptions);
  mOptions.Config := AConfig;
  mOptions.Platform := APlatform;
  mProject := TDprojReader.Read(FProjectFile, FProjectText, mOptions);
  FOutputRoots := nil;
  for mList in cOutputs do
  begin
    mRoot := OutputRoot(TProjectPaths.OutputOf(mProject, mList), FDirectory);
    if mRoot <> '' then
    begin
      FOutputRoots := FOutputRoots + [mRoot];
    end;
  end;
  for mList in FLists do
  begin
    CheckList(mProject, mList, TargetName(mProject.Config, mProject.Platform));
  end;
end;

function TSearchPathCheck.Fix(const AFinding: TSearchPathFinding): TRuleFix;
var
  mDirectory, mNormalized: string;
  mEdits: TArray<TTextEdit>;
begin
  Result := Default(TRuleFix);
  mDirectory := FDirectory;
  mNormalized := AFinding.Normalized;
  mEdits := TDprojEditor.ListItemEdits(FProjectText, AFinding.List,
    function(AItem: string): Boolean
    begin
      Result := (Pos('$(', AItem) = 0) and (Trim(AItem) <> '') and
        SameText(TProjectPaths.Normalize(TProjectPaths.Combine(mDirectory, Trim(AItem))), mNormalized);
    end, AFinding.Duplicate);
  if mEdits <> nil then
  begin
    Result := TRuleFix.Create(cTexts[TProjectFilesText.RemovePath].Fmt([AFinding.Path,
      TProjectPaths.BaseName(FProjectFile) + '.dproj']), mEdits);
    Result.FileName := FProjectFile;
  end;
end;

procedure TSearchPathCheck.Run(const AReport: IRuleReport; const ARange: TTextRange);
var
  mBase: TProjectInfo;
  mConfig, mPlatform, mMessage: string;
  mFinding: TSearchPathFinding;
  mFix: TRuleFix;
begin
  mBase := TDprojReader.Read(FProjectFile, FProjectText, Default(TDprojOptions));
  for mConfig in OrDefault(mBase.Configs) do
  begin
    for mPlatform in OrDefault(mBase.Platforms) do
    begin
      CheckTarget(mConfig, mPlatform);
    end;
  end;
  for mFinding in FFindings do
  begin
    if mFinding.Duplicate then
    begin
      mMessage := cTexts[TProjectFilesText.PathTwice].Fmt([mFinding.Path, mFinding.List,
        string.Join(', ', mFinding.Targets)]);
    end
    else
    begin
      mMessage := cTexts[TProjectFilesText.PathMissing].Fmt([mFinding.Path, mFinding.List,
        string.Join(', ', mFinding.Targets)]);
    end;
    mFix := Fix(mFinding);
    if mFix.Title = '' then
    begin
      AReport.Add(ARange, mMessage);
    end
    else
    begin
      AReport.Add(ARange, mMessage, [mFix]);
    end;
  end;
end;

{ TProjectFilesOutOfSyncRule }

function TProjectFilesOutOfSyncRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cProjectFilesOutOfSyncRuleId, TRuleSeverity.Warning,
    cTexts[TProjectFilesText.Title].Text);
end;

/// <summary>.dpr bzw. .dpk (AContext) und die .dproj daneben; False ohne beides oder bei ungültigem XML.</summary>
function ReadProjectFiles(const AContext: TRuleContext; out ASource: TPackageSource; out AProjectText,
  AProjectFile: string; out AProject: TProjectInfo): Boolean;
begin
  AProjectFile := '';
  AProject := Default(TProjectInfo);
  ASource := TPackageReader.Read(AContext.Text);
  Result := (ASource.IsPackage or ASource.IsProgram) and (AContext.FileName <> '') and
    ReadNeighbour(AContext, TProjectPaths.BaseName(AContext.FileName) + '.dproj', AProjectText);
  if not Result then
  begin
    Exit;
  end;
  AProjectFile := TProjectPaths.Combine(TProjectPaths.DirectoryOf(AContext.FileName),
    TProjectPaths.BaseName(AContext.FileName) + '.dproj');
  try
    AProject := TDprojReader.Read(AProjectFile, AProjectText, Default(TDprojOptions));
  except
    on EProjectError do
    begin
      Result := False;
    end;
  end;
end;

procedure TProjectFilesOutOfSyncRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSource: TPackageSource;
  mProjectText, mProjectFile: string;
  mProject: TProjectInfo;
  mCompare: TProjectFilesCompare;
begin
  if not ReadProjectFiles(AContext, mSource, mProjectText, mProjectFile, mProject) then
  begin
    Exit;
  end;
  mCompare := TProjectFilesCompare.Create(AContext, AReport, mSource, mProject, mProjectText, mProjectFile);
  try
    mCompare.Run;
  finally
    mCompare.Free;
  end;
end;

{ TSearchPathInvalidRule }

function TSearchPathInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSearchPathInvalidRuleId, TRuleSeverity.Hint,
    cTexts[TProjectFilesText.PathTitle].Text);
end;

procedure TSearchPathInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSource: TPackageSource;
  mProjectText, mProjectFile: string;
  mProject: TProjectInfo;
  mCheck: TSearchPathCheck;
begin
  if not ReadProjectFiles(AContext, mSource, mProjectText, mProjectFile, mProject) then
  begin
    Exit;
  end;
  mCheck := TSearchPathCheck.Create(AContext, mProjectText, mProjectFile);
  try
    mCheck.Run(AReport, mSource.NameRange);
  finally
    mCheck.Free;
  end;
end;

procedure RegisterProjectFileRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectFilesOutOfSyncRule.Create);
  ARegistry.Register(TSearchPathInvalidRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.ProjectFiles', cTexts);

end.
