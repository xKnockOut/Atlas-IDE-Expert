/// <summary>Befehl atlas.server.reorderMember: Mitglied in seiner Klasse umordnen (Ziehen in der Gliederung oder
/// Strg+Alt+↑/↓).</summary>
/// <remarks>
/// Befehl atlas.server.reorderMember (#2373): Mitglied in seiner Klasse
/// umordnen, aus der Gliederung per Ziehen oder Strg+Alt+↑/↓.
/// Argumente: [uri, Position des Mitglieds, Position des Ziels,
///             {"after": bool, "declarationOnly": bool, "mode": "grouped"|…}]
///   "mode" ist editor.methodPlacement des Plugins; "off" lässt den Rumpf stehen.
/// Antwort: {"edit": WorkspaceEdit, "name", "target", "from", "to",
///           "visibilityChanged", "bodyMoved", "moveMember": ""}
/// Liegt das Ziel in einem Vorfahr bzw. Nachfahr derselben Unit, kommt ohne
/// "edit" nur "moveMember": "up" bzw. "down"; das Plugin öffnet dann „Mitglied
/// verschieben“. Alles andere, was nicht geht, meldet EJsonRpcError mit Grund.</remarks>
unit Editing.Internals.ReorderMember.Protocol;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract;

type
  TReorderMemberProtocol = class
  public const
    cCommand = 'atlas.server.reorderMember';
    cAnnotationId = 'reorderMember';
  public
    /// <summary>Führt den Befehl aus; der Aufrufer übernimmt das Ergebnis.</summary>
    class function Execute(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
      const AArguments: TJSONArray): TJSONValue; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Editing.Internals.MethodOrder,
  Editing.Internals.ReorderMember,
  Editing.Internals.WorkspaceChanges,
  System.Generics.Collections;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TReorderMemberProtocolText = (ArgumentsExpected, DocumentIsNotOpen, Reorder, MovedBehind, MovedBefore);

const
  cTexts: array[TReorderMemberProtocolText] of TAtlasText = (
    (De: 'Erwartet werden URI, Position des Mitglieds und Position des Ziels';
     En: 'The URI, the member position and the target position are expected'),
    (De: 'Dokument ist nicht geöffnet: %s'; En: 'Document is not open: %s'),
    (De: 'Mitglied umordnen'; En: 'Reorder member'),
    (De: '%s hinter %s'; En: '%s after %s'),
    (De: '%s vor %s'; En: '%s before %s'));

{$SCOPEDENUMS OFF}

/// <summary>Anfrage aus den Argumenten (ab der Position des Mitglieds).</summary>
function RequestOf(const AArguments: TJSONArray): TReorderMemberRequest;
var
  mOptions: TJSONObject;
begin
  Result := Default(TReorderMemberRequest);
  Result.SourceLine := TLspPositions.ReadPosition(AArguments.Items[1]).Line;
  Result.TargetLine := TLspPositions.ReadPosition(AArguments.Items[2]).Line;
  Result.Options := TMethodOrderOptions.Create(TMethodPlacement.Grouped);
  if (AArguments.Count > 3) and (AArguments.Items[3] is TJSONObject) then
  begin
    mOptions := TJSONObject(AArguments.Items[3]);
    Result.After := TJsonRead.Flag(mOptions, 'after');
    Result.DeclarationOnly := TJsonRead.Flag(mOptions, 'declarationOnly');
    Result.Options := TMethodOrderOptions.Create(TMethodOrder.PlacementOf(TJsonRead.Text(mOptions, 'mode')));
  end;
end;

/// <summary>Antwort zu AResult für die Datei AUri mit dem Text AOld.</summary>
function AnswerOf(const AUri, AOld: string; const AResult: TReorderMemberResult;
  const ARequest: TReorderMemberRequest): TJSONObject;
var
  mChanges: TWorkspaceChanges;
  mDescription: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AResult.Name);
  Result.AddPair('target', AResult.TargetName);
  Result.AddPair('moveMember', AResult.MoveDirection);
  if AResult.MoveDirection <> '' then
  begin
    Exit;
  end;
  if ARequest.After then
  begin
    mDescription := cTexts[TReorderMemberProtocolText.MovedBehind].Fmt([AResult.Name, AResult.TargetName]);
  end
  else
  begin
    mDescription := cTexts[TReorderMemberProtocolText.MovedBefore].Fmt([AResult.Name, AResult.TargetName]);
  end;
  mChanges := TWorkspaceChanges.Create;
  try
    mChanges.Add(TDocumentUris.ToPath(AUri), TTextChanges.Diff(AOld, AResult.NewText));
    Result.AddPair('edit', mChanges.ToJson(TReorderMemberProtocol.cAnnotationId,
      cTexts[TReorderMemberProtocolText.Reorder].Text, mDescription));
  finally
    mChanges.Free;
  end;
  Result.AddPair('from', AResult.OldVisibility);
  Result.AddPair('to', AResult.NewVisibility);
  Result.AddPair('visibilityChanged', TJSONBool.Create(AResult.VisibilityChanged));
  Result.AddPair('bodyMoved', TJSONBool.Create(AResult.BodyMoved));
end;

{ TReorderMemberProtocol }

class function TReorderMemberProtocol.Execute(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AArguments: TJSONArray): TJSONValue;
var
  mUri, mReason: string;
  mDocument: ITextDocument;
  mRequest: TReorderMemberRequest;
  mResult: TReorderMemberResult;
  mShared: ISharedSyntaxTree;
begin
  if (AArguments = nil) or (AArguments.Count < 3) or not (AArguments.Items[0] is TJSONString) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TReorderMemberProtocolText.ArgumentsExpected].Text);
  end;
  mUri := AArguments.Items[0].Value;
  if not AStore.TryGet(mUri, mDocument) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TReorderMemberProtocolText.DocumentIsNotOpen].Fmt([mUri]));
  end;
  mRequest := RequestOf(AArguments);
  mShared := TSyntaxTreeCache.Get(mDocument, ASourceOf);
  if not TReorderMember.Plan(mShared.Tree, mDocument.Text, mRequest, mResult, mReason) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, mReason);
  end;
  Result := AnswerOf(mUri, mDocument.Text, mResult, mRequest);
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.ReorderMember.Protocol', cTexts);

end.
