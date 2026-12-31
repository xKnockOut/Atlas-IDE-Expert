/// <summary>Mitglied in seiner Klasse umordnen (#2373), aus der Gliederung per Ziehen oder Strg+Alt+↑/↓.</summary>
/// <remarks>
/// Atlas schickt die offenen Puffer und holt die Änderung (atlas.server.reorderMember) mit editor.methodPlacement für
/// den Rumpf. Wechselt die Sichtbarkeit, kommt vorher die Vorschau wie beim Umbenennen, weil sich die Schnittstelle
/// ändert; sonst wird direkt übernommen (ein Rückgängig-Schritt). Liegt das Ziel in einem Vorfahr bzw. Nachfahr,
/// öffnet sich „Mitglied verschieben“ (#675) mit dem Mitglied angehakt. Was der Server ablehnt (anderer Typ, geteilte
/// Zeile, schon dort), steht mit Grund in der Meldungsansicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ReorderMemberAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeReorderMember = class
  public const
    /// <summary>Befehl, den die Gliederung meldet; zugleich der Serverbefehl.</summary>
    cCommand = 'atlas.server.reorderMember';
  public
    /// <summary>AArgumentsJson: [uri, Position des Mitglieds, Position des Ziels, {after, declarationOnly}];
    /// AMode: editor.methodPlacement; ASession: laufende Sitzung oder nil.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson, AMode: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
    /// <summary>Argumente mit "mode" im Objekt an vierter Stelle (angelegt, wenn es fehlt); AArgumentsJson
    /// unverändert, wenn es kein Array mit mindestens drei Elementen ist.</summary>
    class function WithMode(const AArgumentsJson, AMode: string): string; static;
    /// <summary>Argumente für „Mitglied verschieben“ ([uri, Position, Richtung]); '' ohne Richtung.</summary>
    class function MoveMemberArguments(const AArgumentsJson, ADirection: string): string; static;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.IDE.Editor.Refactoring.Internals.MoveMemberAction,
  Atlas.Text.Json;

const
  // Ein Mitglied in einer Datei: kurz, ohne Verweissuche.
  cTimeoutMs = 10000;
  cMinArguments = 3;

type
  /// <summary>Was die Antwort des Servers außer der Änderung trägt.</summary>
  TReorderAnswer = record
    Name: string;
    MoveMember: string;
    FromVisibility: string;
    ToVisibility: string;
    VisibilityChanged: Boolean;
  end;

{ TAtlasIdeReorderMember }

class function TAtlasIdeReorderMember.WithMode(const AArgumentsJson, AMode: string): string;
var
  mValue: TJSONValue;
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  Result := AArgumentsJson;
  mValue := TJSONObject.ParseJSONValue(AArgumentsJson);
  try
    if not (mValue is TJSONArray) or (TJSONArray(mValue).Count < cMinArguments) then
    begin
      Exit;
    end;
    mArguments := TJSONArray(mValue);
    if (mArguments.Count > cMinArguments) and (mArguments.Items[cMinArguments] is TJSONObject) then
    begin
      mOptions := TJSONObject(mArguments.Items[cMinArguments]);
    end
    else
    begin
      mOptions := TJSONObject.Create;
      mArguments.AddElement(mOptions);
    end;
    mOptions.RemovePair('mode').Free;
    mOptions.AddPair('mode', AMode);
    Result := mArguments.ToJSON([]);
  finally
    mValue.Free;
  end;
end;

class function TAtlasIdeReorderMember.MoveMemberArguments(const AArgumentsJson, ADirection: string): string;
var
  mValue: TJSONValue;
  mResult: TJSONArray;
begin
  Result := '';
  mValue := TJSONObject.ParseJSONValue(AArgumentsJson);
  try
    if (ADirection = '') or not (mValue is TJSONArray) or (TJSONArray(mValue).Count < 2) then
    begin
      Exit;
    end;
    mResult := TJSONArray.Create;
    try
      mResult.AddElement(TJSONValue(TJSONArray(mValue).Items[0].Clone));
      mResult.AddElement(TJSONValue(TJSONArray(mValue).Items[1].Clone));
      mResult.Add(ADirection);
      Result := mResult.ToJSON([]);
    finally
      mResult.Free;
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Holt die Änderung vom Server; False, wenn er scheitert (Meldung steht dann in AMessage).</summary>
function FetchReorder(const AServices: TAtlasRefactoringServices; ASession: TLspSession; const AArgumentsJson: string;
  const AMessage: TProc<string>; out AAnswer: TReorderAnswer; out AReply: TAtlasServerEditReply): Boolean;
var
  mAnswer: TReorderAnswer;
begin
  mAnswer := Default(TReorderAnswer);
  Result := TAtlasIdeServerEdit.Fetch(AServices, ASession,
    TAtlasServerEditCommand.Create(TAtlasIdeReorderMember.cCommand, AArgumentsJson, cTimeoutMs,
      TAtlasRefactoringTextId.ReorderFailed),
    procedure(const AReply: TJSONObject)
    begin
      mAnswer.Name := TJsonRead.Text(AReply, 'name');
      mAnswer.MoveMember := TJsonRead.Text(AReply, 'moveMember');
      mAnswer.FromVisibility := TJsonRead.Text(AReply, 'from');
      mAnswer.ToVisibility := TJsonRead.Text(AReply, 'to');
      mAnswer.VisibilityChanged := TJsonRead.Flag(AReply, 'visibilityChanged');
    end, AMessage, AReply);
  AAnswer := mAnswer;
end;

/// <summary>Übernimmt die Änderung AReply; wechselt die Sichtbarkeit, erst nach der Vorschau.</summary>
procedure ApplyReorder(const AServices: TAtlasRefactoringServices; const AAnswer: TReorderAnswer;
  const AReply: TAtlasServerEditReply; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTitle, mApply: string;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  mTitle := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ReorderTitle, [AAnswer.Name]);
  mApply := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ReorderApply);
  // Neue Sichtbarkeit ändert die Schnittstelle: erst die Vorschau wie beim Umbenennen.
  if AReply.Edit.IsEmpty or (AAnswer.VisibilityChanged and not TAtlasIdeServerEdit.Confirm(AServices, mTitle,
    TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ReorderVisibilityHint, [AAnswer.Name,
    AAnswer.FromVisibility, AAnswer.ToVisibility]), mApply, AReply.Edit)) then
  begin
    Exit;
  end;
  TAtlasIdeServerEdit.Apply(AServices, AReply.Edit, APolicy, mTitle, AMessage, mOutcome);
end;

class procedure TAtlasIdeReorderMember.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson, AMode: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mAnswer: TReorderAnswer;
  mReply: TAtlasServerEditReply;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
  end
  else if FetchReorder(AServices, ASession, WithMode(AArgumentsJson, AMode), AMessage, mAnswer, mReply) then
  begin
    if mAnswer.MoveMember <> '' then
    begin
      // Ziel in Vorfahr oder Nachfahr: der vorhandene Ablauf mit dem Mitglied angehakt.
      TAtlasIdeMoveMember.ExecuteWith(AServices, ASession, MoveMemberArguments(AArgumentsJson, mAnswer.MoveMember),
        TArray<string>.Create(mAnswer.Name), APolicy, AMessage);
    end
    else
    begin
      ApplyReorder(AServices, mAnswer, mReply, APolicy, AMessage);
    end;
  end;
end;

end.
