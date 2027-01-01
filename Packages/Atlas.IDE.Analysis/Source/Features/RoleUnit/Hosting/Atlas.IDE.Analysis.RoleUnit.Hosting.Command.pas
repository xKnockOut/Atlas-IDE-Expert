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
/// Base (Projektdatei, Dateien der Gruppe, Meldungsansicht, Anlegen) reicht die
/// Shell im Konstruktor herein. Ohne Projekt eine Zeile
/// in der Meldungsansicht. Hauptthread.</remarks>
unit Atlas.IDE.Analysis.RoleUnit.Hosting.Command;

interface

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Analysis.RoleUnit.Contract;

type
  /// <summary>Assistent „Unit nach Architekturrolle“; gehört der Shell.</summary>
  TAtlasIdeRoleUnit = class
  private
    FRules: IAtlasRoleUnitRules;
    FServices: TAtlasRoleUnitServices;
    /// <summary>Gilt, solange dieses Objekt lebt: Execute prüft es nach dem modalen Dialog.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Ausgabeartefakte aus atlas.json des aktiven Projekts.</summary>
    function ProjectPrefixes: TArray<string>;
    /// <summary>Vorschlag: Ausgabeartefakt und Feature der Unit im Editor, sonst das erste Ausgabeartefakt.</summary>
    function Proposal(const APrefixes: TArray<string>): TAtlasRoleUnitInput;
  public
    /// <summary>ARules: Regeln des Assistenten; AServices: Dienste von Base.</summary>
    constructor Create(const ARules: IAtlasRoleUnitRules; const AServices: TAtlasRoleUnitServices);
    /// <summary>Ein noch offener Dialog legt danach nichts mehr an.</summary>
    destructor Destroy; override;
    /// <summary>Assistent ausführen.</summary>
    procedure Execute;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Texts,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Dialog;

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

constructor TAtlasIdeRoleUnit.Create(const ARules: IAtlasRoleUnitRules; const AServices: TAtlasRoleUnitServices);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FRules := ARules;
  FServices := AServices;
end;

destructor TAtlasIdeRoleUnit.Destroy;
begin
  FAlive.Kill;
  inherited Destroy;
end;

function TAtlasIdeRoleUnit.ProjectPrefixes: TArray<string>;
var
  mRules: string;
begin
  Result := nil;
  mRules := FServices.ProjectRules();
  if mRules <> '' then
  begin
    Result := FRules.Prefixes(mRules);
  end;
end;

function TAtlasIdeRoleUnit.Proposal(const APrefixes: TArray<string>): TAtlasRoleUnitInput;
var
  mUnit: string;
  mParts: TArray<string>;
begin
  Result := Default(TAtlasRoleUnitInput);
  mUnit := TAtlasEditorBuffer.ActiveUnitName;
  Result.Prefix := FRules.PrefixOf(mUnit, APrefixes);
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

procedure TAtlasIdeRoleUnit.Execute;
var
  mProject: IOTAProject;
  mPrefixes, mFiles: TArray<string>;
  mInput: TAtlasRoleUnitInput;
  mOwn, mForeign, mText, mFileName, mError: string;
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    FServices.Message(TAtlasStrings.Text(TAtlasTextId.WelcomeSetupNewNoProject));
    Exit;
  end;
  mPrefixes := ProjectPrefixes;
  mInput := Proposal(mPrefixes);
  // Wird das Modul bei offenem Dialog entladen, gibt es dieses Objekt danach nicht mehr.
  if not TAtlasRoleUnitDialog.Execute(FRules, mPrefixes, mInput) or not mAlive.Alive then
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
