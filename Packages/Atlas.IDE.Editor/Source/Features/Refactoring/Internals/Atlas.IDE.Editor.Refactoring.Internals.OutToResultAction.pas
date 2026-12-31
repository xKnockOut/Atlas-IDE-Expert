/// <summary>Code-Aktion „out-Parameter zum Rückgabewert machen“ und zurück.</summary>
/// <remarks>
/// Code-Aktion „out-Parameter X zum Rückgabewert machen“ bzw. „Rückgabewert zum
/// out-Parameter machen“ (#2152): Der Server bietet sie als Client-Befehl
/// atlas.outToResult mit URI und Position an. Atlas schickt die offenen Puffer,
/// holt das WorkspaceEdit über alle Dateien (atlas.server.outToResult: Köpfe,
/// Überschreibungen, Rumpf, Aufrufer), zeigt die Vorschau wie beim Umbenennen
/// mit der Erklärung und den Hinweisen des Servers (erschlossene Aufrufer) und
/// übernimmt erst nach Bestätigung; der Ablauf liegt in
/// TAtlasIdeNamedRefactoring (ohne Namensabfrage). Gesperrte Fälle zeigt der
/// Server grau mit Grund. Abschaltbar über refactoring.outToResult: Dann bietet
/// der Server die Aktion nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.OutToResultAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeOutToResult = class
  public const
    cClientCommand = 'atlas.outToResult';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position]); ASession: laufende Sitzung oder nil;
    /// AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Internals.NamedAction,
  Atlas.IDE.Editor.Refactoring.Internals.Texts;

const
  cApplyCommand = 'atlas.server.outToResult';

{ TAtlasIdeOutToResult }

class procedure TAtlasIdeOutToResult.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Command := cApplyCommand;
  mTexts.Title := TAtlasRefactoringTextId.OutToResultTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.OutToResultTitle;
  mTexts.Failed := TAtlasRefactoringTextId.OutToResultFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.OutToResultNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.OutToResultPreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.OutToResultApply;
  mTexts.Done := TAtlasRefactoringTextId.OutToResultDone;
  mTexts.Warning := TAtlasRefactoringTextId.OutToResultWarning;
  TAtlasIdeNamedRefactoring.ExecuteWithoutName(AServices, ASession, AArgumentsJson, mTexts, APolicy,
    AMessage);
end;

end.
