/// <summary>Gemeinsamer Ablauf der Code-Aktionen, die einen Namen brauchen und projektweit ändern.</summary>
/// <remarks>
/// Der Server bietet solche Aktionen als Client-Befehl mit [uri, position, vorgeschlagener Name, weitere …] an; weitere
/// Argumente gehen unverändert mit. Atlas fragt den Namen ab, schickt die offenen Puffer, holt die Antwort des
/// Server-Befehls ({"edit", "warnings", "places", "files", optional "preview"}), zeigt die Vorschau wie beim
/// Umbenennen mit dem Vorschautext und den Warnungen und übernimmt erst nach Bestätigung, je Datei ein
/// Rückgängig-Schritt. Die Texte kommen je Aktion aus TAtlasNamedRefactoringTexts. Aktionen ohne Namen reichen ihre
/// Argumente unverändert über ExecuteWithoutName weiter. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.NamedAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  /// <summary>Befehl und Texte einer Aktion: Server-Befehl, Titel, Frage nach dem Namen, Fehler (%s), nichts zu
  /// tun, Hinweis der Vorschau (%d Stellen, %d Dateien), Knopf, Ergebnis (%d Änderungen, %d Dateien),
  /// Warnung (%s).</summary>
  TAtlasNamedRefactoringTexts = record
    /// <summary>Befehl des Servers, der das WorkspaceEdit liefert.</summary>
    Command: string;
    Title: TAtlasRefactoringTextId;
    Prompt: TAtlasRefactoringTextId;
    Failed: TAtlasRefactoringTextId;
    Nothing: TAtlasRefactoringTextId;
    PreviewHint: TAtlasRefactoringTextId;
    Apply: TAtlasRefactoringTextId;
    Done: TAtlasRefactoringTextId;
    Warning: TAtlasRefactoringTextId;
  end;

  TAtlasIdeNamedRefactoring = class
  private
    /// <summary>Server-Befehl mit AApplyArguments ausführen, Vorschau zeigen und nach Bestätigung übernehmen.
    /// </summary>
    class procedure Run(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AApplyArguments: string; const ATexts: TAtlasNamedRefactoringTexts;
      APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
      static;
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, name, weitere …]); ATexts:
    /// Befehl und Texte; ASession: laufende Sitzung oder nil; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; const ATexts: TAtlasNamedRefactoringTexts;
      APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
      static;
    /// <summary>Wie Execute, aber ohne Namensabfrage: AArgumentsJson geht unverändert an ATexts.Command;
    /// ATexts.Prompt bleibt ungenutzt.</summary>
    class procedure ExecuteWithoutName(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; const ATexts: TAtlasNamedRefactoringTexts;
      APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
      static;
  end;

implementation

uses
  System.JSON,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.Text.Json;

const
  // Verweise, Überschreibungen und Formulare im Projekt suchen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

{ TAtlasIdeNamedRefactoring }

class procedure TAtlasIdeNamedRefactoring.Run(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AApplyArguments: string; const ATexts: TAtlasNamedRefactoringTexts;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mReply: TAtlasServerEditReply;
  mPlaces, mFiles: Integer;
  mHint, mExplanation: string;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  mPlaces := 0;
  mFiles := 0;
  mExplanation := '';
  if not TAtlasIdeServerEdit.Fetch(AServices, ASession,
    TAtlasServerEditCommand.Create(ATexts.Command, AApplyArguments, cTimeoutMs, ATexts.Failed),
    procedure(const AReply: TJSONObject)
    begin
      mPlaces := TJsonRead.Int(AReply, 'places');
      mFiles := TJsonRead.Int(AReply, 'files');
      // Erklärung des Servers, z. B. die Form der Umwandlung (#680).
      mExplanation := TJsonRead.Text(AReply, 'preview');
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    AMessage(TAtlasRefactoringStrings.Text(ATexts.Nothing));
    Exit;
  end;
  mHint := TAtlasRefactoringStrings.Fmt(ATexts.PreviewHint, [mPlaces, mFiles]);
  if mExplanation <> '' then
  begin
    mHint := mHint + sLineBreak + mExplanation;
  end;
  mHint := mHint + TAtlasIdeServerEdit.WarningLines(mReply, ATexts.Warning);
  if TAtlasIdeServerEdit.Confirm(AServices, TAtlasRefactoringStrings.Text(ATexts.Title), mHint,
    TAtlasRefactoringStrings.Text(ATexts.Apply), mReply.Edit) and TAtlasIdeServerEdit.Apply(AServices, mReply.Edit,
      APolicy,
    TAtlasRefactoringStrings.Text(ATexts.Title), AMessage, mOutcome) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(ATexts.Done, [mOutcome.Edits, mOutcome.Files]));
    TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, ATexts.Warning, AMessage);
  end;
end;

class procedure TAtlasIdeNamedRefactoring.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; const ATexts: TAtlasNamedRefactoringTexts; APolicy: TAtlasUnopenedPolicy;
  const AMessage: TProc<string>);
var
  mName, mApplyArguments: string;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  // Namen abfragen (Vorschlag des Servers) und das dritte Argument ersetzen.
  if TAtlasIdeServerEdit.AskName(AServices, AArgumentsJson, ATexts.Title, ATexts.Prompt, mName, mApplyArguments) then
  begin
    Run(AServices, ASession, mApplyArguments, ATexts, APolicy, AMessage);
  end;
end;

class procedure TAtlasIdeNamedRefactoring.ExecuteWithoutName(const AServices: TAtlasRefactoringServices;
  ASession: TLspSession; const AArgumentsJson: string; const ATexts: TAtlasNamedRefactoringTexts;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  Run(AServices, ASession, AArgumentsJson, ATexts, APolicy, AMessage);
end;

end.
