/// <summary>Code-Aktionen „Property X anlegen“ und „Fehlende Properties anlegen“ aus Zugriffsmethoden.</summary>
/// <remarks>
/// Code-Aktionen „Property X anlegen“ und „Fehlende Properties anlegen (n)“
/// (#682): Der Server bietet sie als Client-Befehl atlas.propertyFromAccessors
/// mit URI, Position und der Angabe, ob Aufrufe umgestellt werden. Atlas
/// schickt die offenen Puffer, holt das WorkspaceEdit
/// (atlas.server.propertyFromAccessors), zeigt die Vorschau wie beim
/// Umbenennen mit den Hinweisen des Servers (Methodenzeiger, sichtbar
/// gebliebene Zugriffsmethoden) und übernimmt erst nach Bestätigung, je Datei
/// ein Rückgängig-Schritt. Abschaltbar über refactoring.propertyFromAccessors:
/// Dann bietet der Server die Aktionen nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.PropertyFromAccessorsAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdePropertyFromAccessors = class
  public const
    cClientCommand = 'atlas.propertyFromAccessors';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, calls]); ASession: laufende Sitzung oder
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
  cApplyCommand = 'atlas.server.propertyFromAccessors';
  // Aufrufe im Projekt suchen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

{ TAtlasIdePropertyFromAccessors }

class procedure TAtlasIdePropertyFromAccessors.Execute(const AServices: TAtlasRefactoringServices;
  ASession: TLspSession; const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mReply: TAtlasServerEditReply;
  mProperties, mCalls: Integer;
  mHint: string;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  // Die Argumente der Code-Aktion gehen unverändert an den Server.
  mProperties := 0;
  mCalls := 0;
  if not TAtlasIdeServerEdit.Fetch(AServices, ASession,
    TAtlasServerEditCommand.Create(cApplyCommand, AArgumentsJson, cTimeoutMs,
      TAtlasRefactoringTextId.PropertyAccessorsFailed),
    procedure(const AReply: TJSONObject)
    begin
      mProperties := TJsonRead.Int(AReply, 'properties');
      mCalls := TJsonRead.Int(AReply, 'calls');
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.PropertyAccessorsNothing));
    Exit;
  end;
  mHint := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.PropertyAccessorsPreviewHint, [mProperties, mCalls,
    mReply.Edit.EditCount,
    Length(mReply.Edit.Files)]) + TAtlasIdeServerEdit.WarningLines(mReply,
      TAtlasRefactoringTextId.PropertyAccessorsWarning);
  if TAtlasIdeServerEdit.Confirm(AServices,
    TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.PropertyAccessorsTitle), mHint,
      TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.PropertyAccessorsApply), mReply.Edit) and
    TAtlasIdeServerEdit.Apply(AServices, mReply.Edit, APolicy,
      TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.PropertyAccessorsTitle),
    AMessage, mOutcome) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.PropertyAccessorsDone, [mProperties, mCalls,
      mOutcome.Edits,
      mOutcome.Files]));
    TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, TAtlasRefactoringTextId.PropertyAccessorsWarning, AMessage);
  end;
end;

end.
