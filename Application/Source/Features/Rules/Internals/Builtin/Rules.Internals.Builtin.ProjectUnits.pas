/// <summary>Units des Projektordners, die nicht eingetragen oder verwaist sind.</summary>
/// <remarks>
/// Units des Projektordners, die das Programm über uses erreicht, die aber
/// weder in der .dpr (X in 'X.pas') noch als DCCReference in der .dproj stehen
/// (project-unit-not-listed, #3123). Der Compiler findet sie nur über den
/// Projektordner oder den Suchpfad; die IDE zeigt sie nicht in der
/// Projektverwaltung. Ausgewertet wird der Uses-Graph der Projektgruppe
/// (IProjectGroupFiles.UsesDerived) ab den Einträgen der .dpr, über interface-
/// und implementation-uses und beliebig viele Stufen. Units, die der Index
/// nicht kennt (gerade die nicht eingetragenen), liest die Regel selbst und
/// sucht ihre uses wie der Compiler im Projektordner und in den Suchpfaden.
/// Einträge, die der Graph kennt, aber nicht verbindet (inaktive {$IFDEF}-
/// Zweige), zählen nicht. Units außerhalb des
/// Projektordners (Suchpfade, Bibliothek, Packages) zählen nicht. Steht eine
/// Unit nur in einer der beiden Dateien, meldet das project-files-out-of-sync.
/// Nur Programme und Bibliotheken: In Packages meldet implicit-package-import.
/// Dazu .pas im Projektordner, die weder eingetragen noch erreicht sind
/// (project-unit-orphan, #3124, Standard aus): erreicht zählt mit scope
/// projectGroup auch von den Quelltexten der anderen Projekte der Gruppe aus.
/// Beide nur projektweit, nicht live, und erst wenn die Gruppe vollständig
/// indiziert ist. Dieselbe Suche liefert EntriesReaching für sbom-component-
/// incomplete (#3614) und component-known-vulnerability (#3616): zu jedem
/// Ordner den ersten Eintrag der .dpr, über den das Programm eine Unit des
/// Ordners erreicht (auch Bibliotheken außerhalb des Projektordners). EntriesUsing nimmt nur Einträge, die selbst eine Unit des
/// Ordners nennen, OutgoingUses liefert die uses-Einträge einer Unit aus dem
/// Uses-Graphen (license-not-allowed und license-review, #3615).
/// </remarks>
unit Rules.Internals.Builtin.ProjectUnits;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Projects.PackageReader,
  Rules.Contract,
  Rules.Internals.Registry;

const
  cProjectUnitNotListedRuleId = 'project-unit-not-listed';
  cProjectUnitOrphanRuleId = 'project-unit-orphan';

type
  TProjectUnitNotListedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TProjectUnitOrphanRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt die Regeln TProjectUnitNotListedRule und TProjectUnitOrphanRule in ARegistry ein.</summary>
procedure RegisterProjectUnitRules(ARegistry: TRuleRegistry);

/// <summary>Zu jedem Ordner aus AFolders der erste Eintrag der .dpr (Index in ASource.Uses_), über den das
/// Programm eine Datei des Ordners erreicht (kürzeste Kette über uses, bei Gleichstand der erste Eintrag); -1,
/// wenn keine. Statt eines Ordners darf es eine einzelne Datei sein (#3616); '' gibt -1. AFolders wird erst gefragt, wenn die Prüfung läuft. False, wenn sie schweigt (live, Gruppe nicht
/// fertig indiziert, kein Programm, keine .dproj oder kein Uses-Graph).</summary>
function EntriesReaching(const AContext: TRuleContext; const AFolders: TFunc<TArray<string>>;
  out ASource: TPackageSource; out AEntries: TArray<Integer>): Boolean;

/// <summary>Wie EntriesReaching, aber nur Einträge der .dpr, die selbst eine Datei des Ordners nennen (nicht über
/// andere Units).</summary>
function EntriesUsing(const AContext: TRuleContext; const AFolders: TFunc<TArray<string>>;
  out ASource: TPackageSource; out AEntries: TArray<Integer>): Boolean;

/// <summary>Die uses-Einträge der Datei AFileName im Uses-Graphen der Gruppe: je Eintrag die Unit und die Datei, zu
/// der er führt. False, wenn die Prüfung schweigt (live, Gruppe nicht fertig indiziert, kein Uses-Graph oder der
/// Graph kennt die Datei nicht).</summary>
function OutgoingUses(const AContext: TRuleContext; const AFileName: string;
  out AEdges: TArray<TGroupUsesEdge>): Boolean;

/// <summary>Liegt die Datei AFileName in AFolder oder darunter (ohne Groß-/Kleinschreibung)?</summary>
function FileInFolder(const AFileName, AFolder: string): Boolean;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Glob,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.ProjectFileEdits,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.Builtin.ProjectFiles,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TProjectUnitsText = (Title, NotListed, AddUnit, OrphanTitle, Orphan);

const
  cTexts: array[TProjectUnitsText] of TAtlasText = (
    (De: 'Unit aus dem Projektordner wird über uses erreicht, steht aber weder in der .dpr noch in der .dproj.';
     En: 'Unit from the project folder is reached via uses but is listed neither in the .dpr nor in the .dproj.'),
    (De: '"%s" (%s) wird über %s erreicht, steht aber weder in %s noch in %s.';
     En: '"%s" (%s) is reached via %s but is listed neither in %s nor in %s.'),
    (De: '"%s" in %s und %s eintragen'; En: 'Add "%s" to %s and %s'),
    (De: 'Unit im Projektordner wird nicht verwendet und steht weder in der .dpr noch in der .dproj.';
     En: 'Unit in the project folder is not used and is listed neither in the .dpr nor in the .dproj.'),
    (De: '"%s" im Projektordner wird nicht erreicht und steht weder in %s noch in %s.';
     En: '"%s" in the project folder is not reached and is listed neither in %s nor in %s.'));

{$SCOPEDENUMS OFF}

type
  /// <summary>uses-Einträge des Graphen je Quelldatei, einmal je Stand des Graphen.</summary>
  IProjectUsesMap = interface
    ['{5B0E8C61-2F4D-4A7B-9E13-7C6D2A9F0B84}']
    /// <summary>Einträge der Datei AFileName (normalisiert, Großschreibung); nil ohne.</summary>
    function Outgoing(const AKey: string): TArray<TGroupUsesEdge>;
    /// <summary>Dateien der Unit AUnitName (ohne Groß-/Kleinschreibung); nil, wenn der Graph sie nicht kennt.
    /// </summary>
    function FilesOf(const AUnitName: string): TArray<string>;
    /// <summary>Kennt der Graph die Datei (Schlüssel wie bei Outgoing)?</summary>
    function Knows(const AKey: string): Boolean;
  end;

  TProjectUsesMap = class(TInterfacedObject, IProjectUsesMap)
  private
    FOutgoing: TDictionary<string, TArray<TGroupUsesEdge>>;
    FFiles: TDictionary<string, TArray<string>>;
    FKnown: TDictionary<string, Boolean>;
    procedure AddFile(const AUnitName, AFileName: string);
  public
    constructor Create(const AEdges: TArray<TGroupUsesEdge>);
    destructor Destroy; override;
    function Outgoing(const AKey: string): TArray<TGroupUsesEdge>;
    function FilesOf(const AUnitName: string): TArray<string>;
    function Knows(const AKey: string): Boolean;
  end;

  /// <summary>Ein Knoten der Breitensuche: Datei, Unit und Herkunft für die Kette der Meldung.</summary>
  TReachedUnit = record
    FileName: string;
    UnitName: string;
    /// <summary>Index des Vorgängers in der Liste; -1 bei einem Eintrag der .dpr.</summary>
    Parent: Integer;
    /// <summary>Eintrag der .dpr, von dem die Kette ausgeht.</summary>
    Entry: Integer;
  end;

  /// <summary>Ein Lauf von project-unit-not-listed über die .dpr des Kontexts.</summary>
  TProjectUnitsCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FSource: TPackageSource;
    FProject: TProjectInfo;
    FProjectText: string;
    FProjectFile: string;
    FDirectory: string;
    FMap: IProjectUsesMap;
    FReached: TList<TReachedUnit>;
    FSeen: TDictionary<string, Boolean>;
    /// <summary>Gefundene Datei je Unit-Name (Großschreibung) bei der Suche wie der Compiler; '' = keine.</summary>
    FFound: TDictionary<string, string>;
    /// <summary>Nächster Knoten der Breitensuche.</summary>
    FNext: Integer;
    FIgnore: TArray<string>;
    /// <summary>Einträge der .dpr ohne Pfad auch aus anderen Ordnern als dem Projektordner (Bibliotheken).</summary>
    FAnyFolder: Boolean;
    function SourceName: string;
    function ProjectName: string;
    function EntryFile(AEntry: Integer): string;
    function InProjectFolder(const AFileName: string): Boolean;
    /// <summary>Ist AFileName die Datei APlace oder liegt sie im Ordner APlace? False bei APlace ''.</summary>
    function AtPlace(const AFileName, APlace: string): Boolean;
    function Listed(const AReached: TReachedUnit): Boolean;
    function Chain(AIndex: Integer): string;
    function FindOnDisk(const AUnitName: string): string;
    procedure VisitUnindexed(AIndex: Integer; const AEdges: TArray<TGroupUsesEdge>);
    procedure Visit(const AFileName, AUnitName: string; AParent, AEntry: Integer);
    procedure Expand;
    procedure Walk;
    procedure Report(AIndex: Integer);
    function ListedFile(const AFileName, AUnitName: string): Boolean;
    procedure ReportOrphans;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport; const ASource: TPackageSource;
      const AProject: TProjectInfo; const AProjectText, AProjectFile: string; const AMap: IProjectUsesMap);
    destructor Destroy; override;
    procedure Run;
    /// <summary>project-unit-orphan: erreicht ab den Einträgen von .dpr und .dproj, mit AWholeGroup auch ab den
    /// Quelltexten aller Projekte der Gruppe; AIgnore sind Globs relativ zum Projektordner.</summary>
    procedure RunOrphans(AWholeGroup: Boolean; const AIgnore: TArray<string>);
    /// <summary>Zu jedem Ordner der erste Eintrag der .dpr, der eine seiner Dateien erreicht, mit ADirect nur einer,
    /// der sie selbst nennt; -1 ohne.</summary>
    function EntriesReaching(const AFolders: TArray<string>; ADirect: Boolean): TArray<Integer>;
    property Source: TPackageSource read FSource;
  end;

/// <summary>Schlüssel (TProjectPaths.KeyOf) des vollständigen Pfads; Prüfen einzelner Dateien gibt
/// Pfade relativ zum aktuellen Ordner.</summary>
function AbsoluteKey(const AFileName: string): string;
var
  mFileName: string;
begin
  mFileName := AFileName;
  if not TProjectPaths.IsAbsolute(mFileName) then
  begin
    mFileName := ExpandFileName(mFileName);
  end;
  Result := TProjectPaths.KeyOf(mFileName);
end;

function FileInFolder(const AFileName, AFolder: string): Boolean;
begin
  Result := TPathKeys.IsInside(AbsoluteKey(AFileName), AbsoluteKey(AFolder));
end;

{ TProjectUsesMap }

constructor TProjectUsesMap.Create(const AEdges: TArray<TGroupUsesEdge>);
var
  mEdge: TGroupUsesEdge;
  mKey: string;
  mList: TArray<TGroupUsesEdge>;
begin
  inherited Create;
  FOutgoing := TDictionary<string, TArray<TGroupUsesEdge>>.Create;
  FFiles := TDictionary<string, TArray<string>>.Create;
  FKnown := TDictionary<string, Boolean>.Create;
  for mEdge in AEdges do
  begin
    mKey := AbsoluteKey(mEdge.SourceFileName);
    mList := nil;
    if FOutgoing.ContainsKey(mKey) then
    begin
      mList := FOutgoing[mKey];
    end;
    FOutgoing.AddOrSetValue(mKey, mList + [mEdge]);
    AddFile(mEdge.SourceUnit, mEdge.SourceFileName);
    AddFile(mEdge.TargetUnit, mEdge.TargetFileName);
  end;
end;

destructor TProjectUsesMap.Destroy;
begin
  FKnown.Free;
  FFiles.Free;
  FOutgoing.Free;
  inherited;
end;

procedure TProjectUsesMap.AddFile(const AUnitName, AFileName: string);
var
  mName: string;
  mFiles: TArray<string>;
begin
  if (AUnitName = '') or (AFileName = '') then
  begin
    Exit;
  end;
  FKnown.AddOrSetValue(AbsoluteKey(AFileName), True);
  mName := UpperCase(AUnitName);
  mFiles := nil;
  if FFiles.ContainsKey(mName) then
  begin
    mFiles := FFiles[mName];
  end;
  if (mFiles = nil) or not TPathKeys.Same(mFiles[High(mFiles)], AFileName) then
  begin
    FFiles.AddOrSetValue(mName, mFiles + [AFileName]);
  end;
end;

function TProjectUsesMap.Outgoing(const AKey: string): TArray<TGroupUsesEdge>;
begin
  Result := nil;
  if FOutgoing.ContainsKey(AKey) then
  begin
    Result := FOutgoing[AKey];
  end;
end;

function TProjectUsesMap.FilesOf(const AUnitName: string): TArray<string>;
begin
  Result := nil;
  if FFiles.ContainsKey(UpperCase(AUnitName)) then
  begin
    Result := FFiles[UpperCase(AUnitName)];
  end;
end;

function TProjectUsesMap.Knows(const AKey: string): Boolean;
begin
  Result := FKnown.ContainsKey(AKey);
end;

{ TProjectUnitsCheck }

constructor TProjectUnitsCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport;
  const ASource: TPackageSource; const AProject: TProjectInfo; const AProjectText, AProjectFile: string;
  const AMap: IProjectUsesMap);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FSource := ASource;
  FProject := AProject;
  FProjectText := AProjectText;
  FProjectFile := AProjectFile;
  FDirectory := TProjectPaths.DirectoryOf(AContext.FileName);
  FMap := AMap;
  FReached := TList<TReachedUnit>.Create;
  FSeen := TDictionary<string, Boolean>.Create;
  FFound := TDictionary<string, string>.Create;
end;

destructor TProjectUnitsCheck.Destroy;
begin
  FFound.Free;
  FSeen.Free;
  FReached.Free;
  inherited;
end;

function TProjectUnitsCheck.SourceName: string;
begin
  Result := TProjectPaths.BaseName(FContext.FileName) + TProjectPaths.Extension(FContext.FileName);
end;

function TProjectUnitsCheck.ProjectName: string;
begin
  Result := TProjectPaths.BaseName(FProjectFile) + '.dproj';
end;

/// <summary>Datei des Eintrags AEntry der .dpr: mit Pfad dieser, sonst die einzige Datei des Namens im
/// Projektordner, die der Graph kennt; '' ohne.</summary>
function TProjectUnitsCheck.EntryFile(AEntry: Integer): string;
var
  mFile: string;
begin
  if FSource.Uses_[AEntry].Path <> '' then
  begin
    Exit(TProjectPaths.Combine(FDirectory, FSource.Uses_[AEntry].Path));
  end;
  Result := '';
  for mFile in FMap.FilesOf(FSource.Uses_[AEntry].Name) do
  begin
    if FAnyFolder or InProjectFolder(mFile) then
    begin
      if Result <> '' then
      begin
        Exit('');
      end;
      Result := mFile;
    end;
  end;
end;

function TProjectUnitsCheck.InProjectFolder(const AFileName: string): Boolean;
begin
  Result := FileInFolder(AFileName, FDirectory);
end;

function TProjectUnitsCheck.AtPlace(const AFileName, APlace: string): Boolean;
begin
  Result := (APlace <> '') and (FileInFolder(AFileName, APlace) or (AbsoluteKey(AFileName) = AbsoluteKey(APlace)));
end;

function TProjectUnitsCheck.Listed(const AReached: TReachedUnit): Boolean;
begin
  Result := ListedFile(AReached.FileName, AReached.UnitName);
end;

/// <summary>Steht in der .dpr (Pfad oder Name) oder in der .dproj (Datei oder Name)?</summary>
function TProjectUnitsCheck.ListedFile(const AFileName, AUnitName: string): Boolean;
var
  mEntry: TPackageEntry;
  mUnit: TProjectUnit;
begin
  for mEntry in FSource.Uses_ do
  begin
    if SameText(mEntry.Name, AUnitName) or ((mEntry.Path <> '') and
      (AbsoluteKey(TProjectPaths.Combine(FDirectory, mEntry.Path)) = AbsoluteKey(AFileName))) then
    begin
      Exit(True);
    end;
  end;
  for mUnit in FProject.Units do
  begin
    if SameText(mUnit.Name, AUnitName) or (AbsoluteKey(mUnit.FileName) = AbsoluteKey(AFileName)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Kette vom Eintrag der .dpr bis zur Unit, z. B. "Haupt → Kunden.Daten".</summary>
function TProjectUnitsCheck.Chain(AIndex: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := AIndex;
  while mIndex >= 0 do
  begin
    if Result = '' then
    begin
      Result := FReached[mIndex].UnitName;
    end
    else
    begin
      Result := FReached[mIndex].UnitName + ' → ' + Result;
    end;
    mIndex := FReached[mIndex].Parent;
  end;
end;

procedure TProjectUnitsCheck.Visit(const AFileName, AUnitName: string; AParent, AEntry: Integer);
var
  mReached: TReachedUnit;
begin
  if (AFileName = '') or FSeen.ContainsKey(AbsoluteKey(AFileName)) then
  begin
    Exit;
  end;
  FSeen.Add(AbsoluteKey(AFileName), True);
  mReached.FileName := AFileName;
  mReached.UnitName := AUnitName;
  mReached.Parent := AParent;
  mReached.Entry := AEntry;
  FReached.Add(mReached);
end;

/// <summary>Datei der Unit wie beim Compiler für Units ohne Eintrag: Projektordner, dann die Suchpfade der
/// .dproj; '' ohne.</summary>
function TProjectUnitsCheck.FindOnDisk(const AUnitName: string): string;
var
  mFolder, mCandidate: string;
begin
  if FFound.TryGetValue(UpperCase(AUnitName), Result) then
  begin
    Exit;
  end;
  Result := '';
  if Assigned(FContext.FileExists) then
  begin
    for mFolder in TArray<string>.Create(FDirectory) + FProject.SearchPaths do
    begin
      mCandidate := TProjectPaths.Combine(mFolder, AUnitName + '.pas');
      if FContext.FileExists(mCandidate) then
      begin
        Result := mCandidate;
        Break;
      end;
    end;
  end;
  FFound.Add(UpperCase(AUnitName), Result);
end;

/// <summary>uses der Unit AIndex aus ihrem Text, soweit der Graph sie nicht kennt: Units, die nicht im Index
/// stehen, haben dort weder Kanten noch Namen.</summary>
procedure TProjectUnitsCheck.VisitUnindexed(AIndex: Integer; const AEdges: TArray<TGroupUsesEdge>);
var
  mText: string;
  mReference: TUsesReference;
  mEdge: TGroupUsesEdge;
  mCovered, mKnownSource: Boolean;
begin
  if not InProjectFolder(FReached[AIndex].FileName) or
    not FContext.ProjectFiles.ReadText(FReached[AIndex].FileName, mText) then
  begin
    Exit;
  end;
  mKnownSource := FMap.Knows(AbsoluteKey(FReached[AIndex].FileName));
  for mReference in TPascalUses.References(TPascalLexer.Tokenize(mText)) do
  begin
    if mReference.List <> TUsesListKind.UsesList then
    begin
      Continue;
    end;
    mCovered := False;
    for mEdge in AEdges do
    begin
      mCovered := mCovered or SameText(mEdge.TargetUnit, mReference.Name);
    end;
    // Kennt der Graph Quelle und Ziel ohne Kante, ist der Eintrag inaktiv ({$IFDEF}).
    if not mCovered and not (mKnownSource and (FMap.FilesOf(mReference.Name) <> nil)) then
    begin
      Visit(FindOnDisk(mReference.Name), mReference.Name, AIndex, FReached[AIndex].Entry);
    end;
  end;
end;

/// <summary>Breitensuche ab FNext bis zum Ende der Liste: die kürzeste Kette je Unit.</summary>
procedure TProjectUnitsCheck.Expand;
var
  mEdge: TGroupUsesEdge;
  mEdges: TArray<TGroupUsesEdge>;
begin
  while FNext < FReached.Count do
  begin
    mEdges := FMap.Outgoing(AbsoluteKey(FReached[FNext].FileName));
    for mEdge in mEdges do
    begin
      Visit(mEdge.TargetFileName, mEdge.TargetUnit, FNext, FReached[FNext].Entry);
    end;
    VisitUnindexed(FNext, mEdges);
    Inc(FNext);
  end;
end;

procedure TProjectUnitsCheck.Walk;
var
  mEntry: Integer;
begin
  for mEntry := 0 to High(FSource.Uses_) do
  begin
    Visit(EntryFile(mEntry), FSource.Uses_[mEntry].Name, -1, mEntry);
  end;
  Expand;
end;

procedure TProjectUnitsCheck.Report(AIndex: Integer);
var
  mReached: TReachedUnit;
  mPath: string;
  mUsesEdit, mReferenceEdit: TTextEdit;
  mFix: TRuleFix;
  mOther: TRuleFileEdits;
  mMessage: string;
begin
  mReached := FReached[AIndex];
  mPath := TProjectPaths.RelativeTo(FDirectory, mReached.FileName);
  mMessage := cTexts[TProjectUnitsText.NotListed].Fmt([mReached.UnitName, mPath, Chain(AIndex), SourceName,
    ProjectName]);
  if TProjectFileEdits.UsesEntryEdit(FContext.Text, mReached.UnitName, mPath, '', mUsesEdit) and
    TProjectFileEdits.ReferenceEdit(FProjectText, mPath, '', '', mReferenceEdit) then
  begin
    mFix := TRuleFix.Create(cTexts[TProjectUnitsText.AddUnit].Fmt([mReached.UnitName, SourceName, ProjectName]),
      [mUsesEdit]);
    mOther := Default(TRuleFileEdits);
    mOther.FileName := FProjectFile;
    mOther.Edits := [mReferenceEdit];
    mOther.BaseText := FProjectText;
    mFix.OtherFiles := [mOther];
    FReport.Add(FSource.Uses_[mReached.Entry].Range, mMessage, [mFix]);
  end
  else
  begin
    FReport.Add(FSource.Uses_[mReached.Entry].Range, mMessage);
  end;
end;

procedure TProjectUnitsCheck.Run;
var
  mIndex: Integer;
begin
  Walk;
  for mIndex := 0 to FReached.Count - 1 do
  begin
    // Die Einträge der .dpr selbst stehen dort; ob sie auch in der .dproj stehen, prüft project-files-out-of-sync.
    if (FReached[mIndex].Parent >= 0) and InProjectFolder(FReached[mIndex].FileName) and
      not Listed(FReached[mIndex]) then
    begin
      Report(mIndex);
    end;
  end;
end;

procedure TProjectUnitsCheck.ReportOrphans;
var
  mFile, mPath, mPattern: string;
  mIgnored: Boolean;
begin
  for mFile in FContext.ListUnits(FDirectory) do
  begin
    if FSeen.ContainsKey(AbsoluteKey(mFile)) or ListedFile(mFile, TProjectPaths.BaseName(mFile)) then
    begin
      Continue;
    end;
    mPath := TProjectPaths.RelativeTo(FDirectory, mFile);
    mIgnored := False;
    for mPattern in FIgnore do
    begin
      mIgnored := mIgnored or TTextGlob.Matches(mPattern, mPath);
    end;
    if not mIgnored then
    begin
      FReport.Add(FSource.NameRange, cTexts[TProjectUnitsText.Orphan].Fmt([mPath, SourceName, ProjectName]));
    end;
  end;
end;

procedure TProjectUnitsCheck.RunOrphans(AWholeGroup: Boolean; const AIgnore: TArray<string>);
var
  mUnit: TProjectUnit;
  mProject: TGroupProject;
  mFile: string;
begin
  FIgnore := AIgnore;
  Walk;
  for mUnit in FProject.Units do
  begin
    Visit(mUnit.FileName, mUnit.Name, -1, -1);
  end;
  if AWholeGroup then
  begin
    for mProject in FContext.ProjectFiles.ProjectsOf('', True) do
    begin
      for mFile in mProject.Sources do
      begin
        Visit(mFile, TProjectPaths.BaseName(mFile), -1, -1);
      end;
    end;
  end;
  Expand;
  ReportOrphans;
end;

function TProjectUnitsCheck.EntriesReaching(const AFolders: TArray<string>; ADirect: Boolean): TArray<Integer>;
var
  mReached: TReachedUnit;
  mIndex: Integer;
begin
  FAnyFolder := True;
  Walk;
  SetLength(Result, Length(AFolders));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := -1;
  end;
  for mReached in FReached do
  begin
    for mIndex := 0 to High(AFolders) do
    begin
      if ((Result[mIndex] < 0) or (mReached.Entry < Result[mIndex])) and (not ADirect or (mReached.Parent < 0)) and
        AtPlace(mReached.FileName, AFolders[mIndex]) then
      begin
        Result[mIndex] := mReached.Entry;
      end;
    end;
  end;
end;

{ TProjectUnitNotListedRule }

function TProjectUnitNotListedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cProjectUnitNotListedRuleId, TRuleSeverity.Warning,
    cTexts[TProjectUnitsText.Title].Text);
end;

function UsesMap(const AContext: TRuleContext): IProjectUsesMap;
begin
  Supports(AContext.ProjectFiles.UsesDerived(cProjectUnitNotListedRuleId,
    function(const AEdges: TArray<TGroupUsesEdge>): IInterface
    begin
      Result := TProjectUsesMap.Create(AEdges);
    end), IProjectUsesMap, Result);
end;

/// <summary>Lauf für beide Regeln; nil, wenn sie schweigen (live, Gruppe nicht fertig, kein Programm, keine
/// .dproj oder kein Uses-Graph).</summary>
function CreateCheck(const AContext: TRuleContext; const AReport: IRuleReport): TProjectUnitsCheck;
var
  mSource: TPackageSource;
  mProjectText, mProjectFile, mReason: string;
  mProject: TProjectInfo;
  mMap: IProjectUsesMap;
begin
  Result := nil;
  if AContext.Live or (AContext.ProjectFiles = nil) or not AContext.ProjectFiles.Complete(mReason) or
    not ReadProjectFiles(AContext, mSource, mProjectText, mProjectFile, mProject) or not mSource.IsProgram then
  begin
    Exit;
  end;
  mMap := UsesMap(AContext);
  if mMap <> nil then
  begin
    Result := TProjectUnitsCheck.Create(AContext, AReport, mSource, mProject, mProjectText, mProjectFile, mMap);
  end;
end;

procedure TProjectUnitNotListedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TProjectUnitsCheck;
begin
  mCheck := CreateCheck(AContext, AReport);
  if mCheck = nil then
  begin
    Exit;
  end;
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

{ TProjectUnitOrphanRule }

function TProjectUnitOrphanRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cProjectUnitOrphanRuleId, TRuleSeverity.Hint,
    cTexts[TProjectUnitsText.OrphanTitle].Text);
end;

procedure TProjectUnitOrphanRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TProjectUnitsCheck;
begin
  if not Assigned(AContext.ListUnits) then
  begin
    Exit;
  end;
  mCheck := CreateCheck(AContext, AReport);
  if mCheck = nil then
  begin
    Exit;
  end;
  try
    mCheck.RunOrphans(not SameText(TRuleOptions.Text(AContext.Options, 'scope', 'projectGroup'), 'project'),
      TRuleOptions.Strings(AContext.Options, 'ignore', nil));
  finally
    mCheck.Free;
  end;
end;

procedure RegisterProjectUnitRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectUnitNotListedRule.Create);
  ARegistry.Register(TProjectUnitOrphanRule.Create);
end;

/// <summary>EntriesReaching und EntriesUsing: der Lauf über die .dpr des Kontexts; False, wenn er schweigt.</summary>
function FirstEntries(const AContext: TRuleContext; const AFolders: TFunc<TArray<string>>; ADirect: Boolean;
  out ASource: TPackageSource; out AEntries: TArray<Integer>): Boolean;
var
  mCheck: TProjectUnitsCheck;
begin
  AEntries := nil;
  mCheck := CreateCheck(AContext, nil);
  Result := mCheck <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    AEntries := mCheck.EntriesReaching(AFolders(), ADirect);
    ASource := mCheck.Source;
  finally
    mCheck.Free;
  end;
end;

function EntriesReaching(const AContext: TRuleContext; const AFolders: TFunc<TArray<string>>;
  out ASource: TPackageSource; out AEntries: TArray<Integer>): Boolean;
begin
  Result := FirstEntries(AContext, AFolders, False, ASource, AEntries);
end;

function EntriesUsing(const AContext: TRuleContext; const AFolders: TFunc<TArray<string>>;
  out ASource: TPackageSource; out AEntries: TArray<Integer>): Boolean;
begin
  Result := FirstEntries(AContext, AFolders, True, ASource, AEntries);
end;

function OutgoingUses(const AContext: TRuleContext; const AFileName: string;
  out AEdges: TArray<TGroupUsesEdge>): Boolean;
var
  mReason: string;
  mMap: IProjectUsesMap;
begin
  AEdges := nil;
  Result := False;
  if AContext.Live or (AContext.ProjectFiles = nil) or not AContext.ProjectFiles.Complete(mReason) then
  begin
    Exit;
  end;
  mMap := UsesMap(AContext);
  Result := (mMap <> nil) and mMap.Knows(AbsoluteKey(AFileName));
  if Result then
  begin
    AEdges := mMap.Outgoing(AbsoluteKey(AFileName));
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.ProjectUnits', cTexts);

end.
