/// <summary>Code-Aktionen „in Vorfahr verschieben …“ und „in Nachfahren verschieben …“ für ein Mitglied.</summary>
/// <remarks>
/// Client-Befehl atlas.moveMember (#675) auf einem Mitglied der Klassendeklaration, mit URI, Position und Richtung.
/// Der Dialog zeigt Ziel bzw. Nachfahren und Mitglieder, nach oben wahlweise abstrakt, nach unten „abstrakt im
/// Vorfahren lassen“; den Ablauf bis zum Sprung in die Zielklasse führt TAtlasIdeClassExtraction. Abbrüche (Name im
/// Ziel vergeben, Nutzung über den Vorfahr-Typ, Kreisverweis) meldet der Server als Fehler; mit
/// refactoring.moveMember = false bietet er die Aktionen nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.MoveMemberAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeMoveMember = class
  public const
    cClientCommand = 'atlas.moveMember';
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
  cPrepareCommand = 'atlas.server.moveMember.prepare';
  cApplyCommand = 'atlas.server.moveMember';
  // Verweise suchen und Namen auflösen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>„… in Vorfahr verschieben“ bzw. „… in Nachfahren verschieben“ je nach Richtung von AModel.</summary>
function TitleOf(const AModel: IAtlasClassExtractionModel): string;
begin
  if AModel.Source.Direction = 'down' then
  begin
    Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MoveDownTitle, [AModel.Source.MemberName]);
  end
  else
  begin
    Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MoveUpTitle, [AModel.Source.MemberName]);
  end;
end;

/// <summary>Zweiter Schritt: Befehl, Zählwert und Texte.</summary>
function ApplyStep: TAtlasClassExtractionStep;
begin
  Result := Default(TAtlasClassExtractionStep);
  Result.Command := cApplyCommand;
  Result.TimeoutMs := cTimeoutMs;
  Result.CountKey := 'moved';
  Result.CountInTexts := True;
  Result.JumpToLine := True;
  Result.Failed := TAtlasRefactoringTextId.MoveMemberFailed;
  Result.Nothing := TAtlasRefactoringTextId.MoveMemberNothing;
  Result.PreviewHint := TAtlasRefactoringTextId.MoveMemberPreviewHint;
  Result.Apply := TAtlasRefactoringTextId.MoveMemberApply;
  Result.Done := TAtlasRefactoringTextId.MoveMemberDone;
end;

{ TAtlasIdeMoveMember }

class procedure TAtlasIdeMoveMember.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
begin
  ExecuteWith(AServices, ASession, AArgumentsJson, nil, APolicy, AMessage);
end;

class procedure TAtlasIdeMoveMember.ExecuteWith(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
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
    AArgumentsJson, cTimeoutMs, TAtlasRefactoringTextId.MoveMemberFailed), 
    TAtlasClassExtractionDialog.Create(TitleOf, APreselect), AMessage, mChoice) then
  begin
    Exit;
  end;
  TAtlasIdeClassExtraction.Complete(AServices, ASession, ApplyStep, mChoice, APolicy, AMessage);
end;

end.
