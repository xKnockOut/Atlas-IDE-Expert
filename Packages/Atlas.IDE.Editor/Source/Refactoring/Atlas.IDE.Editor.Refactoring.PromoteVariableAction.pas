/// <summary>Code-Aktionen „In Feld umwandeln“ und „In lokale Variable umwandeln“.</summary>
/// <remarks>
/// Code-Aktionen „In Feld umwandeln“ und „In lokale Variable umwandeln“ (#668):
/// Der Server bietet sie als Client-Befehl atlas.promoteVariable mit URI,
/// Position und dem vorgeschlagenen Namen an. Atlas fragt den Namen ab, holt
/// das WorkspaceEdit (atlas.server.promoteVariable; ein vergebener Name kommt
/// als Fehler mit Grund zurück), zeigt die Vorschau mit den Warnungen (z. B.
/// zur Lebensdauer) und übernimmt erst nach Bestätigung als ein
/// Rückgängig-Schritt; der Ablauf liegt in TAtlasIdeNamedRefactoring.
/// Abschaltbar über refactoring.promoteVariable. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.PromoteVariableAction;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdePromoteVariable = class
  public const
    cClientCommand = 'atlas.promoteVariable';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, name]); ASession: laufende Sitzung oder
    /// nil; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(ASession: TLspSession; const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy;
      const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.NamedAction,
  Atlas.IDE.Editor.Refactoring.Texts;

const
  cApplyCommand = 'atlas.server.promoteVariable';

{ TAtlasIdePromoteVariable }

class procedure TAtlasIdePromoteVariable.Execute(ASession: TLspSession; const AArgumentsJson: string;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Title := TAtlasRefactoringTextId.PromoteVariableTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.PromoteVariablePrompt;
  mTexts.Failed := TAtlasRefactoringTextId.PromoteVariableFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.PromoteVariableNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.PromoteVariablePreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.PromoteVariableApply;
  mTexts.Done := TAtlasRefactoringTextId.PromoteVariableDone;
  mTexts.Warning := TAtlasRefactoringTextId.PromoteVariableWarning;
  TAtlasIdeNamedRefactoring.Execute(ASession, AArgumentsJson, cApplyCommand, mTexts, APolicy, AMessage);
end;

end.
