unit Rules.Builtin.ProjectFiles;

// Prüfregeln für Projektdateien (#90, Lesemodell Atlas.Common.Projects.FileModel):
//
// - project-unit-not-listed (#3123): Eine Unit aus dem Projektordner wird vom Programm (bzw. der DLL) über uses
//   erreicht, steht aber weder in der uses-Liste der .dpr noch als DCCReference in der .dproj. Gemeldet in der
//   .dpr am uses-Eintrag, über den die Kette beginnt; die Meldung nennt die Kette (Haupt → Kunden.Daten).
//   Korrektur: Eintrag in .dpr und .dproj. Nur projektweit (nicht Live), nur mit vollständig geladenen
//   Projekten; Packages meldet schon implicit-package-import (W1033).
//
// Die Erreichbarkeits-Hülle (TProjectReach) ist für weitere Regeln der Projektdateien gedacht.

interface

uses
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

/// <summary>Meldet die Regeln der Projektdateien in ARegistry an.</summary>
procedure RegisterProjectFileRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.FileModel,
  Atlas.Common.Projects.ProjectEdits,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  TProjectFilesText = (Title, NotListed, AddFix);

const
  cTexts: array[TProjectFilesText] of TAtlasText = (
    (De: 'Erreichte Unit aus dem Projektordner fehlt in .dpr und .dproj';
     En: 'Reached unit from the project folder is missing in .dpr and .dproj'),
    (De: 'Unit %s (%s) steht nicht in der Projektdatei';
     En: 'Unit %s (%s) is not listed in the project file'),
    (De: '%s in .dpr und .dproj eintragen'; En: 'Add %s to .dpr and .dproj'));

{$SCOPEDENUMS OFF}

const
  cGraphKey = 'project-reach-graph';

type
  /// <summary>Uses-Graph nach Dateien: Kanten je Quelldatei und Datei je Unit-Name.</summary>
  IReachGraph = interface
    ['{6D2B8E41-3C7A-4F95-B0E2-9A1C5D7F3E86}']
    function TryEdges(const AFileKey: string; out AEdges: TArray<TGroupUsesEdge>): Boolean;
    function TryFileOf(const AUnitName: string; out AFileName: string): Boolean;
  end;

  TReachGraph = class(TInterfacedObject, IReachGraph)
  private
    FEdges: TDictionary<string, TArray<TGroupUsesEdge>>;
    FFiles: TDictionary<string, string>;
  public
    constructor Create(const AEdges: TArray<TGroupUsesEdge>);
    destructor Destroy; override;
    function TryEdges(const AFileKey: string; out AEdges: TArray<TGroupUsesEdge>): Boolean;
    function TryFileOf(const AUnitName: string; out AFileName: string): Boolean;
  end;

/// <summary>Schlüssel einer Datei: vollständig, mit \ und klein.</summary>
function FileKey(const AFileName: string): string;
begin
  Result := LowerCase(ExpandFileName(StringReplace(AFileName, '/', '\', [rfReplaceAll])));
end;

{ TReachGraph }

constructor TReachGraph.Create(const AEdges: TArray<TGroupUsesEdge>);
var
  mEdge: TGroupUsesEdge;
  mKey: string;
  mList: TArray<TGroupUsesEdge>;
begin
  inherited Create;
  FEdges := TDictionary<string, TArray<TGroupUsesEdge>>.Create;
  FFiles := TDictionary<string, string>.Create;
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

procedure RegisterProjectFileRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectUnitNotListedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.ProjectFiles', cTexts);

end.
