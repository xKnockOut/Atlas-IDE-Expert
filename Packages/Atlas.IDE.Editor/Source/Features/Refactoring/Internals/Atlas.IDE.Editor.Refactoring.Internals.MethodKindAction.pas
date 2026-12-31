/// <summary>Code-Aktionen für Methoden ohne Self: in class-Methode, freie Routine oder Record-Helper
/// umwandeln.</summary>
/// <remarks>
/// Code-Aktionen für Methoden ohne Self (#686): Der Server bietet „In
/// class-Methode umwandeln“, „In freie Routine umwandeln“ und „In Record-Helper
/// verschieben“ als Client-Befehl atlas.methodKind mit URI, Position und Art
/// der Umwandlung an. Atlas holt das WorkspaceEdit (atlas.server.methodKind;
/// ein Grund gegen die Umwandlung kommt als Fehler zurück), zeigt die Vorschau
/// mit der Erklärung (geänderte Aufrufe) und den Warnungen und übernimmt erst
/// nach Bestätigung, je Datei ein Rückgängig-Schritt; der Ablauf liegt in
/// TAtlasIdeNamedRefactoring, hier ohne Namensabfrage. Abschaltbar über
/// refactoring.methodKind. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.MethodKindAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeMethodKind = class
  public const
    cClientCommand = 'atlas.methodKind';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, Umwandlung]); ASession: laufende
    /// Sitzung oder nil; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Internals.NamedAction,
  Atlas.IDE.Editor.Refactoring.Internals.Texts;

const
  cApplyCommand = 'atlas.server.methodKind';

{ TAtlasIdeMethodKind }

class procedure TAtlasIdeMethodKind.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Command := cApplyCommand;
  mTexts.Title := TAtlasRefactoringTextId.MethodKindTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.MethodKindTitle;
  mTexts.Failed := TAtlasRefactoringTextId.MethodKindFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.MethodKindNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.MethodKindPreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.MethodKindApply;
  mTexts.Done := TAtlasRefactoringTextId.MethodKindDone;
  mTexts.Warning := TAtlasRefactoringTextId.MethodKindWarning;
  TAtlasIdeNamedRefactoring.ExecuteWithoutName(AServices, ASession, AArgumentsJson, mTexts, APolicy,
    AMessage);
end;

end.
