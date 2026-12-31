/// <summary>Code-Aktionen „Zugriffsmethode durch Feld ersetzen“ für eine Stelle, die Unit und das Projekt.</summary>
/// <remarks>
/// Code-Aktionen „Zugriffsmethode durch Feld ersetzen“ und die Sammelaktionen
/// für Unit und Projekt (#717): Der Server bietet sie als Client-Befehl
/// atlas.inlineAccessor mit URI, Position und Bereich. Atlas schickt die
/// offenen Puffer, holt das WorkspaceEdit (atlas.server.inlineAccessor), zeigt
/// die Vorschau wie beim Umbenennen mit den Hinweisen des Servers (Methoden,
/// die wegen Aufrufen bleiben) und übernimmt erst nach Bestätigung, je Datei
/// ein Rückgängig-Schritt. Abschaltbar über refactoring.inlineAccessor (und
/// refactoring.inlineAccessorBulk für die Sammelaktionen): Dann bietet der
/// Server die Aktionen nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.InlineAccessorAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeInlineAccessor = class
  public const
    cClientCommand = 'atlas.inlineAccessor';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, scope]); ASession: laufende Sitzung oder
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
  cApplyCommand = 'atlas.server.inlineAccessor';
  // Aufrufe im Projekt suchen dauert, die Sammelaktion über das Projekt erst recht.
  cTimeoutMs = 120000;

{ TAtlasIdeInlineAccessor }

class procedure TAtlasIdeInlineAccessor.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mReply: TAtlasServerEditReply;
  mAccessors: Integer;
  mHint: string;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  // Die Argumente der Code-Aktion gehen unverändert an den Server.
  mAccessors := 0;
  if not TAtlasIdeServerEdit.Fetch(AServices, ASession,
    TAtlasServerEditCommand.Create(cApplyCommand, AArgumentsJson, cTimeoutMs,
      TAtlasRefactoringTextId.InlineAccessorFailed),
    procedure(const AReply: TJSONObject)
    begin
      mAccessors := TJsonRead.Int(AReply, 'accessors');
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.InlineAccessorNothing));
    Exit;
  end;
  mHint := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.InlineAccessorPreviewHint, [mAccessors,
    mReply.Edit.EditCount,
    Length(mReply.Edit.Files)]) + TAtlasIdeServerEdit.WarningLines(mReply,
      TAtlasRefactoringTextId.InlineAccessorWarning);
  if TAtlasIdeServerEdit.Confirm(AServices, TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.InlineAccessorTitle),
    mHint, TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.InlineAccessorApply), mReply.Edit) and
    TAtlasIdeServerEdit.Apply(AServices, mReply.Edit, APolicy,
      TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.InlineAccessorTitle),
    AMessage,
    mOutcome) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.InlineAccessorDone, [mAccessors, mOutcome.Edits,
      mOutcome.Files]));
    TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, TAtlasRefactoringTextId.InlineAccessorWarning, AMessage);
  end;
end;

end.
