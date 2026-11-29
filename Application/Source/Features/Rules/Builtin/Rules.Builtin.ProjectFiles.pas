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
//   und aus dem Projektordner (FolderFiles; unerreichte Units kennt der Index nicht). Am Kopf der .dpr, Standard aus
//   (strict), nur projektweit.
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
    /// aufgebaut (UsesDerived). Mit AFolder liest die Hülle zusätzlich die uses der Units unter AFolder aus
    /// ihrem Text (aktive Zweige ohne Projektsymbole): Der Index führt Units, die nur über uses nachgeladen
    /// werden, als Bibliothek, der Uses-Graph kennt deren Kanten nicht. Namen ohne Unit im Graphen gelten als
    /// Datei Name.pas neben der lesenden Unit oder in AFolder, wenn sie lesbar ist. Mit AAllBranches zählen im Text
    /// auch inaktive Zweige (für Waisen: eine Unit nur für eine andere Plattform ist keine).</summary>
    class function Closure(const AFiles: IProjectGroupFiles;
      const AStarts: TArray<TReachStart>; const AFolder: string = ''; AAllBranches: Boolean = False): TArray<TReachedUnit>;
      static;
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
  private
    /// <summary>Dateien des Uses-Graphen und die .pas unter AFolder (Units ohne uses kennt der Graph nicht,
    /// unerreichte kennt der Index nicht).</summary>
    function Candidates(const AGraphFiles: TArray<string>; const AFolder: string): TArray<string>;
  public
    /// <summary>.pas unter dem Ordner (rekursiv); Vorgabe über TDirectory, im Test ersetzbar.</summary>
    FolderFiles: TFunc<string, TArray<string>>;
    constructor Create;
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
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.InactiveRegions,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.FileModel,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.ProjectEdits,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  TProjectFilesText = (Title, NotListed, AddFix, AddFixDpr, SyncTitle, NoReference, NotInSource, FileMissing, FormDiffers,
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
    (De: '%s in die .dpr eintragen'; En: 'Add %s to the .dpr'),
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
    FEdges: TObjectDictionary<string, TList<TGroupUsesEdge>>;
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
  mList: TList<TGroupUsesEdge>;
begin
  inherited Create;
  FEdges := TObjectDictionary<string, TList<TGroupUsesEdge>>.Create([doOwnsValues]);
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
    if not FEdges.TryGetValue(mKey, mList) then
    begin
      mList := TList<TGroupUsesEdge>.Create;
      FEdges.Add(mKey, mList);
    end;
    mList.Add(mEdge);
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
    AEdges := FEdges[AFileKey].ToArray;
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

/// <summary>Datei zum uses-Namen AName aus dem Text von AFrom: Unit des Graphen, sonst lesbare Name.pas neben
/// AFrom oder in AFolder.</summary>
function TextTarget(const AFiles: IProjectGroupFiles; const AGraph: IReachGraph; const AName, AFrom,
  AFolder: string; out AFileName: string): Boolean;
var
  mFolder, mText: string;
begin
  Result := AGraph.TryFileOf(AName, AFileName);
  if Result then
  begin
    Exit;
  end;
  for mFolder in TArray<string>.Create(ExtractFilePath(AFrom), IncludeTrailingPathDelimiter(AFolder)) do
  begin
    AFileName := mFolder + AName + '.pas';
    if AFiles.ReadText(AFileName, mText) then
    begin
      Exit(True);
    end;
  end;
  AFileName := '';
end;

/// <summary>Inaktive Bereiche von AText ohne Projektsymbole; mit AAllBranches keine (jeder Zweig zählt).</summary>
function InactiveOf(const AText: string; AAllBranches: Boolean): TArray<TTextRange>;
begin
  Result := nil;
  if not AAllBranches then
  begin
    Result := TInactiveRegions.Ranges(AText, nil);
  end;
end;

/// <summary>uses-Namen der aktiven Zweige (mit AAllBranches aller Zweige) im Text von AFileName; nil, wenn die Datei nicht lesbar ist.</summary>
function TextUses(const AFiles: IProjectGroupFiles; const AFileName: string; AAllBranches: Boolean): TArray<string>;
var
  mText: string;
  mReference: TUsesReference;
begin
  Result := nil;
  if not AFiles.ReadText(AFileName, mText) then
  begin
    Exit;
  end;
  for mReference in TPascalUses.References(TPascalUses.ActiveTokens(TPascalLexer.Tokenize(mText),
    InactiveOf(mText, AAllBranches))) do
  begin
    Result := Result + [mReference.Name];
  end;
end;

/// <summary>Nachfolger von AFrom über die uses seines Texts (nur unter AFolder). AFrom als Kopie: AddReached
/// vergrößert AReached, in dem AFrom liegt.</summary>
procedure AddTextReached(const AFiles: IProjectGroupFiles; const AGraph: IReachGraph; const AFolder: string;
  AAllBranches: Boolean;
  AFrom: TReachedUnit; const ASeen: TDictionary<string, Boolean>; var AReached: TArray<TReachedUnit>);
var
  mName, mFile: string;
begin
  if (AFolder = '') or not TProjectReach.InFolder(AFolder, AFrom.FileName) then
  begin
    Exit;
  end;
  for mName in TextUses(AFiles, AFrom.FileName, AAllBranches) do
  begin
    if TextTarget(AFiles, AGraph, mName, AFrom.FileName, AFolder, mFile) then
    begin
      AddReached(mName, mFile, AFrom.Chain + [mName], ASeen, AReached);
    end;
  end;
end;

class function TProjectReach.Closure(const AFiles: IProjectGroupFiles;
  const AStarts: TArray<TReachStart>; const AFolder: string; AAllBranches: Boolean): TArray<TReachedUnit>;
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
      AddTextReached(AFiles, mGraph, AFolder, AAllBranches, Result[mNext], mSeen, Result);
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
  mFix := TRuleFix.Create(cTexts[TProjectFilesText.AddFixDpr].Fmt([AUnit.UnitName]), TArray<TTextEdit>.Create(mEdit));
  if (ADprojText <> '') and TProjectEdits.ReferenceEdit(ADprojText, mRelative, nil, mEdit) then
  begin
    mFix.Title := cTexts[TProjectFilesText.AddFix].Fmt([AUnit.UnitName]);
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
  for mUnit in TProjectReach.Closure(AContext.ProjectFiles, StartsOf(mReferences, mEntries), mFolder) do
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

type
  /// <summary>Gelesene Projektdatei und .dproj für project-files-out-of-sync.</summary>
  TSyncFacts = record
    Ext, DprojFile, DprojText, Main, LineBreak: string;
    Tokens: TArray<TPascalToken>;
    Entries: TArray<TProjectEntry>;
    Dproj: TArray<TDprojReference>;
    Lines: TArray<string>;
  end;

/// <summary>False, wenn die Regel schweigt (Live, keine .dpr/.dpk eines Programms, keine lesbare .dproj).</summary>
function ReadSyncFacts(const AContext: TRuleContext; out AFacts: TSyncFacts): Boolean;
begin
  AFacts := Default(TSyncFacts);
  if AContext.Live or (AContext.Tree = nil) or (AContext.ProjectFiles = nil) or (AContext.FileName = '') then
  begin
    Exit(False);
  end;
  AFacts.Ext := LowerCase(ExtractFileExt(AContext.FileName));
  if (AFacts.Ext <> '.dpr') and (AFacts.Ext <> '.dpk') then
  begin
    Exit(False);
  end;
  AFacts.Tokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if (AFacts.Ext = '.dpr') and not IsProgramOrLibrary(AFacts.Tokens) then
  begin
    Exit(False);
  end;
  AFacts.DprojFile := ChangeFileExt(AContext.FileName, '.dproj');
  if not AContext.ProjectFiles.ReadText(AFacts.DprojFile, AFacts.DprojText) or
    not TProjectFileModel.ReadDproj(AFacts.DprojFile, AFacts.DprojText, Default(TDprojOptions), AFacts.Main,
    AFacts.Dproj) then
  begin
    Exit(False);
  end;
  AFacts.LineBreak := TTextLines.LineBreakOf(AFacts.DprojText);
  AFacts.Lines := AFacts.DprojText.Split([AFacts.LineBreak]);
  AFacts.Entries := TProjectFileModel.ReadSource(AContext.FileName, AContext.Text);
  Result := True;
end;

/// <summary>Fälle 1 und 4: Eintrag mit in-Pfad ohne DCCReference bzw. mit anderem Formular.</summary>
procedure ReportSyncEntry(const AFacts: TSyncFacts; const AEntry: TProjectEntry; const AReport: IRuleReport);
var
  mPair: TDprojReference;
  mChildren: TArray<string>;
  mEdit: TTextEdit;
  mFixes: TArray<TRuleFix>;
begin
  mFixes := nil;
  if not FindReference(AFacts.Dproj, AEntry.FileName, mPair) then
  begin
    mChildren := nil;
    if AEntry.FormName <> '' then
    begin
      mChildren := TArray<string>.Create('<Form>' + AEntry.FormName + '</Form>');
    end;
    if TProjectEdits.ReferenceEdit(AFacts.DprojText, AEntry.InPath, mChildren, mEdit) then
    begin
      mFixes := DprojFix(cTexts[TProjectFilesText.AddReferenceFix].Fmt([AEntry.UnitName]), AFacts.DprojFile, mEdit);
    end;
    AReport.Add(EntryRange(AEntry), cTexts[TProjectFilesText.NoReference].Fmt([AEntry.UnitName, AEntry.InPath]),
      mFixes);
  end
  else if not SameText(AEntry.FormName, mPair.FormName) then
  begin
    if FormEdit(AFacts.Lines, AFacts.LineBreak, mPair, AEntry.FormName, mEdit) then
    begin
      mFixes := DprojFix(cTexts[TProjectFilesText.FormFix].Fmt([AEntry.UnitName]), AFacts.DprojFile, mEdit);
    end;
    AReport.Add(EntryRange(AEntry), cTexts[TProjectFilesText.FormDiffers].Fmt([AEntry.UnitName,
      Shown(AEntry.FormName), Shown(mPair.FormName)]), mFixes);
  end;
end;

/// <summary>Fälle 2 und 3: DCCReference auf eine .pas ohne Eintrag; fehlt die Datei, nur Fall 3.</summary>
procedure ReportSyncReference(const AContext: TRuleContext; const AFacts: TSyncFacts;
  const AReference: TDprojReference; const AReport: IRuleReport);
var
  mEdit: TTextEdit;
  mFixes: TArray<TRuleFix>;
begin
  if not SameText(ExtractFileExt(AReference.FileName), '.pas') or InSource(AFacts.Entries, AReference) then
  begin
    Exit;
  end;
  if Assigned(AContext.FileExists) and not AContext.FileExists(AReference.FileName) then
  begin
    AReport.Add(RangeOf(nil, AFacts.Tokens, ''), cTexts[TProjectFilesText.FileMissing].Fmt([AReference.Line,
      AReference.Include]));
    Exit;
  end;
  mFixes := nil;
  // Ohne FileExists ist offen, ob es die Datei gibt: kein Eintrag, der einen toten uses-Eintrag schreiben könnte.
  if Assigned(AContext.FileExists) and TProjectEdits.UnitProgramEdit(AContext.Text, BareName(AReference.Include),
    AReference.Include, mEdit) then
  begin
    mFixes := TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TProjectFilesText.AddEntryFix].Fmt(
      [BareName(AReference.Include), AFacts.Ext]), TArray<TTextEdit>.Create(mEdit)));
  end;
  AReport.Add(RangeOf(nil, AFacts.Tokens, ''), cTexts[TProjectFilesText.NotInSource].Fmt([AReference.Line,
    AReference.Include, AFacts.Ext]), mFixes);
end;

/// <summary>Steht ein Package AName als DCCReference auf eine .dcp in AReferences?</summary>
function HasDcp(const AReferences: TArray<TDprojReference>; const AName: string): Boolean;
var
  mReference: TDprojReference;
begin
  for mReference in AReferences do
  begin
    if SameText(ExtractFileExt(mReference.Include), '.dcp') and SameText(BareName(mReference.Include), AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Fall 6: requires der .dpk gegen DCCReference auf .dcp.</summary>
procedure ReportSyncRequires(const AContext: TRuleContext; const AFacts: TSyncFacts; const AReport: IRuleReport);
var
  mRequires: TArray<string>;
  mName: string;
  mReference: TDprojReference;
begin
  mRequires := TProjectFileModel.ReadRequires(AContext.Text);
  for mName in mRequires do
  begin
    if not HasDcp(AFacts.Dproj, mName) then
    begin
      AReport.Add(RequiresRange(AFacts.Tokens), cTexts[TProjectFilesText.RequiresMissing].Fmt([mName]));
    end;
  end;
  for mReference in AFacts.Dproj do
  begin
    if SameText(ExtractFileExt(mReference.Include), '.dcp') and
      (IndexText(BareName(mReference.Include), mRequires) < 0) then
    begin
      AReport.Add(RangeOf(nil, AFacts.Tokens, ''), cTexts[TProjectFilesText.DcpNotRequired].Fmt([mReference.Line,
        mReference.Include]));
    end;
  end;
end;

procedure TProjectFilesOutOfSyncRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mFacts: TSyncFacts;
  mEntry: TProjectEntry;
  mReference: TDprojReference;
begin
  if not ReadSyncFacts(AContext, mFacts) then
  begin
    Exit;
  end;
  // Fall 5: MainSource nennt eine andere Datei.
  if (mFacts.Main <> '') and not TProjectFileModel.SameFile(mFacts.Main, AContext.FileName) then
  begin
    AReport.Add(RangeOf(nil, mFacts.Tokens, ''), cTexts[TProjectFilesText.MainSourceDiffers].Fmt(
      [LineOfText(mFacts.DprojText, '<MainSource>'), ExtractFileName(mFacts.Main),
      ExtractFileName(AContext.FileName)]));
  end;
  for mEntry in mFacts.Entries do
  begin
    if (mEntry.FileName <> '') and not mEntry.InConditional then
    begin
      ReportSyncEntry(mFacts, mEntry, AReport);
    end;
  end;
  for mReference in mFacts.Dproj do
  begin
    ReportSyncReference(AContext, mFacts, mReference, AReport);
  end;
  if mFacts.Ext = '.dpk' then
  begin
    ReportSyncRequires(AContext, mFacts, AReport);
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

/// <summary>ATokens ohne Kommentare und Direktiven.</summary>
function CodeTokens(const ATokens: TArray<TPascalToken>): TArray<TPascalToken>;
var
  mToken: TPascalToken;
  mCount: Integer;
begin
  SetLength(Result, Length(ATokens));
  mCount := 0;
  for mToken in ATokens do
  begin
    if not (mToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      Result[mCount] := mToken;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

procedure TProjectSourceLayoutRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens, mCode: TArray<TPascalToken>;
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
  mCode := CodeTokens(mTokens);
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

type
  /// <summary>Sammelt die Befunde von search-path-invalid über alle Konfigurationen und Plattformen.</summary>
  TPathCollector = class
  private
    FSeen: TDictionary<string, TSearchPathEntry>;
    FKnown: TDictionary<string, Integer>;
    FDirectoryExists: TFunc<string, Boolean>;
    procedure Note(ADuplicate: Boolean; const AEntry, AFirst: TSearchPathEntry; AOccurrence: Integer);
    procedure CheckEntry(const AEntries: TArray<TSearchPathEntry>; AIndex: Integer; const AList: string);
  public
    Found: TList<TPathFinding>;
    constructor Create(const ADirectoryExists: TFunc<string, Boolean>);
    destructor Destroy; override;
    /// <summary>Einträge der Liste AList einer Konfiguration und Plattform.</summary>
    procedure ScanList(const AEntries: TArray<TSearchPathEntry>; const AList: string);
  end;

constructor TPathCollector.Create(const ADirectoryExists: TFunc<string, Boolean>);
begin
  inherited Create;
  FDirectoryExists := ADirectoryExists;
  FSeen := TDictionary<string, TSearchPathEntry>.Create;
  FKnown := TDictionary<string, Integer>.Create;
  Found := TList<TPathFinding>.Create;
end;

destructor TPathCollector.Destroy;
begin
  Found.Free;
  FKnown.Free;
  FSeen.Free;
  inherited;
end;

procedure TPathCollector.Note(ADuplicate: Boolean; const AEntry, AFirst: TSearchPathEntry; AOccurrence: Integer);
var
  mItem: TPathFinding;
  mKey, mTarget: string;
  mAt: Integer;
begin
  mKey := BoolToStr(ADuplicate, True) + '|' + IntToStr(AEntry.Line) + '|' + AEntry.ListName + '|' + AEntry.Raw +
    '|' + IntToStr(AOccurrence);
  mTarget := TargetOf(AEntry);
  if FKnown.TryGetValue(mKey, mAt) then
  begin
    mItem := Found[mAt];
    if IndexText(mTarget, mItem.Targets) < 0 then
    begin
      mItem.Targets := Copy(mItem.Targets) + [mTarget];
      Found[mAt] := mItem;
    end;
    Exit;
  end;
  mItem := Default(TPathFinding);
  mItem.Duplicate := ADuplicate;
  mItem.Entry := AEntry;
  mItem.FirstLine := AFirst.Line;
  mItem.Occurrence := AOccurrence;
  mItem.Targets := TArray<string>.Create(mTarget);
  FKnown.Add(mKey, Found.Count);
  Found.Add(mItem);
end;

/// <summary>Nennt die Liste der Zeile von AEntries[AIndex] den geerbten Wert?</summary>
function InheritsAt(const AEntries: TArray<TSearchPathEntry>; AIndex: Integer; const AList: string): Boolean;
var
  mLook: Integer;
begin
  for mLook := AIndex to High(AEntries) do
  begin
    if (AEntries[mLook].Line = AEntries[AIndex].Line) and SameText(AEntries[mLook].ListName, AList) and
      AEntries[mLook].&Inherited then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Wie oft der Eintrag AEntries[AIndex] vorher in derselben Zeile steht (ab 0).</summary>
function OccurrenceAt(const AEntries: TArray<TSearchPathEntry>; AIndex: Integer; const AList: string): Integer;
var
  mLook: Integer;
begin
  Result := 0;
  for mLook := 0 to AIndex - 1 do
  begin
    if (AEntries[mLook].Line = AEntries[AIndex].Line) and SameText(AEntries[mLook].ListName, AList) and
      (AEntries[mLook].Raw = AEntries[AIndex].Raw) then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TPathCollector.CheckEntry(const AEntries: TArray<TSearchPathEntry>; AIndex: Integer; const AList: string);
var
  mEntry, mFirst: TSearchPathEntry;
  mOccurrence: Integer;
begin
  mEntry := AEntries[AIndex];
  mOccurrence := OccurrenceAt(AEntries, AIndex, AList);
  if FSeen.TryGetValue(FolderKey(mEntry.Expanded), mFirst) then
  begin
    Note(True, mEntry, mFirst, mOccurrence);
    Exit;
  end;
  FSeen.Add(FolderKey(mEntry.Expanded), mEntry);
  // Pfade mit $(Platform)/$(Config) sind meist Bauausgaben (Dcu, Dcp), die erst beim Bau entstehen.
  if Assigned(FDirectoryExists) and not ContainsText(mEntry.Raw, '$(Platform)') and
    not ContainsText(mEntry.Raw, '$(Config)') and not FDirectoryExists(mEntry.Expanded) then
  begin
    Note(False, mEntry, mEntry, mOccurrence);
  end;
end;

procedure TPathCollector.ScanList(const AEntries: TArray<TSearchPathEntry>; const AList: string);
var
  mIndex, mElementLine: Integer;
  mEntry: TSearchPathEntry;
begin
  FSeen.Clear;
  mElementLine := -1;
  for mIndex := 0 to High(AEntries) do
  begin
    mEntry := AEntries[mIndex];
    if not SameText(mEntry.ListName, AList) then
    begin
      Continue;
    end;
    if mEntry.Line <> mElementLine then
    begin
      // Neue Liste: Ohne geerbten Wert ersetzt sie die bisherige Kette.
      mElementLine := mEntry.Line;
      if not InheritsAt(AEntries, mIndex, AList) then
      begin
        FSeen.Clear;
      end;
    end;
    if not mEntry.&Inherited and mEntry.Resolved and (mEntry.Expanded <> '') then
    begin
      CheckEntry(AEntries, mIndex, AList);
    end;
  end;
end;

/// <summary>Meldet die gesammelten Befunde am Kopf der Projektdatei, mit Korrektur, wo die Liste auf einer Zeile
/// steht.</summary>
procedure ReportPaths(const AFound: TList<TPathFinding>; const ADprojFile, ADprojText: string;
  const ATokens: TArray<TPascalToken>; const AReport: IRuleReport);
var
  mLines: TArray<string>;
  mTargets: string;
  mFinding: TPathFinding;
  mEdit: TTextEdit;
  mFixes: TArray<TRuleFix>;
begin
  mLines := ADprojText.Split([TTextLines.LineBreakOf(ADprojText)]);
  for mFinding in AFound do
  begin
    mTargets := string.Join(', ', mFinding.Targets);
    mFixes := nil;
    if RemoveEntryEdit(mLines, mFinding.Entry, mFinding.Occurrence, mEdit) then
    begin
      mFixes := DprojFix(cTexts[TProjectFilesText.PathFix].Fmt([mFinding.Entry.Raw]), ADprojFile, mEdit);
    end;
    if mFinding.Duplicate then
    begin
      AReport.Add(RangeOf(nil, ATokens, ''), cTexts[TProjectFilesText.PathDuplicate].Fmt([mFinding.Entry.Line,
        mFinding.Entry.ListName, mFinding.Entry.Raw, mFinding.FirstLine, mTargets]), mFixes);
    end
    else
    begin
      AReport.Add(RangeOf(nil, ATokens, ''), cTexts[TProjectFilesText.PathMissing].Fmt([mFinding.Entry.Line,
        mFinding.Entry.ListName, mFinding.Entry.Raw, TProjectPaths.Normalize(mFinding.Entry.Expanded), mTargets]),
        mFixes);
    end;
  end;
end;

/// <summary>Token der .dpr/.dpk und Text der .dproj daneben; False, wenn die Regel schweigt.</summary>
function ReadPathSource(const AContext: TRuleContext; out ATokens: TArray<TPascalToken>; out ADprojFile,
  ADprojText: string): Boolean;
var
  mExt: string;
begin
  ATokens := nil;
  ADprojFile := '';
  ADprojText := '';
  if AContext.Live or (AContext.Tree = nil) or (AContext.ProjectFiles = nil) or (AContext.FileName = '') then
  begin
    Exit(False);
  end;
  mExt := LowerCase(ExtractFileExt(AContext.FileName));
  if (mExt <> '.dpr') and (mExt <> '.dpk') then
  begin
    Exit(False);
  end;
  ATokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if (mExt = '.dpr') and not IsProgramOrLibrary(ATokens) then
  begin
    Exit(False);
  end;
  ADprojFile := ChangeFileExt(AContext.FileName, '.dproj');
  Result := AContext.ProjectFiles.ReadText(ADprojFile, ADprojText);
end;

/// <summary>AValues, ohne Einträge ein leerer Eintrag (dann ohne Bedingung auf Config bzw. Platform).</summary>
function OrEmpty(const AValues: TArray<string>): TArray<string>;
begin
  Result := AValues;
  if Length(Result) = 0 then
  begin
    Result := TArray<string>.Create('');
  end;
end;

procedure TSearchPathInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mDprojFile, mDprojText, mConfig, mPlatform, mList: string;
  mTokens: TArray<TPascalToken>;
  mLists: TArray<string>;
  mInfo: TProjectInfo;
  mOptions: TDprojOptions;
  mEntries: TArray<TSearchPathEntry>;
  mCollector: TPathCollector;
begin
  if not ReadPathSource(AContext, mTokens, mDprojFile, mDprojText) then
  begin
    Exit;
  end;
  mLists := TRuleOptions.Strings(AContext.Options, 'paths', ['DCC_UnitSearchPath', 'DCC_IncludePath',
    'DCC_ResourcePath', 'DCC_ObjPath']);
  mInfo := TDprojReader.Read(mDprojFile, mDprojText, Default(TDprojOptions));
  mCollector := TPathCollector.Create(DirectoryExists);
  try
    for mConfig in OrEmpty(mInfo.Configs) do
    begin
      for mPlatform in OrEmpty(mInfo.Platforms) do
      begin
        mOptions := Default(TDprojOptions);
        mOptions.Config := mConfig;
        mOptions.Platform := mPlatform;
        mEntries := TProjectFileModel.SearchPaths(mDprojFile, mDprojText, mOptions);
        for mList in mLists do
        begin
          mCollector.ScanList(mEntries, mList);
        end;
      end;
    end;
    ReportPaths(mCollector.Found, mDprojFile, mDprojText, mTokens, AReport);
  finally
    mCollector.Free;
  end;
end;

{ TProjectUnitOrphanRule }

/// <summary>.pas unter AFolder ohne Ordner der IDE (__history, __recovery) und versteckte (.git); nil ohne Ordner.
/// </summary>
function PasFilesUnder(AFolder: string): TArray<string>;
var
  mFile: string;
begin
  Result := nil;
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  for mFile in TDirectory.GetFiles(AFolder, '*.pas', TSearchOption.soAllDirectories) do
  begin
    if not ContainsText(mFile, '\__history\') and not ContainsText(mFile, '\__recovery\') and
      not ContainsText(ExtractRelativePath(IncludeTrailingPathDelimiter(AFolder), mFile), '\.') and
      not ExtractRelativePath(IncludeTrailingPathDelimiter(AFolder), mFile).StartsWith('.') then
    begin
      Result := Result + [mFile];
    end;
  end;
end;

constructor TProjectUnitOrphanRule.Create;
begin
  inherited Create;
  FolderFiles := PasFilesUnder;
end;

function TProjectUnitOrphanRule.Candidates(const AGraphFiles: TArray<string>; const AFolder: string): TArray<string>;
begin
  Result := Copy(AGraphFiles);
  if Assigned(FolderFiles) then
  begin
    Result := Result + FolderFiles(AFolder);
  end;
end;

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

type
  /// <summary>Gelesene .dpr und .dproj für project-unit-orphan.</summary>
  TOrphanFacts = record
    Tokens: TArray<TPascalToken>;
    Entries: TArray<TProjectEntry>;
    Dproj: TArray<TDprojReference>;
    Exclude: TArray<string>;
    Folder: string;
    Group: Boolean;
    Graph: IReachGraph;
  end;

/// <summary>False, wenn die Regel schweigt (Live, kein Programm, Projekte nicht vollständig, ohne Uses-Graph).
/// </summary>
function ReadOrphanFacts(const AContext: TRuleContext; out AFacts: TOrphanFacts): Boolean;
var
  mReason, mDprojFile, mDprojText, mMain: string;
begin
  AFacts := Default(TOrphanFacts);
  if AContext.Live or (AContext.Tree = nil) or (AContext.ProjectFiles = nil) or (AContext.FileName = '') or
    not SameText(ExtractFileExt(AContext.FileName), '.dpr') or not AContext.ProjectFiles.Complete(mReason) then
  begin
    Exit(False);
  end;
  AFacts.Tokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if not IsProgramOrLibrary(AFacts.Tokens) or
    not Supports(AContext.ProjectFiles.UsesDerived(cGraphKey, BuildGraph), IReachGraph, AFacts.Graph) then
  begin
    Exit(False);
  end;
  AFacts.Group := not SameText(TRuleOptions.Text(AContext.Options, 'scope', 'projectGroup'), 'project');
  AFacts.Exclude := TRuleOptions.Strings(AContext.Options, 'exclude', []);
  AFacts.Entries := TProjectFileModel.ReadSource(AContext.FileName, AContext.Text);
  mDprojFile := ChangeFileExt(AContext.FileName, '.dproj');
  if not AContext.ProjectFiles.ReadText(mDprojFile, mDprojText) or
    not TProjectFileModel.ReadDproj(mDprojFile, mDprojText, Default(TDprojOptions), mMain, AFacts.Dproj) then
  begin
    AFacts.Dproj := nil;
  end;
  AFacts.Folder := ExtractFilePath(ExpandFileName(AContext.FileName));
  Result := True;
end;

/// <summary>Trägt alle Dateien in AUsed ein, die das Programm erreicht oder einträgt; mit Group auch die der
/// anderen Projekte der Gruppe.</summary>
procedure CollectUsed(const AContext: TRuleContext; const AFacts: TOrphanFacts;
  const AUsed: TDictionary<string, Boolean>);
var
  mOther: TArray<TReachStart>;
  mProject: TGroupProject;
  mSource: string;
  mUnit: TReachedUnit;
begin
  mOther := nil;
  for mProject in AContext.ProjectFiles.ProjectsOf(AContext.FileName, AFacts.Group) do
  begin
    for mSource in mProject.Sources do
    begin
      if IsOwnProject(mProject, AContext.FileName) then
      begin
        AUsed.AddOrSetValue(FileKey(mSource), True);
      end
      else if AFacts.Group then
      begin
        mOther := mOther + [TReachStart.Create(ChangeFileExt(ExtractFileName(mSource), ''), mSource)];
      end;
    end;
  end;
  for mUnit in TProjectReach.Closure(AContext.ProjectFiles,
    StartsOf(TPascalUses.References(AFacts.Tokens), AFacts.Entries) + mOther, AFacts.Folder, True) do
  begin
    AUsed.AddOrSetValue(FileKey(mUnit.FileName), True);
  end;
end;

/// <summary>Ist AFile eine verwaiste .pas? ARelative ist dann ihr Pfad relativ zum Projektordner.</summary>
function IsOrphan(const AContext: TRuleContext; const AFacts: TOrphanFacts; const AFile: string;
  out ARelative: string): Boolean;
var
  mCandidate: TReachedUnit;
begin
  mCandidate := Default(TReachedUnit);
  mCandidate.UnitName := ChangeFileExt(ExtractFileName(AFile), '');
  mCandidate.FileName := AFile;
  ARelative := ExtractRelativePath(AFacts.Folder, ExpandFileName(StringReplace(AFile, '/', '\', [rfReplaceAll])));
  Result := not ListedInSource(AFacts.Entries, mCandidate) and not ListedInDproj(AFacts.Dproj, mCandidate) and
    not OrphanExcluded(AFacts.Exclude, ARelative, mCandidate.UnitName) and
    not (AFacts.Group and UsedByOtherProject(AContext.ProjectFiles, AFile, AContext.FileName));
end;

procedure TProjectUnitOrphanRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mFacts: TOrphanFacts;
  mFile, mRelative: string;
  mFound: TList<string>;
  mUsed: TDictionary<string, Boolean>;
begin
  if not ReadOrphanFacts(AContext, mFacts) then
  begin
    Exit;
  end;
  mFound := TList<string>.Create;
  mUsed := TDictionary<string, Boolean>.Create;
  try
    CollectUsed(AContext, mFacts, mUsed);
    for mFile in Candidates(mFacts.Graph.Files, mFacts.Folder) do
    begin
      if SameText(ExtractFileExt(mFile), '.pas') and TProjectReach.InFolder(mFacts.Folder, mFile) and
        not mUsed.ContainsKey(FileKey(mFile)) then
      begin
        mUsed.Add(FileKey(mFile), True);
        if IsOrphan(AContext, mFacts, mFile, mRelative) then
        begin
          mFound.Add(mRelative);
        end;
      end;
    end;
    mFound.Sort;
    for mRelative in mFound do
    begin
      AReport.Add(RangeOf(nil, mFacts.Tokens, ''), cTexts[TProjectFilesText.Orphan].Fmt([mRelative]));
    end;
  finally
    mUsed.Free;
    mFound.Free;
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
