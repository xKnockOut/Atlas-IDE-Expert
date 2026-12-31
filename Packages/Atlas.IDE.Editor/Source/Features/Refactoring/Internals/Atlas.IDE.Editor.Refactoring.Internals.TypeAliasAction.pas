/// <summary>Typ-Alias einführen und auflösen: Namen abfragen und die Änderung übernehmen.</summary>
/// <remarks>
/// Typ-Alias einführen und auflösen (#681): Der Server bietet „Typ-Alias
/// einführen (Ausdruck)“ als Client-Befehl atlas.typeAlias mit URI, Position,
/// vorgeschlagenem Namen und Reichweite an; Atlas fragt den Namen ab und holt
/// das WorkspaceEdit (atlas.server.typeAlias). „Alias auflösen (X)“ kommt als
/// atlas.inlineTypeAlias mit URI und Position und geht ohne Namensabfrage an
/// atlas.server.inlineTypeAlias. Ein Grund dagegen kommt als Fehler zurück.
/// Vorschau mit allen Stellen und den Warnungen, erst nach Bestätigung
/// übernommen, je Datei ein Rückgängig-Schritt; der Ablauf liegt in
/// TAtlasIdeNamedRefactoring. Abschaltbar über refactoring.typeAlias. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.TypeAliasAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeTypeAlias = class
  public const
    cClientCommand = 'atlas.typeAlias';
    cInlineClientCommand = 'atlas.inlineTypeAlias';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, name, reichweite]); ASession: laufende
    /// Sitzung oder nil; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
    /// <summary>Wie Execute für „Alias auflösen“ ([uri, position]), ohne Namensabfrage.</summary>
    class procedure ExecuteInline(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Internals.NamedAction,
  Atlas.IDE.Editor.Refactoring.Internals.Texts;

const
  cApplyCommand = 'atlas.server.typeAlias';
  cInlineApplyCommand = 'atlas.server.inlineTypeAlias';

{ TAtlasIdeTypeAlias }

class procedure TAtlasIdeTypeAlias.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Command := cApplyCommand;
  mTexts.Title := TAtlasRefactoringTextId.TypeAliasTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.TypeAliasPrompt;
  mTexts.Failed := TAtlasRefactoringTextId.TypeAliasFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.TypeAliasNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.TypeAliasPreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.TypeAliasApply;
  mTexts.Done := TAtlasRefactoringTextId.TypeAliasDone;
  mTexts.Warning := TAtlasRefactoringTextId.TypeAliasWarning;
  TAtlasIdeNamedRefactoring.Execute(AServices, ASession, AArgumentsJson, mTexts, APolicy, AMessage);
end;

class procedure TAtlasIdeTypeAlias.ExecuteInline(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Command := cInlineApplyCommand;
  mTexts.Title := TAtlasRefactoringTextId.InlineTypeAliasTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.InlineTypeAliasTitle;
  mTexts.Failed := TAtlasRefactoringTextId.InlineTypeAliasFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.InlineTypeAliasNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.TypeAliasPreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.InlineTypeAliasApply;
  mTexts.Done := TAtlasRefactoringTextId.InlineTypeAliasDone;
  mTexts.Warning := TAtlasRefactoringTextId.TypeAliasWarning;
  TAtlasIdeNamedRefactoring.ExecuteWithoutName(AServices, ASession, AArgumentsJson, mTexts,
    APolicy, AMessage);
end;

end.
