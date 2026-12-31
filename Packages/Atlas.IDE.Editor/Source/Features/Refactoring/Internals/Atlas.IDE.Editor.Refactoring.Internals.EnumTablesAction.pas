/// <summary>Code-Aktion „Namenstabelle anlegen“ für Aufzählungen: Namen abfragen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Aufzählung mit Namenstabelle (#667): Der Server bietet „Namenstabelle
/// anlegen (TTyp)“ als Client-Befehl atlas.enumTable mit URI, Position,
/// vorgeschlagenem Namen und Stelle an; Atlas fragt den Namen ab und holt das
/// WorkspaceEdit (atlas.server.enumTable). „Tabellen von TTyp nachziehen“ kommt
/// als atlas.enumTablesSync mit URI und Position und geht ohne Namensabfrage an
/// atlas.server.enumTablesSync. Ein Grund dagegen kommt als Fehler zurück.
/// Vorschau mit allen Stellen und den Warnungen (geschätzte Stellen), erst
/// nach Bestätigung übernommen, je Datei ein Rückgängig-Schritt; der Ablauf
/// liegt in TAtlasIdeNamedRefactoring. Die Korrektur an einer einzelnen
/// Tabelle trägt ihr Edit selbst und braucht diese Unit nicht. Abschaltbar
/// über refactoring.enumTables. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.EnumTablesAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeEnumTables = class
  public const
    cClientCommand = 'atlas.enumTable';
    cSyncClientCommand = 'atlas.enumTablesSync';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position, name, stelle]); ASession: laufende
    /// Sitzung oder nil; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
    /// <summary>Wie Execute für „Tabellen nachziehen“ ([uri, position]), ohne Namensabfrage.</summary>
    class procedure ExecuteSync(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Internals.NamedAction,
  Atlas.IDE.Editor.Refactoring.Internals.Texts;

const
  cApplyCommand = 'atlas.server.enumTable';
  cSyncApplyCommand = 'atlas.server.enumTablesSync';

{ TAtlasIdeEnumTables }

class procedure TAtlasIdeEnumTables.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Command := cApplyCommand;
  mTexts.Title := TAtlasRefactoringTextId.EnumTableTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.EnumTablePrompt;
  mTexts.Failed := TAtlasRefactoringTextId.EnumTableFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.EnumTableNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.EnumTablesPreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.EnumTableApply;
  mTexts.Done := TAtlasRefactoringTextId.EnumTableDone;
  mTexts.Warning := TAtlasRefactoringTextId.EnumTablesWarning;
  TAtlasIdeNamedRefactoring.Execute(AServices, ASession, AArgumentsJson, mTexts, APolicy, AMessage);
end;

class procedure TAtlasIdeEnumTables.ExecuteSync(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mTexts: TAtlasNamedRefactoringTexts;
begin
  mTexts.Command := cSyncApplyCommand;
  mTexts.Title := TAtlasRefactoringTextId.EnumTablesSyncTitle;
  mTexts.Prompt := TAtlasRefactoringTextId.EnumTablesSyncTitle;
  mTexts.Failed := TAtlasRefactoringTextId.EnumTablesSyncFailed;
  mTexts.Nothing := TAtlasRefactoringTextId.EnumTablesSyncNothing;
  mTexts.PreviewHint := TAtlasRefactoringTextId.EnumTablesPreviewHint;
  mTexts.Apply := TAtlasRefactoringTextId.EnumTablesSyncApply;
  mTexts.Done := TAtlasRefactoringTextId.EnumTablesSyncDone;
  mTexts.Warning := TAtlasRefactoringTextId.EnumTablesWarning;
  TAtlasIdeNamedRefactoring.ExecuteWithoutName(AServices, ASession, AArgumentsJson, mTexts, APolicy,
    AMessage);
end;

end.
