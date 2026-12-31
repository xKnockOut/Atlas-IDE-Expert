/// <summary>Code-Aktion „In Methode umwandeln“ für anonyme Methoden: Namen abfragen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Code-Aktion „In Methode umwandeln“ für anonyme Methoden (#680): Der Server
/// bietet sie als Client-Befehl atlas.anonymousMethod mit URI, Position und
/// dem vorgeschlagenen Namen an (HandleClick, CompareByName …). Atlas fragt
/// den Namen ab, holt das WorkspaceEdit (atlas.server.anonymousMethod; ein
/// vergebener Name kommt als Fehler mit Grund zurück), zeigt die Vorschau mit
/// der Erklärung der Form (Methodenname, Weiterleitung oder Felder) und den
/// Warnungen und übernimmt erst nach Bestätigung als ein Rückgängig-Schritt;
/// der Ablauf liegt in TAtlasIdeNamedRefactoring. „Als anonyme Methode
/// einbetten“ ist eine gewöhnliche Code-Aktion mit Vorschau. Abschaltbar über
/// refactoring.anonymousMethod. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.AnonymousMethodAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeAnonymousMethod = class
  public const
    cClientCommand = 'atlas.anonymousMethod';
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
  cApplyCommand = 'atlas.server.anonymousMethod';

{ TAtlasIdeAnonymousMethod }

class procedure TAtlasIdeAnonymousMethod.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Command := cApplyCommand;
  mTexts.Title := TAtlasRefactoringTextId.AnonymousMethodTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.AnonymousMethodPrompt;
  mTexts.Failed := TAtlasRefactoringTextId.AnonymousMethodFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.AnonymousMethodNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.AnonymousMethodPreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.AnonymousMethodApply;
  mTexts.Done := TAtlasRefactoringTextId.AnonymousMethodDone;
  mTexts.Warning := TAtlasRefactoringTextId.AnonymousMethodWarning;
  TAtlasIdeNamedRefactoring.Execute(AServices, ASession, AArgumentsJson, mTexts, APolicy, AMessage);
end;

end.
