/// <summary>„Typ ändern …“ über das Protokoll (#2153).</summary>
/// <remarks>
///   - Code-Aktion auf einer Deklaration mit benanntem Typ (Feld, Variable, Inline-Variable, Parameter,
///     Rückgabetyp, Property), nur mit refactoring.changeType. Sie trägt den Client-Befehl atlas.changeType mit
///     [uri, position]; das Plugin fragt den neuen Typ, zeigt die Vorschau mit Haken und schickt das Ergebnis.
///   - atlas.server.changeType.prepare [uri, position]: {"name", "kind", "oldType", "candidates": [{"id", "name",
///     "kind", "uri", "line", "character", "text", "via", "checked", "enabled", "reason"}], "issues": [{"uri",
///     "line", "character", "text", "reason", "rule"}], "warnings": [...]}. Weitere Köpfe derselben Routine
///     (Rumpf, Überschreibungen) folgen ihrer Deklaration und sind nicht wählbar.
///   - atlas.server.changeType [uri, position, {"newType", "members": [id, ...]}]: {"edit": WorkspaceEdit über
///     alle Dateien mit Änderungsanmerkung, "declarations": n, "files": n, "issues": [...], "warnings": [...],
///     "preview": Text}; geht es nicht, ein Fehler mit Grund. Die Nummern sind die der Vorbereitung; ohne
///     "members" bleibt alles gewählt, die Ausgangsdeklaration immer.
/// Den Datenfluss und die Prüfung nach der Änderung reicht der Aufrufer herein (TChangeTypeFlow,
/// TChangeTypeCheck); Köpfe einer Routine samt Überschreibungen kommen aus TChangeSignatureProtocol.Family, Units
/// neuer Typen aus dem Index.</remarks>
unit Editing.Internals.ChangeType.Protocol;

interface

uses
  Editing.Contract.ChangeType,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References,
  Editing.Internals.ChangeType;

type
  TChangeTypeProtocolContext = record
    Index: ISymbolIndex;
    /// <summary>Dateien des Projekts (Überschreibungen, Referenzen).</summary>
    Files: TArray<string>;
    ReadText: TReferenceReadText;
    Flow: TChangeTypeFlow;
    /// <summary>nil: keine Prüfung nach der Änderung.</summary>
    Check: TChangeTypeCheck;
    Namespaces: TArray<string>;
  end;

  TChangeTypeProtocol = class
  public const
    cClientCommand = 'atlas.changeType';
    cPrepareCommand = 'atlas.server.changeType.prepare';
    cApplyCommand = 'atlas.server.changeType';
    cAnnotationId = 'changeType';
  public
    /// <summary>Die Code-Aktion an APosition; leer ohne Deklaration mit benanntem Typ. Der Aufrufer übernimmt
    /// die Objekte.</summary>
    class function Actions(ATree: TSyntaxTree; const AText, AUri: string;
      const APosition: TTextPosition): TArray<TJSONObject>; static;
    /// <summary>Antwort auf PrepareCommand; EJsonRpcError mit Grund. Der Aufrufer übernimmt das Objekt.</summary>
    class function Prepare(AResolver: TNameResolver; const AFileName: string; const APosition: TTextPosition;
      const AContext: TChangeTypeProtocolContext): TJSONObject; static;
    /// <summary>Antwort auf ApplyCommand mit AOptions = {"newType", "members"}; EJsonRpcError mit Grund. Der
    /// Aufrufer übernimmt das Objekt.</summary>
    class function Execute(AResolver: TNameResolver; const AFileName: string; const APosition: TTextPosition;
      AOptions: TJSONValue; const AContext: TChangeTypeProtocolContext): TJSONObject; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Text.Json,
  Editing.Internals.ChangeSignature.Protocol,
  Editing.Internals.WorkspaceChanges,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TChangeTypeProtocolText = (Title, NotPossible, Summary, NoNewType, Follows);

const
  cTexts: array[TChangeTypeProtocolText] of TAtlasText = (
    (De: 'Typ ändern (%s: %s) …'; En: 'Change type (%s: %s) …'),
    (De: 'Typ ändern geht nicht: %s'; En: 'Cannot change the type: %s'),
    (De: '%s: %s → %s, %d Deklarationen in %d Dateien, %d zu prüfen';
     En: '%s: %s → %s, %d declarations in %d files, %d to check'),
    (De: 'Der neue Typ fehlt'; En: 'The new type is missing'),
    (De: 'Kopf derselben Routine wie %s'; En: 'Header of the same routine as %s'));

{$SCOPEDENUMS OFF}

function Fail(const AMessage: string): EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
    cTexts[TChangeTypeProtocolText.NotPossible].Fmt([AMessage]));
end;

/// <summary>Köpfe der Routine samt Überschreibungen und Interfaces über TChangeSignatureProtocol.Family; nil,
/// wenn es keine Routine des Projekts ist.</summary>
function HeadersOf(AResolver: TNameResolver; const AContext: TChangeTypeProtocolContext): TChangeTypeHeaders;
begin
  Result :=
    function(const AFileName: string; const APosition: TTextPosition): TArray<TChangeTypePlace>
    var
      mText: string;
      mTree: TSyntaxTree;
      mSource: TChangeSignatureSource;
      mHeader: TRoutineFamilyHeader;
    begin
      Result := nil;
      if not AContext.ReadText(AFileName, mText) then
      begin
        Exit;
      end;
      mTree := TSyntaxTreeCache.Parse(mText);
      try
        mSource := Default(TChangeSignatureSource);
        mSource.Resolver := AResolver;
        mSource.Index := AContext.Index;
        mSource.Tree := mTree;
        mSource.FileName := AFileName;
        mSource.Position := APosition;
        mSource.Files := AContext.Files;
        mSource.ReadText := AContext.ReadText;
        try
          for mHeader in TChangeSignatureProtocol.Family(mSource).Headers do
          begin
            Result := Result + [TChangeTypePlace.Create(mHeader.FileName, mHeader.NamePos, '')];
          end;
        except
          on EJsonRpcError do
          begin
            Result := nil;
          end;
        end;
      finally
        mTree.Free;
      end;
    end;
end;

/// <summary>Unit, die den Typ ATypeName deklariert, aus dem Index; nil, wenn er unbekannt, eingebaut oder
/// mehrdeutig ist.</summary>
function UnitsOf(const AIndex: ISymbolIndex): TChangeTypeUnits;
begin
  Result :=
    function(const ATypeName: string): TArray<string>
    var
      mLocation: TSymbolLocation;
    begin
      Result := nil;
      if AIndex = nil then
      begin
        Exit;
      end;
      for mLocation in AIndex.FindSymbols(ATypeName) do
      begin
        if (mLocation.Symbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType,
          TIndexSymbolKind.RecordType, TIndexSymbolKind.InterfaceType, TIndexSymbolKind.EnumType,
          TIndexSymbolKind.TypeAlias]) and (mLocation.Symbol.Container = '') and
          not SameText(mLocation.UnitName, 'System') and ((Result = nil) or not SameText(Result[0],
          mLocation.UnitName)) then
        begin
          Result := Result + [mLocation.UnitName];
        end;
      end;
      if Length(Result) > 1 then
      begin
        Result := nil;
      end;
    end;
end;

function ContextOf(AResolver: TNameResolver; const AContext: TChangeTypeProtocolContext): TChangeTypeContext;
begin
  Result := Default(TChangeTypeContext);
  Result.ReadText := AContext.ReadText;
  Result.Flow := AContext.Flow;
  Result.Headers := HeadersOf(AResolver, AContext);
  Result.Check := AContext.Check;
  Result.UnitsOf := UnitsOf(AContext.Index);
  Result.Namespaces := AContext.Namespaces;
end;

function PlaceJson(const APlace: TChangeTypePlace): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('uri', TDocumentUris.FromPath(APlace.FileName));
  Result.AddPair('line', TJSONNumber.Create(APlace.Position.Line));
  Result.AddPair('character', TJSONNumber.Create(APlace.Position.Character));
  Result.AddPair('text', APlace.LineText);
end;

/// <summary>Kandidat AIndex der Vorbereitung; "reason" nennt bei weiteren Köpfen die Deklaration, der er folgt.</summary>
function CandidateJson(const APlan: TChangeTypePlan; AIndex: Integer): TJSONObject;
var
  mDeclaration, mOther: TChangeTypeDeclaration;
begin
  mDeclaration := APlan.Declarations[AIndex];
  Result := PlaceJson(TChangeTypePlace.Create(mDeclaration.FileName, mDeclaration.Position, mDeclaration.LineText));
  Result.AddPair('id', TJSONNumber.Create(AIndex));
  Result.AddPair('name', mDeclaration.Name);
  Result.AddPair('kind', TChangeType.KindName(mDeclaration.Kind));
  if mDeclaration.Via.FileName <> '' then
  begin
    Result.AddPair('via', PlaceJson(mDeclaration.Via));
  end;
  Result.AddPair('checked', TJSONBool.Create(mDeclaration.Checked));
  Result.AddPair('enabled', TJSONBool.Create(mDeclaration.Follows = ''));
  for mOther in APlan.Declarations do
  begin
    if mOther.Key = mDeclaration.Follows then
    begin
      Result.AddPair('reason', cTexts[TChangeTypeProtocolText.Follows].Fmt([mOther.LineText]));
    end;
  end;
end;

function IssuesJson(const AIssues: TArray<TChangeTypeIssue>): TJSONArray;
var
  mIssue: TChangeTypeIssue;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mIssue in AIssues do
  begin
    mItem := PlaceJson(mIssue.Place);
    mItem.AddPair('reason', mIssue.Reason);
    if mIssue.Rule <> '' then
    begin
      mItem.AddPair('rule', mIssue.Rule);
    end;
    Result.AddElement(mItem);
  end;
end;

function MakePlan(const ARequest: TChangeTypeRequest; AResolver: TNameResolver;
  const AContext: TChangeTypeProtocolContext): TChangeTypePlan;
var
  mReason: string;
begin
  if not TChangeType.Plan(ARequest, ContextOf(AResolver, AContext), Result, mReason) then
  begin
    raise Fail(mReason);
  end;
end;

function IsChosen(AMembers: TJSONArray; AIndex: Integer): Boolean;
var
  mItem: TJSONValue;
begin
  for mItem in AMembers do
  begin
    if (mItem is TJSONNumber) and (TJSONNumber(mItem).AsInt = AIndex) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>"newType" aus AOptions und die abgewählten Deklarationen: wählbare Kandidaten der Vorbereitung
/// APrepared, deren Nummer nicht in "members" steht.</summary>
procedure ReadOptions(AOptions: TJSONValue; const APrepared: TChangeTypePlan; var ARequest: TChangeTypeRequest);
var
  mMembers: TJSONArray;
  mIndex: Integer;
begin
  if not (AOptions is TJSONObject) or not TJSONObject(AOptions).TryGetValue<string>('newType', ARequest.NewType) or
    (Trim(ARequest.NewType) = '') then
  begin
    raise Fail(cTexts[TChangeTypeProtocolText.NoNewType].Text);
  end;
  if not TJSONObject(AOptions).TryGetValue<TJSONArray>('members', mMembers) then
  begin
    Exit;
  end;
  for mIndex := 1 to High(APrepared.Declarations) do
  begin
    if (APrepared.Declarations[mIndex].Follows = '') and not IsChosen(mMembers, mIndex) then
    begin
      ARequest.Excluded := ARequest.Excluded + [APrepared.Declarations[mIndex].Key];
    end;
  end;
end;

{ TChangeTypeProtocol }

class function TChangeTypeProtocol.Actions(ATree: TSyntaxTree; const AText, AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mName, mType, mTitle: string;
  mArguments: TJSONArray;
  mCommand, mAction: TJSONObject;
begin
  Result := nil;
  if not TChangeType.Offer(ATree, AText, APosition, mName, mType) then
  begin
    Exit;
  end;
  mTitle := cTexts[TChangeTypeProtocolText.Title].Fmt([mName, mType]);
  mArguments := TJSONArray.Create;
  mArguments.Add(AUri);
  mArguments.AddElement(TLspPositions.PositionToJson(APosition));
  mCommand := TJSONObject.Create;
  mCommand.AddPair('title', mTitle);
  mCommand.AddPair('command', cClientCommand);
  mCommand.AddPair('arguments', mArguments);
  mAction := TJSONObject.Create;
  mAction.AddPair('title', mTitle);
  mAction.AddPair('kind', TChangeType.cKind);
  mAction.AddPair('command', mCommand);
  Result := [mAction];
end;

class function TChangeTypeProtocol.Prepare(AResolver: TNameResolver; const AFileName: string;
  const APosition: TTextPosition; const AContext: TChangeTypeProtocolContext): TJSONObject;
var
  mRequest: TChangeTypeRequest;
  mPlan: TChangeTypePlan;
  mCandidates: TJSONArray;
  mIndex: Integer;
begin
  mRequest := Default(TChangeTypeRequest);
  mRequest.FileName := AFileName;
  mRequest.Position := APosition;
  mPlan := MakePlan(mRequest, AResolver, AContext);
  mCandidates := TJSONArray.Create;
  for mIndex := 0 to High(mPlan.Declarations) do
  begin
    mCandidates.AddElement(CandidateJson(mPlan, mIndex));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('name', mPlan.Name);
  Result.AddPair('kind', TChangeType.KindName(mPlan.Kind));
  Result.AddPair('oldType', mPlan.OldType);
  Result.AddPair('candidates', mCandidates);
  Result.AddPair('issues', IssuesJson(mPlan.Issues));
  Result.AddPair('warnings', TJsonBuild.Strings(mPlan.Warnings));
end;

class function TChangeTypeProtocol.Execute(AResolver: TNameResolver; const AFileName: string;
  const APosition: TTextPosition; AOptions: TJSONValue; const AContext: TChangeTypeProtocolContext): TJSONObject;
var
  mRequest: TChangeTypeRequest;
  mPlan: TChangeTypePlan;
  mChanges: TWorkspaceChanges;
  mChange: TChangeTypeFileChange;
  mWarning, mSummary: string;
begin
  mRequest := Default(TChangeTypeRequest);
  mRequest.FileName := AFileName;
  mRequest.Position := APosition;
  mPlan := MakePlan(mRequest, AResolver, AContext);
  ReadOptions(AOptions, mPlan, mRequest);
  mPlan := MakePlan(mRequest, AResolver, AContext);
  mChanges := TWorkspaceChanges.Create;
  try
    for mChange in mPlan.Files do
    begin
      mChanges.Add(mChange.FileName, TTextChanges.Diff(mChange.OldText, mChange.NewText));
    end;
    for mWarning in mPlan.Warnings do
    begin
      mChanges.Warn(mWarning);
    end;
    mSummary := cTexts[TChangeTypeProtocolText.Summary].Fmt([mPlan.Name, mPlan.OldType, mPlan.NewType,
      mPlan.CheckedCount, mChanges.FileCount, Length(mPlan.Issues)]);
    Result := TJSONObject.Create;
    Result.AddPair('edit', mChanges.ToJson(cAnnotationId, cTexts[TChangeTypeProtocolText.Title].Fmt([mPlan.Name,
      mPlan.OldType]), mSummary));
    Result.AddPair('declarations', TJSONNumber.Create(mPlan.CheckedCount));
    Result.AddPair('files', TJSONNumber.Create(mChanges.FileCount));
    Result.AddPair('issues', IssuesJson(mPlan.Issues));
    Result.AddPair('warnings', mChanges.WarningsJson);
    Result.AddPair('preview', mSummary);
  finally
    mChanges.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.ChangeType.Protocol', cTexts);

end.
