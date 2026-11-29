unit Rules.Builtin.ProjectFiles;

// Prüfregeln für Projektdateien (#90, Lesemodell Atlas.Common.Projects.FileModel):
//
// - project-unit-not-listed (#3123): Eine Unit aus dem Projektordner wird vom Programm (bzw. der DLL) über uses
//   erreicht, steht aber weder in der uses-Liste der .dpr noch als DCCReference in der .dproj. Gemeldet in der
//   .dpr am uses-Eintrag, über den die Kette beginnt; die Meldung nennt die Kette (Haupt → Kunden.Daten).
//   Korrektur: Eintrag in .dpr und .dproj. Nur projektweit (nicht Live), nur mit vollständig geladenen
//   Projekten; Packages meldet schon implicit-package-import (W1033).
// - project-files-out-of-sync (#3125): .dpr/.dpk und .dproj daneben weichen ab (Eintrag ohne DCCReference,
//   DCCReference ohne Eintrag oder auf fehlende Datei, verschiedenes Formular, fremde MainSource, requires gegen
//   .dcp). Abweichungen nur der .dproj am Kopf der Projektdatei mit ".dproj Zeile N". Ohne .dproj still.
// - project-source-layout (#3126): Aufbau der .dpr, den die IDE erwartet (Option cases): Projektname gleich
//   Dateiname, {$R *.res}, Application.Initialize vor dem ersten CreateForm (nur VCL/FMX ohne Dienste und
//   DUnitX), Projekteinträge nur in der ersten uses-Klausel. Nur projektweit (nicht Live).
// - search-path-invalid (#3127): Eintrag der Suchpfadlisten der .dproj (Option paths) doppelt in der geerbten Kette
//   einer Konfiguration und Plattform oder Ordner fehlt; geerbter Wert und unbekannte Makros zählen nicht. Am Kopf
//   der Projektdatei mit ".dproj Zeile N"; Korrektur entfernt den Eintrag aus der .dproj.
//
// - project-unit-orphan (#3124): .pas unterhalb des Projektordners, die das Programm nicht erreicht und die weder in
//   .dpr noch .dproj steht (mit scope projectGroup auch kein anderes Projekt der Gruppe). Dateiliste aus dem Uses-Graphen
//   (Units ohne uses kennt er nicht). Am Kopf der .dpr, Standard aus (strict), nur projektweit.
//
// Die Erreichbarkeits-Hülle (TProjectReach) ist für weitere Regeln der Projektdateien gedacht.

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Registry,
  Atlas.Common.Projects.Contract.Group;

type
  /// <summary>Anfang einer Kette: uses-Eintrag der Projektdatei; FileName '' = Datei aus dem Uses-Graphen.
  /// </summary>
  TReachStart = record
    UnitName: string;
    FileName: string;
    class function Create(const AUnitName, AFileName: string): TReachStart; static;
  end;

  /// <summary>Eine über uses erreichte Unit mit ihrer Datei (wie im Uses-Graphen geschrieben) und der kürzesten
  /// Kette ab einem Anfang: Chain[0] ist der Anfang, das letzte Element die Unit selbst.</summary>
  TReachedUnit = record
    UnitName: string;
    FileName: string;
    Chain: TArray<string>;
  end;

  /// <summary>Erreichbarkeit über den Uses-Graphen der Projektgruppe (#3123).</summary>
  TProjectReach = record
    /// <summary>Alle von AStarts aus über uses erreichten Units, die Anfänge selbst zuerst, dann in
    /// Breitensuche; jede Datei einmal. Anfänge ohne bekannte Datei fallen weg. Der Graph wird je Stand einmal
    /// aufgebaut (UsesDerived).</summary>
    class function Closure(const AFiles: IProjectGroupFiles;
      const AStarts: TArray<TReachStart>): TArray<TReachedUnit>; static;
    /// <summary>Liegt AFileName im Ordner AFolder oder darunter? Ohne Beachtung von Groß-/Kleinschreibung und
    /// Trenner / bzw. \.</summary>
    class function InFolder(const AFolder, AFileName: string): Boolean; static;
  end;

  TProjectUnitNotListedRule = class(TInterfacedObject, IRule)
  public const
    cRuleId = 'project-unit-not-listed';
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TProjectFilesOutOfSyncRule = class(TInterfacedObject, IRule)
  public const
    cRuleId = 'project-files-out-of-sync';
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TProjectSourceLayoutRule = class(TInterfacedObject, IRule)
  public const
    cRuleId = 'project-source-layout';
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  /// <summary>project-unit-orphan (#3124): .pas im Projektordner, die niemand erreicht und nirgends eingetragen ist.
  /// </summary>
  TProjectUnitOrphanRule = class(TInterfacedObject, IRule)
  public const
    cRuleId = 'project-unit-orphan';
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  /// <summary>search-path-invalid (#3127): doppelter oder nicht vorhandener Ordner in den Suchpfadlisten der .dproj.
  /// </summary>
  TSearchPathInvalidRule = class(TInterfacedObject, IRule)
  public const
    cRuleId = 'search-path-invalid';
  public
    /// <summary>Gibt es den Ordner? Vorgabe System.SysUtils.DirectoryExists; im Test ersetzbar.</summary>
    DirectoryExists: TFunc<string, Boolean>;
    constructor Create;
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regeln der Projektdateien in ARegistry an.</summary>
procedure RegisterProjectFileRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.StrUtils,
  System.Character,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.FileModel,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.ProjectEdits,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  TProjectFilesText = (Title, NotListed, AddFix, SyncTitle, NoReference, NotInSource, FileMissing, FormDiffers,
    MainSourceDiffers, RequiresMissing, DcpNotRequired, AddReferenceFix, AddEntryFix, FormFix, NoForm,
    LayoutTitle, NameDiffers, NameFix, ResourceMissing, ResourceFix, InitializeMissing, InitializeLate,
    InitializeFix, SecondUses, PathTitle, PathDuplicate, PathMissing, PathFix, OrphanTitle, Orphan);

const
  cTexts: array[TProjectFilesText] of TAtlasText = (
    (De: 'Erreichte Unit aus dem Projektordner fehlt in .dpr und .dproj';
     En: 'Reached unit from the project folder is missing in .dpr and .dproj'),
    (De: 'Unit %s (%s) steht nicht in der Projektdatei';
     En: 'Unit %s (%s) is not listed in the project file'),
    (De: '%s in .dpr und .dproj eintragen'; En: 'Add %s to .dpr and .dproj'),
    (De: '.dpr bzw. .dpk und .dproj passen nicht zusammen'; En: '.dpr or .dpk and .dproj are out of sync'),
    (De: 'Unit %s (%s) fehlt als DCCReference in der .dproj'; En: 'Unit %s (%s) has no DCCReference in the .dproj'),
    (De: '.dproj Zeile %d: DCCReference %s fehlt in der %s'; En: '.dproj line %d: DCCReference %s is missing in the %s'),
    (De: '.dproj Zeile %d: DCCReference %s nennt eine Datei, die es nicht gibt';
     En: '.dproj line %d: DCCReference %s names a file that does not exist'),
    (De: 'Formular von %s: %s in der Projektdatei, %s in der .dproj';
     En: 'Form of %s: %s in the project file, %s in the .dproj'),
    (De: '.dproj Zeile %d: MainSource nennt %s statt %s'; En: '.dproj line %d: MainSource names %s instead of %s'),
    (De: 'Package %s aus requires fehlt als DCCReference in der .dproj';
     En: 'Package %s from requires has no DCCReference in the .dproj'),
    (De: '.dproj Zeile %d: DCCReference %s fehlt in requires'; En: '.dproj line %d: DCCReference %s is missing in requires'),
    (De: 'DCCReference für %s in der .dproj ergänzen'; En: 'Add DCCReference for %s to the .dproj'),
    (De: '%s in die %s eintragen'; En: 'Add %s to the %s'),
    (De: 'Formular von %s in der .dproj angleichen'; En: 'Align the form of %s in the .dproj'),
    (De: '–'; En: '–'),
    (De: 'Projektquelle weicht vom Aufbau ab, den die IDE erwartet';
     En: 'Project source deviates from the layout the IDE expects'),
    (De: 'Projektname %s weicht vom Dateinamen %s ab'; En: 'Project name %s differs from the file name %s'),
    (De: 'Projektname in %s ändern'; En: 'Rename the project to %s'),
    (De: '{$R *.res} fehlt: keine Versionsinfo und kein Symbol'; En: '{$R *.res} is missing: no version info and no icon'),
    (De: '{$R *.res} ergänzen'; En: 'Add {$R *.res}'),
    (De: 'Application.Initialize fehlt'; En: 'Application.Initialize is missing'),
    (De: 'Application.Initialize steht nach dem ersten Application.CreateForm';
     En: 'Application.Initialize comes after the first Application.CreateForm'),
    (De: 'Application.Initialize vor das erste CreateForm setzen';
     En: 'Place Application.Initialize before the first CreateForm'),
    (De: 'Projekteintrag %s steht in einer zweiten uses-Klausel; die IDE pflegt nur die erste';
     En: 'Project entry %s is in a second uses clause; the IDE maintains only the first'),
    (De: 'Doppelter oder nicht vorhandener Suchpfad in der .dproj'; En: 'Duplicate or missing search path in the .dproj'),
    (De: '.dproj Zeile %d: %s nennt %s doppelt (wie Zeile %d; %s)';
     En: '.dproj line %d: %s names %s twice (as line %d; %s)'),
    (De: '.dproj Zeile %d: %s nennt %s, den Ordner %s gibt es nicht (%s)';
     En: '.dproj line %d: %s names %s, the folder %s does not exist (%s)'),
    (De: 'Eintrag %s aus der .dproj entfernen'; En: 'Remove entry %s from the .dproj'),
    (De: 'Unit im Projektordner, die niemand verwendet und nirgends eingetragen ist';
     En: 'Unit in the project folder that nobody uses and that is not listed anywhere'),
    (De: '%s im Projektordner wird nicht verwendet und steht nicht im Projekt';
     En: '%s in the project folder is not used and is not listed in the project'));

{$SCOPEDENUMS OFF}

const
  cGraphKey = 'project-reach-graph';

type
  /// <summary>Uses-Graph nach Dateien: Kanten je Quelldatei und Datei je Unit-Name.</summary>
  IReachGraph = interface
    ['{6D2B8E41-3C7A-4F95-B0E2-9A1C5D7F3E86}']
    function TryEdges(const AFileKey: string; out AEdges: TArray<TGroupUsesEdge>): Boolean;
    function TryFileOf(const AUnitName: string; out AFileName: string): Boolean;
    /// <summary>Alle Dateien des Graphen (Quelle oder Ziel einer Kante), je Datei einmal.</summary>
    function Files: TArray<string>;
  end;

  TReachGraph = class(TInterfacedObject, IReachGraph)
  private
    FEdges: TDictionary<string, TArray<TGroupUsesEdge>>;
    FFiles: TDictionary<string, string>;
    FAll: TArray<string>;
  public
    constructor Create(const AEdges: TArray<TGroupUsesEdge>);
    destructor Destroy; override;
    function TryEdges(const AFileKey: string; out AEdges: TArray<TGroupUsesEdge>): Boolean;
    function TryFileOf(const AUnitName: string; out AFileName: string): Boolean;
    function Files: TArray<string>;
  end;

/// <summary>Schlüssel einer Datei: vollständig, mit \ und klein.</summary>
function FileKey(const AFileName: string): string;
begin
  Result := LowerCase(ExpandFileName(StringReplace(AFileName, '/', '\', [rfReplaceAll])));
end;

{ TReachGraph }

/// <summary>Hängt AFileName an AList an, wenn die Datei noch nicht darin steht.</summary>
procedure AddFile(const ASeen: TDictionary<string, Boolean>; const AFileName: string; var AList: TArray<string>);
begin
  if (AFileName = '') or ASeen.ContainsKey(FileKey(AFileName)) then
  begin
    Exit;
  end;
  ASeen.Add(FileKey(AFileName), True);
  SetLength(AList, Length(AList) + 1);
  AList[High(AList)] := AFileName;
end;

constructor TReachGraph.Create(const AEdges: TArray<TGroupUsesEdge>);
var
  mAll: TDictionary<string, Boolean>;
  mEdge: TGroupUsesEdge;
  mKey: string;
  mList: TArray<TGroupUsesEdge>;
begin
  inherited Create;
  FEdges := TDictionary<string, TArray<TGroupUsesEdge>>.Create;
  FFiles := TDictionary<string, string>.Create;
  mAll := TDictionary<string, Boolean>.Create;
  try
    for mEdge in AEdges do
    begin
      AddFile(mAll, mEdge.SourceFileName, FAll);
      AddFile(mAll, mEdge.TargetFileName, FAll);
    end;
  finally
    mAll.Free;
  end;
  for mEdge in AEdges do
  begin
    mKey := FileKey(mEdge.SourceFileName);
    mList := nil;
    if FEdges.ContainsKey(mKey) then
    begin
      mList := FEdges[mKey];
    end;
    SetLength(mList, Length(mList) + 1);
    mList[High(mList)] := mEdge;
    FEdges.AddOrSetValue(mKey, mList);
    FFiles.AddOrSetValue(LowerCase(mEdge.SourceUnit), mEdge.SourceFileName);
    if not FFiles.ContainsKey(LowerCase(mEdge.TargetUnit)) then
    begin
      FFiles.Add(LowerCase(mEdge.TargetUnit), mEdge.TargetFileName);
    end;
  end;
end;

destructor TReachGraph.Destroy;
begin
  FEdges.Free;
  FFiles.Free;
  inherited;
end;

function TReachGraph.TryEdges(const AFileKey: string; out AEdges: TArray<TGroupUsesEdge>): Boolean;
begin
  AEdges := nil;
  Result := FEdges.ContainsKey(AFileKey);
  if Result then
  begin
    AEdges := FEdges[AFileKey];
  end;
end;

function TReachGraph.TryFileOf(const AUnitName: string; out AFileName: string): Boolean;
begin
  AFileName := '';
  Result := FFiles.ContainsKey(LowerCase(AUnitName));
  if Result then
  begin
    AFileName := FFiles[LowerCase(AUnitName)];
  end;
end;

function TReachGraph.Files: TArray<string>;
begin
  Result := Copy(FAll);
end;

function BuildGraph(const AEdges: TArray<TGroupUsesEdge>): IInterface;
begin
  Result := TReachGraph.Create(AEdges) as IReachGraph;
end;

{ TReachStart }

class function TReachStart.Create(const AUnitName, AFileName: string): TReachStart;
begin
  Result.UnitName := AUnitName;
  Result.FileName := AFileName;
end;

{ TProjectReach }

class function TProjectReach.InFolder(const AFolder, AFileName: string): Boolean;
var
  mFolder: string;
begin
  mFolder := IncludeTrailingPathDelimiter(FileKey(AFolder));
  Result := (AFolder <> '') and SameText(Copy(FileKey(AFileName), 1, Length(mFolder)), mFolder);
end;

/// <summary>Fügt die Unit hinzu, wenn ihre Datei noch nicht erreicht ist.</summary>
procedure AddReached(const AUnitName, AFileName: string; const AChain: TArray<string>;
  const ASeen: TDictionary<string, Boolean>; var AReached: TArray<TReachedUnit>);
var
  mKey: string;
begin
  mKey := FileKey(AFileName);
  if ASeen.ContainsKey(mKey) then
  begin
    Exit;
  end;
  ASeen.Add(mKey, True);
  SetLength(AReached, Length(AReached) + 1);
  AReached[High(AReached)].UnitName := AUnitName;
  AReached[High(AReached)].FileName := AFileName;
  AReached[High(AReached)].Chain := Copy(AChain);
end;

class function TProjectReach.Closure(const AFiles: IProjectGroupFiles;
  const AStarts: TArray<TReachStart>): TArray<TReachedUnit>;
var
  mGraph: IReachGraph;
  mSeen: TDictionary<string, Boolean>;
  mStart: TReachStart;
  mFile: string;
  mNext: Integer;
  mEdges: TArray<TGroupUsesEdge>;
  mEdge: TGroupUsesEdge;
begin
  Result := nil;
  if (AFiles = nil) or
    not Supports(AFiles.UsesDerived(cGraphKey, BuildGraph), IReachGraph, mGraph) then
  begin
    Exit;
  end;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mStart in AStarts do
    begin
      mFile := mStart.FileName;
      if (mFile <> '') or mGraph.TryFileOf(mStart.UnitName, mFile) then
      begin
        AddReached(mStart.UnitName, mFile, TArray<string>.Create(mStart.UnitName), mSeen, Result);
      end;
    end;
    mNext := 0;
    while mNext <= High(Result) do
    begin
      if mGraph.TryEdges(FileKey(Result[mNext].FileName), mEdges) then
      begin
        for mEdge in mEdges do
        begin
          AddReached(mEdge.TargetUnit, mEdge.TargetFileName, Result[mNext].Chain + [mEdge.TargetUnit], mSeen,
            Result);
        end;
      end;
      Inc(mNext);
    end;
  finally
    mSeen.Free;
  end;
end;

{ TProjectUnitNotListedRule }

function TProjectUnitNotListedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cRuleId, TRuleSeverity.Warning, cTexts[TProjectFilesText.Title].Text);
end;

/// <summary>Programm oder DLL: erstes Wort program bzw. library.</summary>
function IsProgramOrLibrary(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in ATokens do
  begin
    if mToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword] then
    begin
      Exit(SameText(mToken.Text, 'program') or SameText(mToken.Text, 'library'));
    end;
  end;
  Result := False;
end;

function ListedInSource(const AEntries: TArray<TProjectEntry>; const AUnit: TReachedUnit): Boolean;
var
  mEntry: TProjectEntry;
begin
  for mEntry in AEntries do
  begin
    if SameText(mEntry.UnitName, AUnit.UnitName) or
      ((mEntry.FileName <> '') and TProjectFileModel.SameFile(mEntry.FileName, AUnit.FileName)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function ListedInDproj(const AReferences: TArray<TDprojReference>; const AUnit: TReachedUnit): Boolean;
var
  mReference: TDprojReference;
begin
  for mReference in AReferences do
  begin
    if TProjectFileModel.SameFile(mReference.FileName, AUnit.FileName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Anfänge der Ketten: aktive uses-Einträge der .dpr mit Datei aus dem in-Pfad.</summary>
function StartsOf(const AReferences: TArray<TUsesReference>;
  const AEntries: TArray<TProjectEntry>): TArray<TReachStart>;
var
  mReference: TUsesReference;
  mEntry: TProjectEntry;
  mFile: string;
begin
  Result := nil;
  for mReference in AReferences do
  begin
    mFile := '';
    for mEntry in AEntries do
    begin
      if SameText(mEntry.UnitName, mReference.Name) then
      begin
        mFile := mEntry.FileName;
        Break;
      end;
    end;
    Result := Result + [TReachStart.Create(mReference.Name, mFile)];
  end;
end;

/// <summary>Bereich des uses-Eintrags von AName; sonst der Kopf der Datei.</summary>
function RangeOf(const AReferences: TArray<TUsesReference>; const ATokens: TArray<TPascalToken>;
  const AName: string): TTextRange;
var
  mReference: TUsesReference;
begin
  for mReference in AReferences do
  begin
    if SameText(mReference.Name, AName) then
    begin
      Exit(mReference.Range);
    end;
  end;
  Result := TTextRange.Create(0, 0, 0, 0);
  if ATokens <> nil then
  begin
    Result := TTextRange.Create(ATokens[0].StartPos, ATokens[0].EndPos);
  end;
end;

/// <summary>Korrektur: Eintrag in .dpr (geprüfte Datei) und .dproj (OtherFiles), soweit möglich.</summary>
function AddFixes(const AContext: TRuleContext; const AUnit: TReachedUnit; const ADprojFile,
  ADprojText: string): TArray<TRuleFix>;
var
  mRelative: string;
  mEdit: TTextEdit;
  mFix: TRuleFix;
  mOther: TRuleFileEdits;
begin
  Result := nil;
  mRelative := ExtractRelativePath(IncludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(AContext.FileName))),
    ExpandFileName(StringReplace(AUnit.FileName, '/', '\', [rfReplaceAll])));
  if not TProjectEdits.UnitProgramEdit(AContext.Text, AUnit.UnitName, mRelative, mEdit) then
  begin
    Exit;
  end;
  mFix := TRuleFix.Create(cTexts[TProjectFilesText.AddFix].Fmt([AUnit.UnitName]), TArray<TTextEdit>.Create(mEdit));
  if (ADprojText <> '') and TProjectEdits.ReferenceEdit(ADprojText, mRelative, nil, mEdit) then
  begin
    mOther := Default(TRuleFileEdits);
    mOther.FileName := ADprojFile;
    mOther.Edits := TArray<TTextEdit>.Create(mEdit);
    mFix.OtherFiles := TArray<TRuleFileEdits>.Create(mOther);
  end;
  Result := TArray<TRuleFix>.Create(mFix);
end;

procedure TProjectUnitNotListedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mReason, mDprojFile, mDprojText, mMain, mFolder: string;
  mTokens: TArray<TPascalToken>;
  mReferences: TArray<TUsesReference>;
  mEntries: TArray<TProjectEntry>;
  mDproj: TArray<TDprojReference>;
  mUnit: TReachedUnit;
begin
  if AContext.Live or (AContext.Tree = nil) or (AContext.ProjectFiles = nil) or (AContext.FileName = '') or
    not SameText(ExtractFileExt(AContext.FileName), '.dpr') or not AContext.ProjectFiles.Complete(mReason) then
  begin
    Exit;
  end;
  mTokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if not IsProgramOrLibrary(mTokens) then
  begin
    Exit;
  end;
  mReferences := TPascalUses.References(mTokens);
  mEntries := TProjectFileModel.ReadSource(AContext.FileName, AContext.Text);
  mDproj := nil;
  mDprojFile := ChangeFileExt(AContext.FileName, '.dproj');
  if not AContext.ProjectFiles.ReadText(mDprojFile, mDprojText) or
    not TProjectFileModel.ReadDproj(mDprojFile, mDprojText, Default(TDprojOptions), mMain, mDproj) then
  begin
    mDprojText := '';
    mDproj := nil;
  end;
  mFolder := ExtractFilePath(ExpandFileName(AContext.FileName));
  for mUnit in TProjectReach.Closure(AContext.ProjectFiles, StartsOf(mReferences, mEntries)) do
  begin
    if (Length(mUnit.Chain) < 2) or not TProjectReach.InFolder(mFolder, mUnit.FileName) or
      ListedInSource(mEntries, mUnit) or ListedInDproj(mDproj, mUnit) then
    begin
      Continue;
    end;
    AReport.Add(RangeOf(mReferences, mTokens, mUnit.Chain[0]),
      cTexts[TProjectFilesText.NotListed].Fmt([mUnit.UnitName, string.Join(' → ', mUnit.Chain)]),
      AddFixes(AContext, mUnit, mDprojFile, mDprojText));
  end;
end;

{ TProjectFilesOutOfSyncRule }

function TProjectFilesOutOfSyncRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cRuleId, TRuleSeverity.Warning, cTexts[TProjectFilesText.SyncTitle].Text);
end;

/// <summary>Bereich des Unit-Namens eines Eintrags (Zeile und Spalte ab 1).</summary>
function EntryRange(const AEntry: TProjectEntry): TTextRange;
begin
  Result := TTextRange.Create(AEntry.Line - 1, AEntry.Column - 1, AEntry.Line - 1,
    AEntry.Column - 1 + Length(AEntry.UnitName));
end;

/// <summary>Bereich des Worts requires; sonst der Kopf der Datei.</summary>
function RequiresRange(const ATokens: TArray<TPascalToken>): TTextRange;
var
  mToken: TPascalToken;
begin
  for mToken in ATokens do
  begin
    if (mToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
      SameText(mToken.Text, 'requires') then
    begin
      Exit(TTextRange.Create(mToken.StartPos, mToken.EndPos));
    end;
  end;
  Result := RangeOf(nil, ATokens, '');
end;

/// <summary>Zeile (ab 1) des ersten Vorkommens von ANeedle; 0 ohne.</summary>
function LineOfText(const AText, ANeedle: string): Integer;
var
  mPos, mIndex: Integer;
begin
  mPos := Pos(ANeedle, AText);
  if mPos = 0 then
  begin
    Exit(0);
  end;
  Result := 1;
  for mIndex := 1 to mPos - 1 do
  begin
    if AText[mIndex] = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Name ohne Pfad und Endung, Trenner / oder \.</summary>
function BareName(const AInclude: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(StringReplace(AInclude, '/', '\', [rfReplaceAll])), '');
end;

function FindReference(const AReferences: TArray<TDprojReference>; const AFileName: string;
  out AReference: TDprojReference): Boolean;
var
  mReference: TDprojReference;
begin
  AReference := Default(TDprojReference);
  for mReference in AReferences do
  begin
    if TProjectFileModel.SameFile(mReference.FileName, AFileName) then
    begin
      AReference := mReference;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Steht die DCCReference in der .dpr/.dpk (alle Zweige; ohne in-Pfad über den Namen)?</summary>
function InSource(const AEntries: TArray<TProjectEntry>; const AReference: TDprojReference): Boolean;
var
  mEntry: TProjectEntry;
begin
  for mEntry in AEntries do
  begin
    if ((mEntry.FileName <> '') and TProjectFileModel.SameFile(mEntry.FileName, AReference.FileName)) or
      ((mEntry.FileName = '') and SameText(mEntry.UnitName, BareName(AReference.Include))) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function Shown(const AFormName: string): string;
begin
  Result := AFormName;
  if Result = '' then
  begin
    Result := cTexts[TProjectFilesText.NoForm].Text;
  end;
end;

function DprojFix(const ATitle, ADprojFile: string; const AEdit: TTextEdit): TArray<TRuleFix>;
var
  mFix: TRuleFix;
begin
  mFix := TRuleFix.Create(ATitle, TArray<TTextEdit>.Create(AEdit));
  mFix.FileName := ADprojFile;
  Result := TArray<TRuleFix>.Create(mFix);
end;

/// <summary>Edit, der das Formular der DCCReference ab Zeile AReference.Line auf AFormName setzt ('' = Form-Zeile
/// entfernen); False, wenn es nichts zu ändern gibt.</summary>
function FormEdit(const ALines: TArray<string>; const ALineBreak: string; const AReference: TDprojReference;
  const AFormName: string; out AEdit: TTextEdit): Boolean;
var
  mStart, mLine, mPos, mStop: Integer;
  mIndent: string;
begin
  AEdit := Default(TTextEdit);
  mStart := AReference.Line - 1;
  if (mStart < 0) or (mStart > High(ALines)) then
  begin
    Exit(False);
  end;
  mIndent := Copy(ALines[mStart], 1, Pos('<', ALines[mStart]) - 1);
  if EndsText('/>', TrimRight(ALines[mStart])) then
  begin
    if AFormName = '' then
    begin
      Exit(False);
    end;
    mPos := Length(TrimRight(ALines[mStart])) - 2;
    AEdit := TTextEdit.Create(TTextRange.Create(mStart, mPos, mStart, mPos + 2), '>' + ALineBreak + mIndent +
      '    <Form>' + AFormName + '</Form>' + ALineBreak + mIndent + '</DCCReference>');
    Exit(True);
  end;
  for mLine := mStart + 1 to High(ALines) do
  begin
    if Pos('</DCCReference>', ALines[mLine]) > 0 then
    begin
      Break;
    end;
    mPos := Pos('<Form>', ALines[mLine]);
    mStop := Pos('</Form>', ALines[mLine]);
    if (mPos > 0) and (mStop > mPos) then
    begin
      if AFormName = '' then
      begin
        AEdit := TTextEdit.Create(TTextRange.Create(mLine - 1, Length(ALines[mLine - 1]), mLine,
          Length(ALines[mLine])), '');
      end
      else
      begin
        AEdit := TTextEdit.Create(TTextRange.Create(mLine, mPos + 5, mLine, mStop - 1), AFormName);
      end;
      Exit(True);
    end;
  end;
  if AFormName = '' then
  begin
    Exit(False);
  end;
  AEdit := TTextEdit.Create(TTextRange.Create(mStart, Length(ALines[mStart]), mStart, Length(ALines[mStart])),
    ALineBreak + mIndent + '    <Form>' + AFormName + '</Form>');
  Result := True;
end;

procedure TProjectFilesOutOfSyncRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mExt, mDprojFile, mDprojText, mMain, mLineBreak, mName: string;
  mTokens: TArray<TPascalToken>;
  mEntries: TArray<TProjectEntry>;
  mDproj: TArray<TDprojReference>;
  mLines, mRequires, mChildren: TArray<string>;
  mEntry: TProjectEntry;
  mReference, mPair: TDprojReference;
  mEdit: TTextEdit;
  mFixes: TArray<TRuleFix>;
  mFound: Boolean;
begin
  if AContext.Live or (AContext.Tree = nil) or (AContext.ProjectFiles = nil) or (AContext.FileName = '') then
  begin
    Exit;
  end;
  mExt := LowerCase(ExtractFileExt(AContext.FileName));
  if (mExt <> '.dpr') and (mExt <> '.dpk') then
  begin
    Exit;
  end;
  mTokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if (mExt = '.dpr') and not IsProgramOrLibrary(mTokens) then
  begin
    Exit;
  end;
  mDprojFile := ChangeFileExt(AContext.FileName, '.dproj');
  if not AContext.ProjectFiles.ReadText(mDprojFile, mDprojText) or
    not TProjectFileModel.ReadDproj(mDprojFile, mDprojText, Default(TDprojOptions), mMain, mDproj) then
  begin
    Exit;
  end;
  mLineBreak := TTextLines.LineBreakOf(mDprojText);
  mLines := mDprojText.Split([mLineBreak]);
  mEntries := TProjectFileModel.ReadSource(AContext.FileName, AContext.Text);
  // Fall 5: MainSource nennt eine andere Datei.
  if (mMain <> '') and not TProjectFileModel.SameFile(mMain, AContext.FileName) then
  begin
    AReport.Add(RangeOf(nil, mTokens, ''), cTexts[TProjectFilesText.MainSourceDiffers].Fmt(
      [LineOfText(mDprojText, '<MainSource>'), ExtractFileName(mMain), ExtractFileName(AContext.FileName)]));
  end;
  // Fälle 1 und 4: Einträge mit in-Pfad gegen die DCCReference-Einträge.
  for mEntry in mEntries do
  begin
    if (mEntry.FileName = '') or mEntry.InConditional then
    begin
      Continue;
    end;
    if not FindReference(mDproj, mEntry.FileName, mPair) then
    begin
      mChildren := nil;
      if mEntry.FormName <> '' then
      begin
        mChildren := TArray<string>.Create('<Form>' + mEntry.FormName + '</Form>');
      end;
      mFixes := nil;
      if TProjectEdits.ReferenceEdit(mDprojText, mEntry.InPath, mChildren, mEdit) then
      begin
        mFixes := DprojFix(cTexts[TProjectFilesText.AddReferenceFix].Fmt([mEntry.UnitName]), mDprojFile, mEdit);
      end;
      AReport.Add(EntryRange(mEntry), cTexts[TProjectFilesText.NoReference].Fmt([mEntry.UnitName, mEntry.InPath]),
        mFixes);
    end
    else if not SameText(mEntry.FormName, mPair.FormName) then
    begin
      mFixes := nil;
      if FormEdit(mLines, mLineBreak, mPair, mEntry.FormName, mEdit) then
      begin
        mFixes := DprojFix(cTexts[TProjectFilesText.FormFix].Fmt([mEntry.UnitName]), mDprojFile, mEdit);
      end;
      AReport.Add(EntryRange(mEntry), cTexts[TProjectFilesText.FormDiffers].Fmt([mEntry.UnitName,
        Shown(mEntry.FormName), Shown(mPair.FormName)]), mFixes);
    end;
  end;
  // Fälle 2 und 3: DCCReference auf eine .pas ohne Eintrag; fehlt die Datei, nur Fall 3.
  for mReference in mDproj do
  begin
    if not SameText(ExtractFileExt(mReference.FileName), '.pas') or InSource(mEntries, mReference) then
    begin
      Continue;
    end;
    if Assigned(AContext.FileExists) and not AContext.FileExists(mReference.FileName) then
    begin
      AReport.Add(RangeOf(nil, mTokens, ''), cTexts[TProjectFilesText.FileMissing].Fmt([mReference.Line,
        mReference.Include]));
      Continue;
    end;
    mFixes := nil;
    // Ohne FileExists ist offen, ob es die Datei gibt: kein Eintrag, der einen toten uses-Eintrag schreiben könnte.
    if Assigned(AContext.FileExists) and TProjectEdits.UnitProgramEdit(AContext.Text, BareName(mReference.Include), mReference.Include, mEdit) then
    begin
      mFixes := TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TProjectFilesText.AddEntryFix].Fmt(
        [BareName(mReference.Include), mExt]), TArray<TTextEdit>.Create(mEdit)));
    end;
    AReport.Add(RangeOf(nil, mTokens, ''), cTexts[TProjectFilesText.NotInSource].Fmt([mReference.Line,
      mReference.Include, mExt]), mFixes);
  end;
  // Fall 6: requires der .dpk gegen DCCReference auf .dcp.
  if mExt <> '.dpk' then
  begin
    Exit;
  end;
  mRequires := TProjectFileModel.ReadRequires(AContext.Text);
  for mName in mRequires do
  begin
    mFound := False;
    for mReference in mDproj do
    begin
      if SameText(ExtractFileExt(mReference.Include), '.dcp') and SameText(BareName(mReference.Include), mName) then
      begin
        mFound := True;
        Break;
      end;
    end;
    if not mFound then
    begin
      AReport.Add(RequiresRange(mTokens), cTexts[TProjectFilesText.RequiresMissing].Fmt([mName]));
    end;
  end;
  for mReference in mDproj do
  begin
    if SameText(ExtractFileExt(mReference.Include), '.dcp') and
      (IndexText(BareName(mReference.Include), mRequires) < 0) then
    begin
      AReport.Add(RangeOf(nil, mTokens, ''), cTexts[TProjectFilesText.DcpNotRequired].Fmt([mReference.Line,
        mReference.Include]));
    end;
  end;
end;

{ TProjectSourceLayoutRule }

function TProjectSourceLayoutRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cRuleId, TRuleSeverity.Hint, cTexts[TProjectFilesText.LayoutTitle].Text);
end;

function IsWord(const AToken: TPascalToken; const AWord: string): Boolean;
begin
  Result := (AToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
    SameText(AToken.Text, AWord);
end;

/// <summary>Ist ATokens[AIndex] der Anfang von Application.AName?</summary>
function IsApplicationCall(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AName: string): Boolean;
begin
  Result := (AIndex + 2 <= High(ATokens)) and IsWord(ATokens[AIndex], 'Application') and
    ATokens[AIndex + 1].IsSymbol('.') and IsWord(ATokens[AIndex + 2], AName);
end;

/// <summary>Index des begin des Hauptblocks; -1 ohne. begin, try, case und asm öffnen, end schließt.</summary>
function MainBegin(const ATokens: TArray<TPascalToken>): Integer;
var
  mIndex, mDepth: Integer;
begin
  Result := -1;
  mDepth := 0;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].Kind <> TPascalTokenKind.Keyword then
    begin
      Continue;
    end;
    if ATokens[mIndex].IsKeyword('begin') or ATokens[mIndex].IsKeyword('try') or
      ATokens[mIndex].IsKeyword('case') or ATokens[mIndex].IsKeyword('asm') then
    begin
      if (mDepth = 0) and ATokens[mIndex].IsKeyword('begin') then
      begin
        Result := mIndex;
      end;
      Inc(mDepth);
    end
    else if ATokens[mIndex].IsKeyword('end') and (mDepth > 0) then
    begin
      Dec(mDepth);
    end;
  end;
end;

/// <summary>{$R *.res} bzw. {$RESOURCE *.res} unter den Direktiven?</summary>
function HasResource(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
  mText: string;
begin
  for mToken in ATokens do
  begin
    if mToken.Kind = TPascalTokenKind.Directive then
    begin
      // Direktivwort R oder RESOURCE, danach Leerraum; auch eine eigene .res mit Symbol und Versionsinfo
      // ({$R 'Symbol.res'}, Atlas.Tests.dpr) gilt.
      mText := UpperCase(mToken.Text);
      if StartsText('(*$', mText) then
      begin
        mText := Copy(mText, 4, MaxInt);
      end
      else
      begin
        mText := Copy(mText, 3, MaxInt);
      end;
      if (StartsText('R ', mText) or StartsText('R'#9, mText) or StartsText('RESOURCE ', mText) or
        StartsText('RESOURCE'#9, mText)) and ContainsText(mText, '.RES') then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>VCL- oder FMX-Anwendung: CreateForm oder Forms im uses; Dienste und DUnitX-Runner nicht.</summary>
function IsFormsApplication(const AReferences: TArray<TUsesReference>; const ATokens: TArray<TPascalToken>): Boolean;
var
  mReference: TUsesReference;
  mIndex: Integer;
begin
  Result := False;
  for mReference in AReferences do
  begin
    if SameText(mReference.Name, 'Vcl.SvcMgr') or SameText(mReference.Name, 'SvcMgr') or
      StartsText('DUnitX.', mReference.Name) then
    begin
      Exit(False);
    end;
    if SameText(mReference.Name, 'Vcl.Forms') or SameText(mReference.Name, 'FMX.Forms') or
      SameText(mReference.Name, 'Forms') then
    begin
      Result := True;
    end;
  end;
  for mIndex := 0 to High(ATokens) do
  begin
    if IsApplicationCall(ATokens, mIndex, 'CreateForm') then
    begin
      Exit(True);
    end;
  end;
end;

function Indent(const ALine: string): string;
begin
  Result := Copy(ALine, 1, Length(ALine) - Length(TrimLeft(ALine)));
end;

/// <summary>Jeder durch Punkte getrennte Teil ein Bezeichner (Buchstabe oder _ vorn, dann auch Ziffern)?</summary>
function IsValidQualifiedName(const AName: string): Boolean;
var
  mPart: string;
  mIndex: Integer;
begin
  for mPart in AName.Split(['.']) do
  begin
    if (mPart = '') or not (mPart[1].IsLetter or (mPart[1] = '_')) then
    begin
      Exit(False);
    end;
    for mIndex := 2 to Length(mPart) do
    begin
      if not (mPart[mIndex].IsLetterOrDigit or (mPart[mIndex] = '_')) then
      begin
        Exit(False);
      end;
    end;
  end;
  Result := (AName <> '') and not AName.EndsWith('.');
end;

procedure CheckName(const AContext: TRuleContext; const ACode: TArray<TPascalToken>; const AReport: IRuleReport);
var
  mLast: Integer;
  mName, mFile: string;
  mRange: TTextRange;
begin
  mLast := 1;
  mName := '';
  while (mLast <= High(ACode)) and ((ACode[mLast].Kind = TPascalTokenKind.Identifier) or
    ACode[mLast].IsSymbol('.')) do
  begin
    mName := mName + ACode[mLast].Text;
    Inc(mLast);
  end;
  Dec(mLast);
  mFile := ChangeFileExt(ExtractFileName(AContext.FileName), '');
  // Ist der Dateiname kein gültiger (gepunkteter) Bezeichner, bildet auch die IDE daraus keinen Namen.
  if (mName = '') or SameText(mName, mFile) or not IsValidQualifiedName(mFile) then
  begin
    Exit;
  end;
  mRange := TTextRange.Create(ACode[1].StartPos, ACode[mLast].EndPos);
  AReport.Add(mRange, cTexts[TProjectFilesText.NameDiffers].Fmt([mName, mFile]),
    TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TProjectFilesText.NameFix].Fmt([mFile]),
    TArray<TTextEdit>.Create(TTextEdit.Create(mRange, mFile)))));
end;

procedure CheckInitialize(const ACode: TArray<TPascalToken>; AMain: Integer; const ALines: TArray<string>;
  const ALineBreak: string; const AReport: IRuleReport);
var
  mIndex, mInit, mCreate, mLine: Integer;
  mEdits: TArray<TTextEdit>;
  mFixes: TArray<TRuleFix>;
  mText: string;
begin
  mInit := -1;
  mCreate := -1;
  for mIndex := AMain to High(ACode) do
  begin
    if (mInit < 0) and IsApplicationCall(ACode, mIndex, 'Initialize') then
    begin
      mInit := mIndex;
    end;
    if (mCreate < 0) and IsApplicationCall(ACode, mIndex, 'CreateForm') then
    begin
      mCreate := mIndex;
    end;
  end;
  if (mInit >= 0) and ((mCreate < 0) or (mInit < mCreate)) then
  begin
    Exit;
  end;
  mFixes := nil;
  if mCreate >= 0 then
  begin
    mLine := ACode[mCreate].StartPos.Line;
    mText := Indent(ALines[mLine]) + 'Application.Initialize;' + ALineBreak;
  end
  else
  begin
    mLine := ACode[AMain].StartPos.Line + 1;
    mText := '  Application.Initialize;' + ALineBreak;
  end;
  mEdits := TArray<TTextEdit>.Create(TTextEdit.Create(TTextRange.Create(mLine, 0, mLine, 0), mText));
  if mInit < 0 then
  begin
    mFixes := TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TProjectFilesText.InitializeFix].Text, mEdits));
    AReport.Add(TTextRange.Create(ACode[AMain].StartPos, ACode[AMain].EndPos),
      cTexts[TProjectFilesText.InitializeMissing].Text, mFixes);
    Exit;
  end;
  mLine := ACode[mInit].StartPos.Line;
  if (mLine < High(ALines)) and SameText(Trim(ALines[mLine]), 'Application.Initialize;') then
  begin
    mEdits := mEdits + [TTextEdit.Create(TTextRange.Create(mLine, 0, mLine + 1, 0), '')];
    mFixes := TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TProjectFilesText.InitializeFix].Text, mEdits));
  end;
  AReport.Add(TTextRange.Create(ACode[mInit].StartPos, ACode[mInit + 2].EndPos),
    cTexts[TProjectFilesText.InitializeLate].Text, mFixes);
end;

/// <summary>Einträge mit in-Pfad in der zweiten und jeder weiteren uses-Klausel.</summary>
procedure CheckSingleUses(const ACode: TArray<TPascalToken>; const AReport: IRuleReport);
var
  mIndex, mClause, mStart, mStop: Integer;
  mInClause: Boolean;
  mName: string;
begin
  mClause := 0;
  mInClause := False;
  mStart := -1;
  mStop := -1;
  mName := '';
  for mIndex := 0 to High(ACode) do
  begin
    if IsWord(ACode[mIndex], 'uses') then
    begin
      Inc(mClause);
      mInClause := True;
      mStart := -1;
      Continue;
    end;
    if not mInClause then
    begin
      Continue;
    end;
    if ACode[mIndex].IsSymbol(',') or ACode[mIndex].IsSymbol(';') then
    begin
      mInClause := not ACode[mIndex].IsSymbol(';');
      mStart := -1;
    end
    else if IsWord(ACode[mIndex], 'in') then
    begin
      if (mClause >= 2) and (mStart >= 0) then
      begin
        AReport.Add(TTextRange.Create(ACode[mStart].StartPos, ACode[mStop].EndPos),
          cTexts[TProjectFilesText.SecondUses].Fmt([mName]));
      end;
      mStart := -1;
    end
    else if (ACode[mIndex].Kind = TPascalTokenKind.Identifier) or ACode[mIndex].IsSymbol('.') then
    begin
      if mStart < 0 then
      begin
        mStart := mIndex;
        mName := '';
      end;
      mStop := mIndex;
      mName := mName + ACode[mIndex].Text;
    end;
  end;
end;

procedure TProjectSourceLayoutRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens, mCode: TArray<TPascalToken>;
  mToken: TPascalToken;
  mCases, mLines: TArray<string>;
  mMain: Integer;
  mLineBreak: string;
  mEdit: TTextEdit;
begin
  if AContext.Live or (AContext.Tree = nil) or (AContext.FileName = '') or
    not SameText(ExtractFileExt(AContext.FileName), '.dpr') then
  begin
    Exit;
  end;
  mTokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if not IsProgramOrLibrary(mTokens) then
  begin
    Exit;
  end;
  mCode := nil;
  for mToken in mTokens do
  begin
    if not (mToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      mCode := mCode + [mToken];
    end;
  end;
  mCases := TRuleOptions.Strings(AContext.Options, 'cases', ['name', 'resource', 'initialize', 'single-uses']);
  mLineBreak := TTextLines.LineBreakOf(AContext.Text);
  mLines := AContext.Text.Split([mLineBreak]);
  mMain := MainBegin(mCode);
  if IndexText('name', mCases) >= 0 then
  begin
    CheckName(AContext, mCode, AReport);
  end;
  if (IndexText('resource', mCases) >= 0) and not HasResource(mTokens) then
  begin
    if mMain >= 0 then
    begin
      mEdit := TTextEdit.Create(TTextRange.Create(mCode[mMain].StartPos.Line, 0, mCode[mMain].StartPos.Line, 0),
        '{$R *.res}' + mLineBreak + mLineBreak);
      AReport.Add(RangeOf(nil, mTokens, ''), cTexts[TProjectFilesText.ResourceMissing].Text,
        TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TProjectFilesText.ResourceFix].Text,
        TArray<TTextEdit>.Create(mEdit), True)));
    end
    else
    begin
      AReport.Add(RangeOf(nil, mTokens, ''), cTexts[TProjectFilesText.ResourceMissing].Text);
    end;
  end;
  if (IndexText('initialize', mCases) >= 0) and (mMain >= 0) and
    IsFormsApplication(TPascalUses.References(mTokens), mCode) then
  begin
    CheckInitialize(mCode, mMain, mLines, mLineBreak, AReport);
  end;
  if IndexText('single-uses', mCases) >= 0 then
  begin
    CheckSingleUses(mCode, AReport);
  end;
end;

{ TSearchPathInvalidRule }

type
  /// <summary>Gesammelter Befund je (Pfad, Art); Targets sind die Konfigurationen, unter denen er gilt.</summary>
  TPathFinding = record
    Duplicate: Boolean;
    Entry: TSearchPathEntry;
    FirstLine, Occurrence: Integer;
    Targets: TArray<string>;
  end;

constructor TSearchPathInvalidRule.Create;
begin
  inherited Create;
  DirectoryExists :=
    function(AName: string): Boolean
    begin
      Result := System.SysUtils.DirectoryExists(AName);
    end;
end;

function TSearchPathInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cRuleId, TRuleSeverity.Hint, cTexts[TProjectFilesText.PathTitle].Text);
end;

/// <summary>Vergleichsschlüssel eines Ordners: Trenner \, ohne . und .. und ohne abschließenden Trenner.</summary>
function FolderKey(const AFolder: string): string;
begin
  Result := LowerCase(TProjectPaths.Normalize(StringReplace(AFolder, '/', '\', [rfReplaceAll])));
end;

function TargetOf(const AEntry: TSearchPathEntry): string;
begin
  Result := Trim(AEntry.Config + ' ' + AEntry.Platform);
end;

/// <summary>Edit, der das AOccurrence-te (ab 0) Vorkommen von AEntry.Raw samt einem Semikolon aus der Zeile der
/// Liste entfernt; False, wenn es dort nicht zu finden ist.</summary>
function RemoveEntryEdit(const ALines: TArray<string>; const AEntry: TSearchPathEntry; AOccurrence: Integer;
  out AEdit: TTextEdit): Boolean;
var
  mLine: string;
  mOpen, mClose, mStart, mStop, mSeen: Integer;
begin
  AEdit := Default(TTextEdit);
  Result := False;
  if (AEntry.Line < 1) or (AEntry.Line > Length(ALines)) then
  begin
    Exit;
  end;
  mLine := ALines[AEntry.Line - 1];
  mOpen := Pos('<' + AEntry.ListName, mLine);
  if mOpen = 0 then
  begin
    Exit;
  end;
  mOpen := PosEx('>', mLine, mOpen);
  mClose := PosEx('</' + AEntry.ListName, mLine, mOpen);
  if (mOpen = 0) or (mClose = 0) then
  begin
    Exit;
  end;
  mSeen := 0;
  mStart := mOpen + 1;
  while mStart <= mClose do
  begin
    mStop := PosEx(';', mLine, mStart);
    if (mStop = 0) or (mStop > mClose) then
    begin
      mStop := mClose;
    end;
    if Trim(Copy(mLine, mStart, mStop - mStart)) = AEntry.Raw then
    begin
      if mSeen = AOccurrence then
      begin
        if mStop < mClose then
        begin
          // Eintrag samt folgendem Semikolon.
          AEdit := TTextEdit.Create(TTextRange.Create(AEntry.Line - 1, mStart - 1, AEntry.Line - 1, mStop), '');
        end
        else if mStart > mOpen + 1 then
        begin
          // Letzter Eintrag samt vorigem Semikolon.
          AEdit := TTextEdit.Create(TTextRange.Create(AEntry.Line - 1, mStart - 2, AEntry.Line - 1, mStop - 1), '');
        end
        else
        begin
          AEdit := TTextEdit.Create(TTextRange.Create(AEntry.Line - 1, mStart - 1, AEntry.Line - 1, mStop - 1), '');
        end;
        Exit(True);
      end;
      Inc(mSeen);
    end;
    mStart := mStop + 1;
  end;
end;

procedure TSearchPathInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mExt, mDprojFile, mDprojText, mConfig, mPlatform, mList, mKey, mTargets, mLineBreak: string;
  mTokens: TArray<TPascalToken>;
  mLists, mConfigs, mPlatforms, mLines: TArray<string>;
  mInfo: TProjectInfo;
  mOptions: TDprojOptions;
  mEntries: TArray<TSearchPathEntry>;
  mEntry, mFirst: TSearchPathEntry;
  mIndex, mLook, mOccurrence, mElementLine, mAt: Integer;
  mInherits: Boolean;
  mSeen: TDictionary<string, TSearchPathEntry>;
  mKnown: TDictionary<string, Integer>;
  mFound: TList<TPathFinding>;
  mFinding: TPathFinding;
  mEdit: TTextEdit;
  mFixes: TArray<TRuleFix>;

  procedure Note(ADuplicate: Boolean; const AFirst: TSearchPathEntry);
  var
    mItem: TPathFinding;
    mTarget: string;
  begin
    mKey := BoolToStr(ADuplicate, True) + '|' + IntToStr(mEntry.Line) + '|' + mEntry.ListName + '|' + mEntry.Raw +
      '|' + IntToStr(mOccurrence);
    mTarget := TargetOf(mEntry);
    if mKnown.TryGetValue(mKey, mAt) then
    begin
      mItem := mFound[mAt];
      if IndexText(mTarget, mItem.Targets) < 0 then
      begin
        mItem.Targets := Copy(mItem.Targets) + [mTarget];
        mFound[mAt] := mItem;
      end;
      Exit;
    end;
    mItem := Default(TPathFinding);
    mItem.Duplicate := ADuplicate;
    mItem.Entry := mEntry;
    mItem.FirstLine := AFirst.Line;
    mItem.Occurrence := mOccurrence;
    mItem.Targets := TArray<string>.Create(mTarget);
    mKnown.Add(mKey, mFound.Count);
    mFound.Add(mItem);
  end;

begin
  if AContext.Live or (AContext.Tree = nil) or (AContext.ProjectFiles = nil) or (AContext.FileName = '') then
  begin
    Exit;
  end;
  mExt := LowerCase(ExtractFileExt(AContext.FileName));
  if (mExt <> '.dpr') and (mExt <> '.dpk') then
  begin
    Exit;
  end;
  mTokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if (mExt = '.dpr') and not IsProgramOrLibrary(mTokens) then
  begin
    Exit;
  end;
  mDprojFile := ChangeFileExt(AContext.FileName, '.dproj');
  if not AContext.ProjectFiles.ReadText(mDprojFile, mDprojText) then
  begin
    Exit;
  end;
  mLists := TRuleOptions.Strings(AContext.Options, 'paths', ['DCC_UnitSearchPath', 'DCC_IncludePath',
    'DCC_ResourcePath', 'DCC_ObjPath']);
  mInfo := TDprojReader.Read(mDprojFile, mDprojText, Default(TDprojOptions));
  mConfigs := mInfo.Configs;
  if Length(mConfigs) = 0 then
  begin
    mConfigs := TArray<string>.Create('');
  end;
  mPlatforms := mInfo.Platforms;
  if Length(mPlatforms) = 0 then
  begin
    mPlatforms := TArray<string>.Create('');
  end;
  mSeen := TDictionary<string, TSearchPathEntry>.Create;
  mKnown := TDictionary<string, Integer>.Create;
  mFound := TList<TPathFinding>.Create;
  try
    for mConfig in mConfigs do
    begin
      for mPlatform in mPlatforms do
      begin
        mOptions := Default(TDprojOptions);
        mOptions.Config := mConfig;
        mOptions.Platform := mPlatform;
        mEntries := TProjectFileModel.SearchPaths(mDprojFile, mDprojText, mOptions);
        for mList in mLists do
        begin
          mSeen.Clear;
          mElementLine := -1;
          for mIndex := 0 to High(mEntries) do
          begin
            mEntry := mEntries[mIndex];
            if not SameText(mEntry.ListName, mList) then
            begin
              Continue;
            end;
            if mEntry.Line <> mElementLine then
            begin
              // Neue Liste: Ohne geerbten Wert ersetzt sie die bisherige Kette.
              mElementLine := mEntry.Line;
              mInherits := False;
              for mLook := mIndex to High(mEntries) do
              begin
                if (mEntries[mLook].Line = mElementLine) and SameText(mEntries[mLook].ListName, mList) and
                  mEntries[mLook].&Inherited then
                begin
                  mInherits := True;
                end;
              end;
              if not mInherits then
              begin
                mSeen.Clear;
              end;
            end;
            if mEntry.&Inherited or not mEntry.Resolved or (mEntry.Expanded = '') then
            begin
              Continue;
            end;
            mOccurrence := 0;
            for mLook := 0 to mIndex - 1 do
            begin
              if (mEntries[mLook].Line = mEntry.Line) and SameText(mEntries[mLook].ListName, mList) and
                (mEntries[mLook].Raw = mEntry.Raw) then
              begin
                Inc(mOccurrence);
              end;
            end;
            if mSeen.TryGetValue(FolderKey(mEntry.Expanded), mFirst) then
            begin
              Note(True, mFirst);
              Continue;
            end;
            mSeen.Add(FolderKey(mEntry.Expanded), mEntry);
            // Pfade mit $(Platform)/$(Config) sind meist Bauausgaben (Dcu, Dcp), die erst beim Bau entstehen.
            if Assigned(DirectoryExists) and not ContainsText(mEntry.Raw, '$(Platform)') and
              not ContainsText(mEntry.Raw, '$(Config)') and not DirectoryExists(mEntry.Expanded) then
            begin
              Note(False, mEntry);
            end;
          end;
        end;
      end;
    end;
    mLineBreak := TTextLines.LineBreakOf(mDprojText);
    mLines := mDprojText.Split([mLineBreak]);
    for mFinding in mFound do
    begin
      mTargets := string.Join(', ', mFinding.Targets);
      mFixes := nil;
      if RemoveEntryEdit(mLines, mFinding.Entry, mFinding.Occurrence, mEdit) then
      begin
        mFixes := DprojFix(cTexts[TProjectFilesText.PathFix].Fmt([mFinding.Entry.Raw]), mDprojFile, mEdit);
      end;
      if mFinding.Duplicate then
      begin
        AReport.Add(RangeOf(nil, mTokens, ''), cTexts[TProjectFilesText.PathDuplicate].Fmt([mFinding.Entry.Line,
          mFinding.Entry.ListName, mFinding.Entry.Raw, mFinding.FirstLine, mTargets]), mFixes);
      end
      else
      begin
        AReport.Add(RangeOf(nil, mTokens, ''), cTexts[TProjectFilesText.PathMissing].Fmt([mFinding.Entry.Line,
          mFinding.Entry.ListName, mFinding.Entry.Raw, TProjectPaths.Normalize(mFinding.Entry.Expanded), mTargets]),
          mFixes);
      end;
    end;
  finally
    mFound.Free;
    mKnown.Free;
    mSeen.Free;
  end;
end;

{ TProjectUnitOrphanRule }

function TProjectUnitOrphanRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cRuleId, TRuleSeverity.Hint, cTexts[TProjectFilesText.OrphanTitle].Text);
end;

/// <summary>Projekt der geprüften .dpr? Verglichen ohne Endung (.dproj, .dpr).</summary>
function IsOwnProject(const AProject: TGroupProject; const AFileName: string): Boolean;
begin
  Result := SameText(ChangeFileExt(FileKey(AProject.FileName), ''), ChangeFileExt(FileKey(AFileName), ''));
end;

/// <summary>Passt ein Muster aus exclude auf den relativen Pfad oder den Unit-Namen?</summary>
function OrphanExcluded(const AExclude: TArray<string>; const ARelative, AUnitName: string): Boolean;
var
  mPattern: string;
begin
  for mPattern in AExclude do
  begin
    if SameText(mPattern, AUnitName) or MatchesGlob(mPattern, ARelative) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Nennt ein anderes Programm oder Package die Datei direkt im uses (UsedBy)?</summary>
function UsedByOtherProject(const AFiles: IProjectGroupFiles; const AFileName, AOwnFile: string): Boolean;
var
  mUsers: TArray<TGroupUsesStep>;
  mUser: TGroupUsesStep;
begin
  if AFiles.UsedBy(AFileName, mUsers) then
  begin
    for mUser in mUsers do
    begin
      if MatchText(ExtractFileExt(mUser.SourceFileName), ['.dpr', '.dpk']) and
        not TProjectFileModel.SameFile(mUser.SourceFileName, AOwnFile) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

procedure TProjectUnitOrphanRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mReason, mDprojFile, mDprojText, mMain, mFolder, mRelative, mSource, mFile: string;
  mTokens: TArray<TPascalToken>;
  mEntries: TArray<TProjectEntry>;
  mDproj: TArray<TDprojReference>;
  mExclude, mFound: TArray<string>;
  mGroup: Boolean;
  mGraph: IReachGraph;
  mUsed: TDictionary<string, Boolean>;
  mOther: TArray<TReachStart>;
  mProject: TGroupProject;
  mUnit, mCandidate: TReachedUnit;
begin
  if AContext.Live or (AContext.Tree = nil) or (AContext.ProjectFiles = nil) or (AContext.FileName = '') or
    not SameText(ExtractFileExt(AContext.FileName), '.dpr') or not AContext.ProjectFiles.Complete(mReason) then
  begin
    Exit;
  end;
  mTokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if not IsProgramOrLibrary(mTokens) or
    not Supports(AContext.ProjectFiles.UsesDerived(cGraphKey, BuildGraph), IReachGraph, mGraph) then
  begin
    Exit;
  end;
  mGroup := not SameText(TRuleOptions.Text(AContext.Options, 'scope', 'projectGroup'), 'project');
  mExclude := TRuleOptions.Strings(AContext.Options, 'exclude', []);
  mEntries := TProjectFileModel.ReadSource(AContext.FileName, AContext.Text);
  mDprojFile := ChangeFileExt(AContext.FileName, '.dproj');
  if not AContext.ProjectFiles.ReadText(mDprojFile, mDprojText) or
    not TProjectFileModel.ReadDproj(mDprojFile, mDprojText, Default(TDprojOptions), mMain, mDproj) then
  begin
    mDproj := nil;
  end;
  mFolder := ExtractFilePath(ExpandFileName(AContext.FileName));
  mUsed := TDictionary<string, Boolean>.Create;
  try
    for mUnit in TProjectReach.Closure(AContext.ProjectFiles,
      StartsOf(TPascalUses.References(mTokens), mEntries)) do
    begin
      mUsed.AddOrSetValue(FileKey(mUnit.FileName), True);
    end;
    mOther := nil;
    for mProject in AContext.ProjectFiles.ProjectsOf(AContext.FileName, mGroup) do
    begin
      for mSource in mProject.Sources do
      begin
        if IsOwnProject(mProject, AContext.FileName) then
        begin
          mUsed.AddOrSetValue(FileKey(mSource), True);
        end
        else if mGroup then
        begin
          mOther := mOther + [TReachStart.Create(ChangeFileExt(ExtractFileName(mSource), ''), mSource)];
        end;
      end;
    end;
    if mOther <> nil then
    begin
      for mUnit in TProjectReach.Closure(AContext.ProjectFiles, mOther) do
      begin
        mUsed.AddOrSetValue(FileKey(mUnit.FileName), True);
      end;
    end;
    mFound := nil;
    for mFile in mGraph.Files do
    begin
      if not SameText(ExtractFileExt(mFile), '.pas') or not TProjectReach.InFolder(mFolder, mFile) or
        mUsed.ContainsKey(FileKey(mFile)) then
      begin
        Continue;
      end;
      mCandidate := Default(TReachedUnit);
      mCandidate.UnitName := ChangeFileExt(ExtractFileName(mFile), '');
      mCandidate.FileName := mFile;
      mRelative := ExtractRelativePath(mFolder, ExpandFileName(StringReplace(mFile, '/', '\', [rfReplaceAll])));
      if ListedInSource(mEntries, mCandidate) or ListedInDproj(mDproj, mCandidate) or
        OrphanExcluded(mExclude, mRelative, mCandidate.UnitName) or
        (mGroup and UsedByOtherProject(AContext.ProjectFiles, mFile, AContext.FileName)) then
      begin
        Continue;
      end;
      mFound := mFound + [mRelative];
    end;
  finally
    mUsed.Free;
  end;
  TArray.Sort<string>(mFound);
  for mRelative in mFound do
  begin
    AReport.Add(RangeOf(nil, mTokens, ''), cTexts[TProjectFilesText.Orphan].Fmt([mRelative]));
  end;
end;

procedure RegisterProjectFileRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectUnitNotListedRule.Create);
  ARegistry.Register(TProjectFilesOutOfSyncRule.Create);
  ARegistry.Register(TProjectSourceLayoutRule.Create);
  ARegistry.Register(TSearchPathInvalidRule.Create);
  ARegistry.Register(TProjectUnitOrphanRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.ProjectFiles', cTexts);

end.
