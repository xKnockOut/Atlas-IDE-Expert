/// <summary>Ort des lokalen Verlaufs: Ordner, Ausgabeordner, Projektdateien und Masken aus dem, was die IDE über die
/// geöffneten Projekte weiß.</summary>
/// <remarks>
/// #4005, ohne Dateizugriff und Open Tools API. Der Ordner ist die Wurzel der Arbeitskopie des aktiven Projekts, ohne
/// eine der Ordner der Projektgruppe, sonst der des Projekts. Die Gruppe zählt nur, wenn das Projekt darunter liegt:
/// Sonst hielte der Verlauf gerade die Dateien nicht fest, an denen gearbeitet wird. Aus demselben Grund ist ein Ordner
/// kein Ausgabeordner, in oder unter dem ein Projekt liegt.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Providers.Places;

interface

uses
  Atlas.IDE.VersionControl.LocalHistory.Contract.Places;

type
  /// <summary>IAtlasLocalHistoryPlaces allein aus den übergebenen Pfaden, ohne eigenen Zustand.</summary>
  TAtlasLocalHistoryPlaces = class(TInterfacedObject, IAtlasLocalHistoryPlaces)
  private
    /// <summary>Liegt eins der Projekte AProjects in oder unter AFolder?</summary>
    function HoldsProject(const AFolder: string; const AProjects: TArray<TAtlasLocalHistoryProject>): Boolean;
  public
    /// <inheritdoc/>
    function RootOf(const AProject, AGroup, AWorkingCopy: string): string;
    /// <inheritdoc/>
    function Contains(const AFolder, AFileName: string): Boolean;
    /// <inheritdoc/>
    function OutputFolders(const AProjects: TArray<TAtlasLocalHistoryProject>): TArray<string>;
    /// <inheritdoc/>
    function ProjectFiles(const AGroup: string; const AProjects: TArray<string>): TArray<string>;
    /// <inheritdoc/>
    function Masks(const AText: string): TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Projects.PathMacros;

const
  /// <summary>Endungen der Quelltexte, die zu einer Projektdatei gehören können.</summary>
  cSourceExtensions: array[0..1] of string = ('.dpr', '.dpk');
  /// <summary>Trenner zwischen zwei Masken.</summary>
  cMaskSeparator = ';';

{ TAtlasLocalHistoryPlaces }

function TAtlasLocalHistoryPlaces.Contains(const AFolder, AFileName: string): Boolean;
begin
  Result := TPathKeys.IsInside(AFileName, AFolder);
end;

function TAtlasLocalHistoryPlaces.RootOf(const AProject, AGroup, AWorkingCopy: string): string;
var
  mGroupFolder: string;
begin
  if AProject = '' then
  begin
    Exit('');
  end;
  Result := AWorkingCopy;
  if Result = '' then
  begin
    Result := ExtractFileDir(AProject);
    mGroupFolder := ExtractFileDir(AGroup);
    if TPathKeys.IsInside(AProject, mGroupFolder) then
    begin
      Result := mGroupFolder;
    end;
  end;
end;

function TAtlasLocalHistoryPlaces.HoldsProject(const AFolder: string;
  const AProjects: TArray<TAtlasLocalHistoryProject>): Boolean;
var
  mProject: TAtlasLocalHistoryProject;
begin
  Result := False;
  for mProject in AProjects do
  begin
    Result := Result or TPathKeys.IsInside(mProject.FileName, AFolder);
  end;
end;

function TAtlasLocalHistoryPlaces.OutputFolders(
  const AProjects: TArray<TAtlasLocalHistoryProject>): TArray<string>;
var
  mProject: TAtlasLocalHistoryProject;
  mMacros: TAtlasPathMacros;
  mVariable: TAtlasPathVariable;
  mOutput, mFolder: string;
begin
  Result := nil;
  for mProject in AProjects do
  begin
    mMacros := TAtlasPathMacros.Create(nil);
    mMacros.AddProject(mProject.FileName, mProject.Platform, mProject.Configuration);
    // Mit (): Variable liefert eine Funktion; ohne Klammern wäre es die Methode selbst.
    mVariable := mMacros.Variable();
    for mOutput in mProject.Outputs do
    begin
      mFolder := TAtlasPathExpansion.ExpandPath(mOutput, ExtractFileDir(mProject.FileName), mVariable);
      if (mFolder <> '') and not HoldsProject(mFolder, AProjects) and not MatchText(mFolder, Result) then
      begin
        Result := Result + [mFolder];
      end;
    end;
  end;
end;

function TAtlasLocalHistoryPlaces.ProjectFiles(const AGroup: string;
  const AProjects: TArray<string>): TArray<string>;
var
  mProject, mExtension: string;
begin
  Result := nil;
  if AGroup <> '' then
  begin
    Result := TArray<string>.Create(AGroup);
  end;
  for mProject in AProjects do
  begin
    Result := Result + [mProject];
    for mExtension in cSourceExtensions do
    begin
      Result := Result + [ChangeFileExt(mProject, mExtension)];
    end;
  end;
end;

function TAtlasLocalHistoryPlaces.Masks(const AText: string): TArray<string>;
var
  mPart: string;
begin
  Result := nil;
  for mPart in AText.Split([cMaskSeparator]) do
  begin
    if Trim(mPart) <> '' then
    begin
      Result := Result + [Trim(mPart)];
    end;
  end;
end;

end.
