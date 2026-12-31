/// <summary>Code-Aktion „Bedeutung umkehren (X → Y)“: Namen abfragen und die Änderung übernehmen.</summary>
/// <remarks>
/// Code-Aktion „Bedeutung umkehren (X → Y)“ (#715): Der Server bietet sie als
/// Client-Befehl atlas.invertBoolean mit URI, Position und dem vorgeschlagenen
/// Namen an. Atlas fragt den Namen ab, holt das WorkspaceEdit
/// (atlas.server.invertBoolean), zeigt die Vorschau wie beim Umbenennen mit den
/// Warnungen des Servers (var/out-Übergaben, @X, Zeichenketten für RTTI,
/// published Properties) und übernimmt erst nach Bestätigung; der Ablauf liegt
/// in TAtlasIdeNamedRefactoring. Abschaltbar über refactoring.invertBoolean:
/// Dann bietet der Server die Aktion nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.InvertBooleanAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeInvertBoolean = class
  public const
    cClientCommand = 'atlas.invertBoolean';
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
  cApplyCommand = 'atlas.server.invertBoolean';

{ TAtlasIdeInvertBoolean }

class procedure TAtlasIdeInvertBoolean.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Command := cApplyCommand;
  mTexts.Title := TAtlasRefactoringTextId.InvertBooleanTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.InvertBooleanPrompt;
  mTexts.Failed := TAtlasRefactoringTextId.InvertBooleanFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.InvertBooleanNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.InvertBooleanPreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.InvertBooleanApply;
  mTexts.Done := TAtlasRefactoringTextId.InvertBooleanDone;
  mTexts.Warning := TAtlasRefactoringTextId.InvertBooleanWarning;
  TAtlasIdeNamedRefactoring.Execute(AServices, ASession, AArgumentsJson, mTexts, APolicy, AMessage);
end;

end.
