/// <summary>Code-Aktion „Interface aus … herauslösen …“: Kandidaten holen, Dialog zeigen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Client-Befehl atlas.extractInterface (#664) auf der Kopfzeile einer Klasse, mit URI und Position. Den Ablauf
/// (Kandidaten, Dialog mit Name, Ziel-Unit und Mitgliedern, Vorschau, Übernehmen, Sprung in die Unit mit dem Interface)
/// führt TAtlasIdeClassExtraction. Abbrüche (Name vergeben, Kreisverweis, ungültige Auswahl) meldet der Server als
/// Fehler; mit refactoring.extractInterface = false bietet er die Aktion nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ExtractInterfaceAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeExtractInterface = class
  public const
    cClientCommand = 'atlas.extractInterface';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position]); ASession: laufende Sitzung oder nil;
    /// AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
    /// <summary>Wie Execute; APreselect hakt im Dialog genau diese Mitglieder an (Gliederung, #2578).</summary>
    class procedure ExecuteWith(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; const APreselect: TArray<string>; APolicy: TAtlasUnopenedPolicy;
      const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Contract.Extraction,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.IDE.Editor.Refactoring.Internals.ClassExtractionAction;

const
  cPrepareCommand = 'atlas.server.extractInterface.prepare';
  cApplyCommand = 'atlas.server.extractInterface';
  // Typen der Signaturen auflösen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>Zweiter Schritt: Befehl, Zählwert und Texte.</summary>
function ApplyStep: TAtlasClassExtractionStep;
begin
  Result := Default(TAtlasClassExtractionStep);
  Result.Command := cApplyCommand;
  Result.TimeoutMs := cTimeoutMs;
  Result.CountKey := 'methods';
  Result.Failed := TAtlasRefactoringTextId.ExtractIntfFailed;
  Result.Nothing := TAtlasRefactoringTextId.ExtractIntfNothing;
  Result.PreviewHint := TAtlasRefactoringTextId.ExtractIntfPreviewHint;
  Result.Apply := TAtlasRefactoringTextId.ExtractIntfApply;
  Result.Done := TAtlasRefactoringTextId.ExtractIntfDone;
end;

{ TAtlasIdeExtractInterface }

class procedure TAtlasIdeExtractInterface.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
begin
  ExecuteWith(AServices, ASession, AArgumentsJson, nil, APolicy, AMessage);
end;

class procedure TAtlasIdeExtractInterface.ExecuteWith(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; const APreselect: TArray<string>; APolicy: TAtlasUnopenedPolicy;
  const AMessage: TProc<string>);
var
  mChoice: TAtlasClassExtractionChoice;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not TAtlasIdeClassExtraction.Choose(AServices, ASession, TAtlasServerEditCommand.Create(cPrepareCommand,
    AArgumentsJson, cTimeoutMs, TAtlasRefactoringTextId.ExtractIntfFailed),
    TAtlasClassExtractionDialog.Create(
    function(const AModel: IAtlasClassExtractionModel): string
    begin
      Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractIntfTitle, [AModel.Source.SourceClass]);
    end, APreselect), AMessage, mChoice) then
  begin
    Exit;
  end;
  TAtlasIdeClassExtraction.Complete(AServices, ASession, ApplyStep, mChoice, APolicy, AMessage);
end;

end.
