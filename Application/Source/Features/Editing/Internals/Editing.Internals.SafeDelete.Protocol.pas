/// <summary>„Sicher löschen“ über das Protokoll: Code-Aktion auf Symbolen und die Befehle dazu.</summary>
/// <remarks>
/// „Sicher löschen“ über das Protokoll (#716):
///   - Code-Aktion „Methode „Run“ sicher löschen …“ auf jedem Symbol, das
///     TSafeDelete kennt, nur mit refactoring.safeDelete. Sie trägt den
///     Client-Befehl atlas.safeDelete mit [uri, position]; dasselbe startet
///     Alt+Entf im Editor.
///   - Befehl atlas.server.safeDelete.prepare mit [uri, position]: Was gelöscht
///     würde und was dagegen spricht. Verwendungen im Projekt (Referenzsuche
///     #29 ohne die eigenen Zeilen), in den Formularen der Unit (Ereignisse,
///     Komponenten, gesetzte Properties), Interface-Implementierungen und bei
///     einer Unit die Units, die noch Symbole aus ihr benutzen. Dazu die
///     Überschreibungen einer virtuellen Methode in Nachfahren, Folgeschritte
///     (private Mitglieder, die nur das Gelöschte benutzte, Getter und Setter
///     einer Property, uses-Einträge, die danach unbenutzt sind) und Hinweise
///     (published, override).
///   - Befehl atlas.server.safeDelete mit [uri, position, {"overrides",
///     "cascade", "force"}]: WorkspaceEdit mit Änderungsanmerkung. Mit
///     Verwendungen nur mit force; Überschreibungen ohne "overrides" zählen
///     als Verwendung. Eine Unit verschwindet samt Formular als Dateioperation,
///     ihre uses-Einträge in anderen Units fallen weg; aus .dpr, .dpk und .dproj
///     trägt sie das Plugin aus.
/// Statt der Position nehmen beide Befehle auch eine Liste von Positionen
/// (#2578, Mehrfachauswahl in der Gliederung): Mitglieder derselben Klasse in
/// einem Durchgang. Verwendungen untereinander zählen dann nicht, Folgeschritte
/// gelten für alle zusammen, je Datei ein Schritt.
/// Hier stehen nur Befehle und JSON; was wegfällt und was dagegen spricht, ermittelt TSafeDeletePlan.</remarks>
unit Editing.Internals.SafeDelete.Protocol;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.SafeDelete,
  Editing.Internals.SafeDelete.Plan;

type
  TSafeDeleteProtocol = class
  public const
    cClientCommand = 'atlas.safeDelete';
    cPrepareCommand = 'atlas.server.safeDelete.prepare';
    cApplyCommand = 'atlas.server.safeDelete';
    cKind = 'refactor';
    cAnnotationId = 'safeDelete';
  public
    /// <summary>Position ({"line", "character"}) oder Liste davon (#2578).</summary>
    class function ReadPositions(AValue: TJSONValue): TArray<TTextPosition>; static;
    /// <summary>Code-Aktion an APosition; nil, wenn abgeschaltet oder dort nichts zu löschen ist. Der Aufrufer
    /// übernimmt die Objekte.</summary>
    class function Actions(AEnabled: Boolean; ATree: TSyntaxTree; const AText, AUri: string;
      const APosition: TTextPosition): TArray<TJSONObject>; static;
    /// <summary>{"kind", "name", "title", "usages": [{"file", "line", "character", "text", "kind"}],
    /// "overrides": [...], "cascade": [...], "usesFiles": n, "warnings": [...]}; EJsonRpcError, wenn dort nichts zu
    /// löschen ist. Mehrere Positionen: Mitglieder derselben Klasse, "name" nennt alle. Der Aufrufer übernimmt das
    /// Objekt.</summary>
    class function Prepare(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const APositions: TArray<TTextPosition>; const AContext: TSafeDeleteContext): TJSONObject; static;
    /// <summary>{"edit": WorkspaceEdit, "warnings": [...], "deleted": n, "edits": n, "files": n}; EJsonRpcError
    /// bei Verwendungen ohne AContext.Choices.Force oder wenn das Ergebnis nicht parst. Der Aufrufer übernimmt
    /// das Objekt.</summary>
    class function Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const APositions: TArray<TTextPosition>; const AContext: TSafeDeleteContext): TJSONObject; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Semantics.InlineAccessor,
  Atlas.Common.Pascal.MemberTransfer,
  Atlas.Common.JsonRpc.Positions,
  Editing.Internals.WorkspaceChanges,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSafeDeleteProtocolText = (Overrides, SafeDelete, IsStillUsed, DeletedDespiteUses, SymbolsFiles, MembersOf);

const
  cTexts: array[TSafeDeleteProtocolText] of TAtlasText = (
    (De: '%s:%d überschreibt %s'; En: '%s:%d overrides %s'),
    (De: 'Sicher löschen'; En: 'Safe delete'),
    (De: '%s wird noch verwendet: %s'; En: '%s is still used: %s'),
    (De: 'Trotz %d Verwendungen gelöscht.'; En: 'Deleted despite %d uses.'),
    (De: '%d Symbole, %d Dateien'; En: '%d symbols, %d files'),
    (De: '%d Mitglieder von %s sicher löschen'; En: 'Safely delete %d members of %s'));

{$SCOPEDENUMS OFF}

{ TSafeDeleteProtocol }

class function TSafeDeleteProtocol.ReadPositions(AValue: TJSONValue): TArray<TTextPosition>;
var
  mItem: TJSONValue;
begin
  if not (AValue is TJSONArray) then
  begin
    Result := [TLspPositions.ReadPosition(AValue)];
    Exit;
  end;
  Result := nil;
  for mItem in TJSONArray(AValue) do
  begin
    Result := Result + [TLspPositions.ReadPosition(mItem)];
  end;
end;

class function TSafeDeleteProtocol.Actions(AEnabled: Boolean; ATree: TSyntaxTree; const AText, AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mTarget: TSafeDeleteTarget;
  mReason, mTitle: string;
  mArguments: TJSONArray;
  mCommand, mAction: TJSONObject;
begin
  Result := nil;
  if not AEnabled or (ATree = nil) or not TSafeDelete.Find(ATree, AText, APosition, mTarget, mReason) then
  begin
    Exit;
  end;
  mTitle := TSafeDelete.Title(mTarget);
  mArguments := TJSONArray.Create;
  mArguments.Add(AUri);
  mArguments.AddElement(TLspPositions.PositionToJson(APosition));
  mCommand := TJSONObject.Create;
  mCommand.AddPair('title', mTitle);
  mCommand.AddPair('command', cClientCommand);
  mCommand.AddPair('arguments', mArguments);
  mAction := TJSONObject.Create;
  mAction.AddPair('title', mTitle);
  mAction.AddPair('kind', cKind);
  mAction.AddPair('command', mCommand);
  Result := [mAction];
end;

function UsageJson(const AFileName: string; const APosition: TTextPosition; const AText, AKind: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AFileName);
  Result.AddPair('line', TJSONNumber.Create(APosition.Line));
  Result.AddPair('character', TJSONNumber.Create(APosition.Character));
  Result.AddPair('text', AText);
  Result.AddPair('kind', AKind);
end;

/// <summary>Titel der Rückfragen: bei einem Ziel wie die Code-Aktion, sonst mit der Zahl der Mitglieder.</summary>
function TitleOf(APlan: TSafeDeletePlan): string;
begin
  if Length(APlan.Targets) = 1 then
  begin
    Exit(TSafeDelete.Title(APlan.Target));
  end;
  Result := cTexts[TSafeDeleteProtocolText.MembersOf].Fmt([Length(APlan.Targets), APlan.Target.ClassName]);
end;

class function TSafeDeleteProtocol.Prepare(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName,
  AText: string; const APositions: TArray<TTextPosition>; const AContext: TSafeDeleteContext): TJSONObject;
var
  mPlan: TSafeDeletePlan;
  mUsages, mOverrides: TJSONArray;
  mUsage: TSafeDeleteUsage;
  mHit: TSafeDeleteOverride;
  mCascade: TArray<string>;
  mName: string;
begin
  mPlan := TSafeDeletePlan.Create(AResolver, ATree, AFileName, AText, AContext);
  try
    mPlan.Analyze(APositions);
    mUsages := TJSONArray.Create;
    for mUsage in mPlan.Usages do
    begin
      mUsages.AddElement(UsageJson(mUsage.FileName, mUsage.Position, mUsage.Text, mUsage.Kind));
    end;
    mOverrides := TJSONArray.Create;
    for mHit in mPlan.Overrides do
    begin
      mOverrides.AddElement(UsageJson(mHit.FileName, mHit.Position, mHit.ClassName + '.' + mHit.Name, 'override'));
    end;
    mCascade := mPlan.CascadeNames;
    for mName in mPlan.FreedUnits do
    begin
      mCascade := mCascade + ['uses ' + mName];
    end;
    Result := TJSONObject.Create;
    Result.AddPair('kind', TSafeDeleteTarget.KindName(mPlan.Target.Kind));
    Result.AddPair('name', mPlan.Names);
    Result.AddPair('title', TitleOf(mPlan));
    Result.AddPair('usages', mUsages);
    Result.AddPair('overrides', mOverrides);
    Result.AddPair('cascade', TJsonBuild.Strings(mCascade));
    Result.AddPair('usesFiles', TJSONNumber.Create(Length(mPlan.UsesFiles)));
    Result.AddPair('warnings', TJsonBuild.Strings(mPlan.Warnings));
  finally
    mPlan.Free;
  end;
end;

/// <summary>Was gegen das Löschen spricht: Verwendungen und ohne AOverrides die Überschreibungen.</summary>
function BlockingOf(APlan: TSafeDeletePlan; AOverrides: Boolean): TArray<string>;
var
  mUsage: TSafeDeleteUsage;
  mHit: TSafeDeleteOverride;
begin
  Result := nil;
  for mUsage in APlan.Usages do
  begin
    Result := Result + [Format('%s:%d %s', [ExtractFileName(mUsage.FileName), mUsage.Position.Line + 1,
      mUsage.Text])];
  end;
  if AOverrides then
  begin
    Exit;
  end;
  for mHit in APlan.Overrides do
  begin
    Result := Result + [cTexts[TSafeDeleteProtocolText.Overrides].Fmt([ExtractFileName(mHit.FileName),
      mHit.Position.Line + 1, mHit.Name])];
  end;
end;

/// <summary>Zahl der gelöschten Symbole nach AChoices.</summary>
function DeletedCount(APlan: TSafeDeletePlan; const AChoices: TSafeDeleteChoices): Integer;
begin
  Result := Length(APlan.Targets);
  if AChoices.Cascade then
  begin
    Inc(Result, Length(APlan.Freed) + Length(APlan.FreedUnits));
  end;
  if AChoices.Overrides then
  begin
    Inc(Result, Length(APlan.Overrides));
  end;
end;

/// <summary>Antwort von atlas.server.safeDelete.</summary>
function ExecuteJson(AChanges: TWorkspaceChanges; ADeleted: Integer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('edit', AChanges.ToJson(TSafeDeleteProtocol.cAnnotationId, cTexts[TSafeDeleteProtocolText.SafeDelete].Text,
    cTexts[TSafeDeleteProtocolText.SymbolsFiles].Fmt([ADeleted, AChanges.FileCount])));
  Result.AddPair('warnings', AChanges.WarningsJson);
  Result.AddPair('deleted', TJSONNumber.Create(ADeleted));
  Result.AddPair('edits', TJSONNumber.Create(AChanges.EditCount));
  Result.AddPair('files', TJSONNumber.Create(AChanges.FileCount));
end;

class function TSafeDeleteProtocol.Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName,
  AText: string; const APositions: TArray<TTextPosition>; const AContext: TSafeDeleteContext): TJSONObject;
var
  mPlan: TSafeDeletePlan;
  mChanges: TWorkspaceChanges;
  mBlocking: TArray<string>;
  mWarning: string;
begin
  mPlan := nil;
  mChanges := nil;
  try
    mPlan := TSafeDeletePlan.Create(AResolver, ATree, AFileName, AText, AContext);
    mChanges := TWorkspaceChanges.Create;
    mPlan.Analyze(APositions);
    mBlocking := BlockingOf(mPlan, AContext.Choices.Overrides);
    if (mBlocking <> nil) and not AContext.Choices.Force then
    begin
      raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
        cTexts[TSafeDeleteProtocolText.IsStillUsed].Fmt([mPlan.Names, string.Join('; ', mBlocking)]));
    end;
    for mWarning in mPlan.Warnings do
    begin
      mChanges.Warn(mWarning);
    end;
    if mBlocking <> nil then
    begin
      mChanges.Warn(cTexts[TSafeDeleteProtocolText.DeletedDespiteUses].Fmt([Length(mBlocking)]));
    end;
    mPlan.Build(AContext.Choices, mChanges);
    Result := ExecuteJson(mChanges, DeletedCount(mPlan, AContext.Choices));
  finally
    mChanges.Free;
    mPlan.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.SafeDelete.Protocol', cTexts);

end.
