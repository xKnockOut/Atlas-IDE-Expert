/// <summary>„Unit nicht gefunden“: Suchpfad ergänzen oder die Datei ins Projekt aufnehmen (#550).</summary>
/// <remarks>
/// Der Server bietet die Code-Aktionen auf F2613 und F1026 des letzten Compilerlaufs an (refactoring.missingUnit); die
/// Projektoptionen ändert das Plugin in der IDE (IAtlasRefactoringProjects), damit sie sie gleich kennt (#396):
///   - atlas.addSearchPath: Ordner vorn in DCC_UnitSearchPath der genannten
///     Konfiguration bzw. der Basis; das Projekt gilt danach als geändert.
///   - atlas.addUnitToProject: Datei ins Projekt aufnehmen.
///   - atlas.showInfo: Hinweis im Dialog und in der Meldungsansicht.
/// Argumente und neue Liste in Atlas.IDE.Editor.Refactoring.Internals.MissingUnit. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.MissingUnitAction;

interface

uses
  Atlas.IDE.Editor.Refactoring.Contract,
  System.SysUtils;

type
  TAtlasIdeMissingUnit = class
  public const
    cSearchPathCommand = 'atlas.addSearchPath';
    cAddUnitCommand = 'atlas.addUnitToProject';
    cInfoCommand = 'atlas.showInfo';
  public
    /// <summary>atlas.addSearchPath; AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure AddSearchPath(const AServices: TAtlasRefactoringServices; const AArgumentsJson: string;
      const AMessage: TProc<string>); static;
    /// <summary>atlas.addUnitToProject.</summary>
    class procedure AddUnit(const AServices: TAtlasRefactoringServices; const AArgumentsJson: string;
      const AMessage: TProc<string>); static;
    /// <summary>atlas.showInfo.</summary>
    class procedure ShowInfo(const AServices: TAtlasRefactoringServices; const AArgumentsJson: string;
      const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Editor.Refactoring.Internals.MissingUnit;

/// <summary>Trägt den Ordner von ARequest in die Konfiguration AConfiguration ein; False mit Meldung, wenn er schon
/// (auch geerbt) drinsteht oder die IDE ablehnt. ALabel: Name der Konfiguration für die Meldung.</summary>
function WriteSearchPath(const AProjects: IAtlasRefactoringProjects; const AProject: string;
  const ARequest: TAtlasSearchPathRequest; const ALabel: string; const AMessage: TProc<string>): Boolean;
var
  mRaw: string;
begin
  Result := False;
  try
    // Mit Geerbtem: Steht der Ordner schon in der Basis, braucht ihn die Konfiguration nicht noch einmal.
    if TAtlasSearchPaths.Contains(AProjects.OptionValue(AProject, ARequest.Config, TAtlasSearchPaths.cOptionName,
      True), ARequest.Folder) then
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitSearchPathPresent, [ARequest.Folder,
        ALabel, ExtractFileName(AProject)]));
      Exit;
    end;
    mRaw := AProjects.OptionValue(AProject, ARequest.Config, TAtlasSearchPaths.cOptionName, False);
    AProjects.SetOption(AProject, ARequest.Config, TAtlasSearchPaths.cOptionName,
      TAtlasSearchPaths.WithFolder(mRaw, ARequest.Folder, ARequest.Config = ''));
    Result := True;
  except
    on E: Exception do
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitSearchPathFailed, [E.Message]));
    end;
  end;
end;

/// <summary>Projekte der IDE, wenn AProject zur Gruppe gehört; sonst nil mit Meldung.</summary>
function ProjectsWith(const AServices: TAtlasRefactoringServices; const AProject: string;
  const AMessage: TProc<string>): IAtlasRefactoringProjects;
begin
  Result := AServices.Projects;
  if (Result <> nil) and not Result.HasProject(AProject) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitNoProject, [ExtractFileName(AProject)]));
    Result := nil;
  end;
end;

{ TAtlasIdeMissingUnit }

class procedure TAtlasIdeMissingUnit.AddSearchPath(const AServices: TAtlasRefactoringServices;
  const AArgumentsJson: string; const AMessage: TProc<string>);
var
  mRequest: TAtlasSearchPathRequest;
  mProjects: IAtlasRefactoringProjects;
  mLabel: string;
begin
  if not TAtlasSearchPathRequest.TryParse(AArgumentsJson, mRequest) then
  begin
    Exit;
  end;
  mProjects := ProjectsWith(AServices, mRequest.ProjectFile, AMessage);
  if mProjects = nil then
  begin
    Exit;
  end;
  mLabel := mRequest.Config;
  if mLabel = '' then
  begin
    mLabel := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MissingUnitAllConfigs);
  end;
  if not mProjects.HasConfiguration(mRequest.ProjectFile, mRequest.Config) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitConfigNotFound, [mRequest.Config,
      ExtractFileName(mRequest.ProjectFile)]));
    Exit;
  end;
  if WriteSearchPath(mProjects, mRequest.ProjectFile, mRequest, mLabel, AMessage) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitSearchPathDone, [mLabel,
      ExtractFileName(mRequest.ProjectFile), mRequest.Folder]));
  end;
end;

class procedure TAtlasIdeMissingUnit.AddUnit(const AServices: TAtlasRefactoringServices; const AArgumentsJson: string;
  const AMessage: TProc<string>);
var
  mRequest: TAtlasAddUnitRequest;
  mProjects: IAtlasRefactoringProjects;
begin
  if not TAtlasAddUnitRequest.TryParse(AArgumentsJson, mRequest) then
  begin
    Exit;
  end;
  mProjects := ProjectsWith(AServices, mRequest.ProjectFile, AMessage);
  if mProjects = nil then
  begin
    Exit;
  end;
  if mProjects.ContainsFile(mRequest.ProjectFile, mRequest.FileName) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitAlreadyInProject,
      [ExtractFileName(mRequest.FileName), ExtractFileName(mRequest.ProjectFile)]));
    Exit;
  end;
  try
    mProjects.AddFile(mRequest.ProjectFile, mRequest.FileName);
  except
    on E: Exception do
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitAddFailed,
        [ExtractFileName(mRequest.FileName), E.Message]));
      Exit;
    end;
  end;
  AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitAdded, [ExtractFileName(mRequest.FileName),
    ExtractFileName(mRequest.ProjectFile)]));
end;

class procedure TAtlasIdeMissingUnit.ShowInfo(const AServices: TAtlasRefactoringServices; const AArgumentsJson: string;
  const AMessage: TProc<string>);
var
  mText: string;
  mDialogs: IAtlasRefactoringDialogs;
begin
  if not TAtlasSearchPaths.TryParseInfo(AArgumentsJson, mText) then
  begin
    Exit;
  end;
  AMessage(mText);
  // Die Liste der durchsuchten Orte ist zu lang für die Meldungsansicht allein.
  mDialogs := AServices.Dialogs;
  if mDialogs <> nil then
  begin
    mDialogs.Inform(StringReplace(mText, '; ', sLineBreak, [rfReplaceAll]));
  end;
end;

end.
