/// <summary>Code-Aktion „Klasse aus … herauslösen …“: Kandidaten holen, Dialog zeigen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Client-Befehl atlas.extractClass (#2151) auf dem Kopf oder einem Mitglied einer Klasse, mit URI und Position. Der
/// Dialog fragt nach Name, Ziel-Unit, Feld der alten Klasse und „Aufrufer umschreiben statt weiterleiten“; den Ablauf
/// bis zum Sprung in die neue Klasse führt TAtlasIdeClassExtraction. Mit refactoring.extractClass = false bietet der
/// Server die Aktion nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ExtractClassAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeExtractClass = class
  public const
    cClientCommand = 'atlas.extractClass';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position]); ASession: laufende Sitzung oder nil;
    /// AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Contract.Extraction,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.IDE.Editor.Refactoring.Internals.ClassExtractionAction;

const
  cPrepareCommand = 'atlas.server.extractClass.prepare';
  cApplyCommand = 'atlas.server.extractClass';
  // Aufrufer im Projekt suchen und Namen für die neue Unit auflösen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>Titel des Dialogs und der Vorschau.</summary>
function TitleOf(const AModel: IAtlasClassExtractionModel): string;
begin
  Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractClassTitle, [AModel.Source.SourceClass]);
end;

/// <summary>Zweiter Schritt: Befehl, Zählwert und Texte.</summary>
function ApplyStep: TAtlasClassExtractionStep;
begin
  Result := Default(TAtlasClassExtractionStep);
  Result.Command := cApplyCommand;
  Result.TimeoutMs := cTimeoutMs;
  Result.JumpToLine := True;
  Result.Failed := TAtlasRefactoringTextId.ExtractClassFailed;
  Result.Nothing := TAtlasRefactoringTextId.ExtractClassNothing;
  Result.PreviewHint := TAtlasRefactoringTextId.ExtractClassPreviewHint;
  Result.Apply := TAtlasRefactoringTextId.ExtractIntfApply;
  Result.Done := TAtlasRefactoringTextId.ExtractClassDone;
end;

{ TAtlasIdeExtractClass }

class procedure TAtlasIdeExtractClass.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mChoice: TAtlasClassExtractionChoice;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not TAtlasIdeClassExtraction.Choose(AServices, ASession, TAtlasServerEditCommand.Create(cPrepareCommand,
    AArgumentsJson, cTimeoutMs, TAtlasRefactoringTextId.ExtractClassFailed), 
    TAtlasClassExtractionDialog.Create(TitleOf, nil), AMessage, mChoice) then
  begin
    Exit;
  end;
  TAtlasIdeClassExtraction.Complete(AServices, ASession, ApplyStep, mChoice, APolicy, AMessage);
end;

end.
