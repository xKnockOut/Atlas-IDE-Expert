unit Rules.Builtin.ProjectUnits;

// Units des Projektordners, die das Programm über uses erreicht, die aber
// weder in der .dpr (X in 'X.pas') noch als DCCReference in der .dproj stehen
// (project-unit-not-listed, #3123). Der Compiler findet sie nur über den
// Projektordner oder den Suchpfad; die IDE zeigt sie nicht in der
// Projektverwaltung. Ausgewertet wird der Uses-Graph der Projektgruppe
// (IProjectGroupFiles.UsesDerived) ab den Einträgen der .dpr, über interface-
// und implementation-uses und beliebig viele Stufen. Units, die der Index
// nicht kennt (gerade die nicht eingetragenen), liest die Regel selbst und
// sucht ihre uses wie der Compiler im Projektordner und in den Suchpfaden.
// Einträge, die der Graph kennt, aber nicht verbindet (inaktive {$IFDEF}-
// Zweige), zählen nicht. Units außerhalb des
// Projektordners (Suchpfade, Bibliothek, Packages) zählen nicht. Steht eine
// Unit nur in einer der beiden Dateien, meldet das project-files-out-of-sync.
// Nur Programme und Bibliotheken: In Packages meldet implicit-package-import.
// Nur projektweit, nicht live, und erst wenn die Gruppe vollständig indiziert
// ist.

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cProjectUnitNotListedRuleId = 'project-unit-not-listed';

type
  TProjectUnitNotListedRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

procedure RegisterProjectUnitRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.ProjectFileEdits,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Builtin.ProjectFiles;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TProjectUnitsText = (Title, NotListed, AddUnit);

const
  cTexts: array[TProjectUnitsText] of TAtlasText = (
    (De: 'Unit aus dem Projektordner wird über uses erreicht, steht aber weder in der .dpr noch in der .dproj.';
     En: 'Unit from the project folder is reached via uses but is listed neither in the .dpr nor in the .dproj.'),
    (De: '"%s" (%s) wird über %s erreicht, steht aber weder in %s noch in %s.';
     En: '"%s" (%s) is reached via %s but is listed neither in %s nor in %s.'),
    (De: '"%s" in %s und %s eintragen'; En: 'Add "%s" to %s and %s'));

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
    function SourceName: string;
    function ProjectName: string;
    function EntryFile(AEntry: Integer): string;
    function InProjectFolder(const AFileName: string): Boolean;
    function Listed(const AReached: TReachedUnit): Boolean;
    function Chain(AIndex: Integer): string;
    function FindOnDisk(const AUnitName: string): string;
    procedure VisitUnindexed(AIndex: Integer; const AEdges: TArray<TGroupUsesEdge>);
    procedure Visit(const AFileName, AUnitName: string; AParent, AEntry: Integer);
    procedure Walk;
    procedure Report(AIndex: Integer);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport; const ASource: TPackageSource;
      const AProject: TProjectInfo; const AProjectText, AProjectFile: string; const AMap: IProjectUsesMap);
    destructor Destroy; override;
    procedure Run;
  end;

/// <summary>Pfad vollständig und normalisiert in Großschreibung als Schlüssel; Prüfen einzelner Dateien gibt
/// Pfade relativ zum aktuellen Ordner.</summary>
function FileKey(const AFileName: string): string;
var
  mFileName: string;
begin
  mFileName := AFileName;
  if not TProjectPaths.IsAbsolute(mFileName) then
  begin
    mFileName := ExpandFileName(mFileName);
  end;
  Result := UpperCase(TProjectPaths.Normalize(mFileName));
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
    mKey := FileKey(mEdge.SourceFileName);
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
  FKnown.AddOrSetValue(FileKey(AFileName), True);
  mName := UpperCase(AUnitName);
  mFiles := nil;
  if FFiles.ContainsKey(mName) then
  begin
    mFiles := FFiles[mName];
  end;
  if (mFiles = nil) or not SameText(mFiles[High(mFiles)], AFileName) then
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
    if InProjectFolder(mFile) then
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
var
  mFolder, mKey: string;
begin
  mFolder := FileKey(FDirectory);
  mKey := FileKey(AFileName);
  Result := (Length(mKey) > Length(mFolder) + 1) and (Copy(mKey, 1, Length(mFolder)) = mFolder) and
    CharInSet(mKey[Length(mFolder) + 1], ['\', '/']);
end;

/// <summary>Steht in der .dpr (Pfad oder Name) oder in der .dproj (Datei oder Name)?</summary>
function TProjectUnitsCheck.Listed(const AReached: TReachedUnit): Boolean;
var
  mEntry: TPackageEntry;
  mUnit: TProjectUnit;
begin
  for mEntry in FSource.Uses_ do
  begin
    if SameText(mEntry.Name, AReached.UnitName) or ((mEntry.Path <> '') and
      (FileKey(TProjectPaths.Combine(FDirectory, mEntry.Path)) = FileKey(AReached.FileName))) then
    begin
      Exit(True);
    end;
  end;
  for mUnit in FProject.Units do
  begin
    if SameText(mUnit.Name, AReached.UnitName) or (FileKey(mUnit.FileName) = FileKey(AReached.FileName)) then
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
  if (AFileName = '') or FSeen.ContainsKey(FileKey(AFileName)) then
  begin
    Exit;
  end;
  FSeen.Add(FileKey(AFileName), True);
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
  mKnownSource := FMap.Knows(FileKey(FReached[AIndex].FileName));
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

procedure TProjectUnitsCheck.Walk;
var
  mEntry, mIndex: Integer;
  mEdge: TGroupUsesEdge;
  mEdges: TArray<TGroupUsesEdge>;
begin
  for mEntry := 0 to High(FSource.Uses_) do
  begin
    Visit(EntryFile(mEntry), FSource.Uses_[mEntry].Name, -1, mEntry);
  end;
  // Breitensuche: die kürzeste Kette je Unit.
  mIndex := 0;
  while mIndex < FReached.Count do
  begin
    mEdges := FMap.Outgoing(FileKey(FReached[mIndex].FileName));
    for mEdge in mEdges do
    begin
      Visit(mEdge.TargetFileName, mEdge.TargetUnit, mIndex, FReached[mIndex].Entry);
    end;
    VisitUnindexed(mIndex, mEdges);
    Inc(mIndex);
  end;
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
    mOther.FileName := FProjectFile;
    mOther.Edits := [mReferenceEdit];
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

procedure TProjectUnitNotListedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSource: TPackageSource;
  mProjectText, mProjectFile, mReason: string;
  mProject: TProjectInfo;
  mMap: IProjectUsesMap;
  mCheck: TProjectUnitsCheck;
begin
  if AContext.Live or (AContext.ProjectFiles = nil) or not AContext.ProjectFiles.Complete(mReason) or
    not ReadProjectFiles(AContext, mSource, mProjectText, mProjectFile, mProject) or not mSource.IsProgram then
  begin
    Exit;
  end;
  mMap := UsesMap(AContext);
  if mMap = nil then
  begin
    Exit;
  end;
  mCheck := TProjectUnitsCheck.Create(AContext, AReport, mSource, mProject, mProjectText, mProjectFile, mMap);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterProjectUnitRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectUnitNotListedRule.Create);
end;

end.
