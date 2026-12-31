/// <summary>Code-Aktion „Klasse in eigene Unit verschieben …“: Unit-Namen abfragen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Client-Befehl atlas.moveClass (#103 Teil B) mit URI, Position und vorgeschlagenem Unit-Namen (Klassenname ohne T).
/// Atlas fragt den Namen ab, holt das WorkspaceEdit (atlas.server.moveClass), übernimmt es nach der Vorschau und öffnet
/// die neue Unit. Abbrüche (Datei vorhanden, Zugriff auf implementation-lokale Namen) meldet der Server als Fehler; mit
/// refactoring.moveClass = false bietet er die Aktion nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.MoveClassAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeMoveClass = class
  public const
    cClientCommand = 'atlas.moveClass';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, name]); ASession: laufende Sitzung oder
    /// nil; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.Text.Json;

const
  cApplyCommand = 'atlas.server.moveClass';
  // Alle verwendenden Units suchen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

{ TAtlasIdeMoveClass }

class procedure TAtlasIdeMoveClass.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mName, mApplyArguments, mHint, mNewFile: string;
  mReply: TAtlasServerEditReply;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  // Name abfragen und das dritte Argument ersetzen.
  if not TAtlasIdeServerEdit.AskName(AServices, AArgumentsJson, TAtlasRefactoringTextId.MoveClassTitle,
    TAtlasRefactoringTextId.MoveClassPrompt, mName,
    mApplyArguments) then
  begin
    Exit;
  end;
  mNewFile := '';
  if not TAtlasIdeServerEdit.Fetch(AServices, ASession, TAtlasServerEditCommand.Create(cApplyCommand, mApplyArguments,
    cTimeoutMs, TAtlasRefactoringTextId.MoveClassFailed),
    procedure(const AReply: TJSONObject)
    begin
      mNewFile := TJsonRead.Text(AReply, 'file');
      if mNewFile <> '' then
      begin
        mNewFile := TLspSession.UriToPath(mNewFile);
      end;
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MoveClassNothing));
    Exit;
  end;
  mHint := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MoveClassPreviewHint, [mName, mReply.Edit.EditCount,
    Length(mReply.Edit.Files)]) + TAtlasIdeServerEdit.WarningLines(mReply, TAtlasRefactoringTextId.MoveClassWarning);
  if TAtlasIdeServerEdit.Confirm(AServices, TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MoveClassTitle),
    mHint, TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MoveClassApply), mReply.Edit) and
    TAtlasIdeServerEdit.Apply(AServices, mReply.Edit, APolicy,
      TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MoveClassTitle),
      AMessage,
    mOutcome) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MoveClassDone, [mName, mOutcome.Edits,
      mOutcome.Files]));
    TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, TAtlasRefactoringTextId.MoveClassWarning, AMessage);
    TAtlasIdeServerEdit.GoToTarget(AServices, mNewFile, 0);
  end;
end;

end.
