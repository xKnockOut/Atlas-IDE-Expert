/// <summary>„Sichtbarkeit anheben“ und „Eigenschaft anlegen“ (#2108).</summary>
/// <remarks>
/// Die Code-Aktion auf der Deklaration gilt mit refactoring.raiseVisibility; der Befehl für die Vervollständigung liest
/// die Datei der Deklaration auch, wenn sie nicht geöffnet ist (offenes Dokument vor der Platte).</remarks>
unit Editing.Internals.CommandParts.Visibility;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Internals.CommandParts;

type
  TEditingVisibilityCommands = class(TEditingCommandPart)
  private
    /// <summary>Befehl Aktionen zu einem Mitglied: Sichtbarkeit anheben bzw. Eigenschaft anlegen.</summary>
    function MemberActions(const AArguments: TJSONArray): TJSONValue;
  public
    procedure Register(const ACommands: IServerCommandRegistrar); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
  end;

implementation

uses
  System.SysUtils,
  // Inline-Funktionen von TJSONArray (H2443).
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.JsonRpc.Positions,
  Editing.Internals.RaiseVisibility.Protocol,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TVisibilityRefactoringText = (NotReadable);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TVisibilityRefactoringText] of TAtlasText = (
    (De: 'Die Datei der Deklaration lässt sich nicht lesen.'; En: 'The file of the declaration cannot be read.'));

{ TEditingVisibilityCommands }

procedure TEditingVisibilityCommands.Register(const ACommands: IServerCommandRegistrar);
begin
  ACommands.Register(TRaiseVisibilityProtocol.cCommand, MemberActions);
end;

function TEditingVisibilityCommands.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
var
  mDocument: ITextDocument;
begin
  Result := nil;
  if TryOpen(AUri, Settings(AUri).RaiseVisibility, mDocument) then
  begin
    Result := TRaiseVisibilityProtocol.Actions(AUri, mDocument.Text,
      TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, ARange);
  end;
end;

function TEditingVisibilityCommands.MemberActions(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mText, mName: string;
  mAnswer: TJSONArray;
begin
  // Argumente: URI der Datei der Deklaration, Position der Deklaration, Name des Mitglieds.
  Require(AArguments, ['uri', 'position', 'name']);
  mUri := AArguments.Items[0].Value;
  mName := AArguments.Items[2].Value;
  if not ReadText(TDocumentUris.ToPath(mUri), mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, cTexts[TVisibilityRefactoringText.NotReadable].Text);
  end;
  mAnswer := TRaiseVisibilityProtocol.Execute(mUri, mText, SourceOf, TLspPositions.ReadPosition(AArguments.Items[1]),
    mName);
  Log(Format('Mitglied-Aktionen: %d', [mAnswer.Count]));
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.CommandParts.Visibility', cTexts);

end.
