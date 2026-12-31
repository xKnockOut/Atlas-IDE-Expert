/// <summary>Code-Aktion „Basisklasse aus … herauslösen …“: Kandidaten holen, Dialog zeigen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Client-Befehl atlas.extractSuperclass (#713) auf der Kopfzeile einer Klasse, mit URI und Position. Der Dialog fragt
/// nach Name, Ziel-Unit und Mitgliedern (Methoden wahlweise nur abstrakt, Abhängigkeiten mitnehmen); den Ablauf bis zum
/// Sprung in die Basisklasse führt TAtlasIdeClassExtraction. Abbrüche (Name vergeben, fehlende Abhängigkeit,
/// Kreisverweis) meldet der Server als Fehler; mit refactoring.extractSuperclass = false bietet er die Aktion nicht an.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ExtractSuperclassAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeExtractSuperclass = class
  public const
    cClientCommand = 'atlas.extractSuperclass';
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
  cPrepareCommand = 'atlas.server.extractSuperclass.prepare';
  cApplyCommand = 'atlas.server.extractSuperclass';
  // Namen für die neue Unit auflösen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>Zweiter Schritt: Befehl, Zählwert und Texte.</summary>
function ApplyStep: TAtlasClassExtractionStep;
begin
  Result := Default(TAtlasClassExtractionStep);
  Result.Command := cApplyCommand;
  Result.TimeoutMs := cTimeoutMs;
  Result.CountKey := 'moved';
  Result.JumpToLine := True;
  Result.Failed := TAtlasRefactoringTextId.ExtractSuperFailed;
  Result.Nothing := TAtlasRefactoringTextId.ExtractSuperNothing;
  Result.PreviewHint := TAtlasRefactoringTextId.ExtractSuperPreviewHint;
  Result.Apply := TAtlasRefactoringTextId.ExtractIntfApply;
  Result.Done := TAtlasRefactoringTextId.ExtractSuperDone;
end;

{ TAtlasIdeExtractSuperclass }

class procedure TAtlasIdeExtractSuperclass.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
begin
  ExecuteWith(AServices, ASession, AArgumentsJson, nil, APolicy, AMessage);
end;

class procedure TAtlasIdeExtractSuperclass.ExecuteWith(const AServices: TAtlasRefactoringServices;
  ASession: TLspSession; const AArgumentsJson: string; const APreselect: TArray<string>; APolicy: TAtlasUnopenedPolicy;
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
    AArgumentsJson, cTimeoutMs, TAtlasRefactoringTextId.ExtractSuperFailed),
    TAtlasClassExtractionDialog.Create(
    function(const AModel: IAtlasClassExtractionModel): string
    begin
      Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractSuperTitle, [AModel.Source.SourceClass]);
    end, APreselect), AMessage, mChoice) then
  begin
    Exit;
  end;
  TAtlasIdeClassExtraction.Complete(AServices, ASession, ApplyStep, mChoice, APolicy, AMessage);
end;

end.
