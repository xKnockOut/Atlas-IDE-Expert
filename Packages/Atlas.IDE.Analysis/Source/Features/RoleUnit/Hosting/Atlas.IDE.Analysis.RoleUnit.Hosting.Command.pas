/// <summary>Assistent „Unit nach Architekturrolle“ in der IDE: schlägt Angaben vor, zeigt den Dialog und legt die Unit
/// an.</summary>
/// <remarks>
/// Assistent „Unit nach Architekturrolle“ in Datei › Neu › Weitere (#1821):
/// liest die Ausgabeartefakte aus "rules" der Projektdatei
/// (architecture-role-import.prefixes), schlägt Ausgabeartefakt und Feature
/// der Unit im Editor vor, zeigt den Dialog und legt die Unit im aktiven
/// Projekt an: neben Units derselben Rolle bzw. desselben Features, sonst im
/// Ordner des Projekts; mit dem Contract des Features in uses, wenn es ihn in
/// der Projektgruppe gibt. Die Regeln (IAtlasRoleUnitRules) und die Dienste von
/// Base (Projektdatei, Dateien der Gruppe, Meldungsansicht, Anlegen) setzt die
/// Shell über Use und nimmt sie beim Abmelden zurück. Ohne Projekt eine Zeile
/// in der Meldungsansicht. Hauptthread.</remarks>
unit Atlas.IDE.Analysis.RoleUnit.Hosting.Command;

interface

uses
  Atlas.IDE.Analysis.RoleUnit.Contract;

type
  TAtlasIdeRoleUnit = class
  private class var
    FRules: IAtlasRoleUnitRules;
    FServices: TAtlasRoleUnitServices;
  public
    /// <summary>Regeln und Dienste setzen; nil und Default(TAtlasRoleUnitServices) nehmen sie zurück.</summary>
    class procedure Use(const ARules: IAtlasRoleUnitRules; const AServices: TAtlasRoleUnitServices); static;
    /// <summary>Assistent ausführen; nichts, solange keine Regeln gesetzt sind.</summary>
    class procedure Execute; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Texts,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Dialog;

/// <summary>Ausgabeartefakte aus atlas.json des aktiven Projekts.</summary>
function ProjectPrefixes: TArray<string>;
var
  mRules: string;
begin
  Result := nil;
  mRules := TAtlasIdeRoleUnit.FServices.ProjectRules();
  if mRules <> '' then
  begin
    Result := TAtlasIdeRoleUnit.FRules.Prefixes(mRules);
  end;
end;

/// <summary>Vorschlag: Ausgabeartefakt und Feature der Unit im Editor, sonst das erste Ausgabeartefakt.</summary>
function Proposal(const APrefixes: TArray<string>): TAtlasRoleUnitInput;
var
  mUnit: string;
  mParts: TArray<string>;
begin
  Result := Default(TAtlasRoleUnitInput);
  mUnit := TAtlasEditorBuffer.ActiveUnitName;
  Result.Prefix := TAtlasIdeRoleUnit.FRules.PrefixOf(mUnit, APrefixes);
  if Result.Prefix <> '' then
  begin
    mParts := Copy(mUnit, Length(Result.Prefix) + 2, MaxInt).Split(['.']);
    if Length(mParts) > 1 then
    begin
      Result.Feature := mParts[0];
    end;
  end
  else if Length(APrefixes) > 0 then
  begin
    Result.Prefix := APrefixes[0];
  end;
end;

function HasUnit(const AFiles: TArray<string>; const AUnitName: string): Boolean;
var
  mFile: string;
begin
  for mFile in AFiles do
  begin
    if SameText(ChangeFileExt(ExtractFileName(mFile), ''), AUnitName) and
      SameText(ExtractFileExt(mFile), '.pas') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasIdeRoleUnit }

class procedure TAtlasIdeRoleUnit.Use(const ARules: IAtlasRoleUnitRules; const AServices: TAtlasRoleUnitServices);
begin
  FRules := ARules;
  FServices := AServices;
end;

class procedure TAtlasIdeRoleUnit.Execute;
var
  mProject: IOTAProject;
  mPrefixes, mFiles: TArray<string>;
  mInput: TAtlasRoleUnitInput;
  mOwn, mForeign, mText, mFileName, mError: string;
begin
  if FRules = nil then
  begin
    Exit;
  end;
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    FServices.Message(TAtlasStrings.Text(TAtlasTextId.WelcomeSetupNewNoProject));
    Exit;
  end;
  mPrefixes := ProjectPrefixes;
  mInput := Proposal(mPrefixes);
  if not TAtlasRoleUnitDialog.Execute(FRules, mPrefixes, mInput) then
  begin
    Exit;
  end;
  mFiles := FServices.GroupFiles();
  TAtlasRoleUnitDialog.ImportTexts(FRules, mInput.Role, mOwn, mForeign);
  mText := FRules.UnitText(mInput, HasUnit(mFiles, FRules.ContractUnit(mInput)), mOwn, mForeign, sLineBreak);
  mFileName := FRules.FolderFor(mInput, mFiles, ExtractFilePath(mProject.FileName)) + FRules.UnitName(mInput) +
    '.pas';
  if not FServices.CreateUnit(mFileName, mText, mError) then
  begin
    FServices.Message(TAtlasRoleUnitStrings.Fmt(TAtlasRoleUnitTextId.RoleUnitFailed, [mError]));
  end;
end;

end.
