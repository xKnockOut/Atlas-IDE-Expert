/// <summary>Code-Aktionen „In Feld umwandeln“ und „In lokale Variable umwandeln“ (#668).</summary>
/// <remarks>
/// Der Server bietet sie als Client-Befehl atlas.promoteVariable mit URI, Position und dem vorgeschlagenen Namen an.
/// Atlas fragt den Namen ab, holt das WorkspaceEdit (atlas.server.promoteVariable; ein vergebener Name kommt als
/// Fehler mit Grund zurück), zeigt die Vorschau mit den Warnungen (z. B. zur Lebensdauer) und übernimmt erst nach
/// Bestätigung als ein Rückgängig-Schritt; der Ablauf liegt in TAtlasIdeNamedRefactoring. Abschaltbar über
/// refactoring.promoteVariable. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.PromoteVariableAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdePromoteVariable = class
  public const
    cClientCommand = 'atlas.promoteVariable';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, name]); ASession: laufende Sitzung oder
    /// nil; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Internals.NamedAction,
  Atlas.IDE.Editor.Refactoring.Internals.Texts;

const
  cApplyCommand = 'atlas.server.promoteVariable';

{ TAtlasIdePromoteVariable }

class procedure TAtlasIdePromoteVariable.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Command := cApplyCommand;
  mTexts.Title := TAtlasRefactoringTextId.PromoteVariableTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.PromoteVariablePrompt;
  mTexts.Failed := TAtlasRefactoringTextId.PromoteVariableFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.PromoteVariableNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.PromoteVariablePreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.PromoteVariableApply;
  mTexts.Done := TAtlasRefactoringTextId.PromoteVariableDone;
  mTexts.Warning := TAtlasRefactoringTextId.PromoteVariableWarning;
  TAtlasIdeNamedRefactoring.Execute(AServices, ASession, AArgumentsJson, mTexts, APolicy, AMessage);
end;

end.
