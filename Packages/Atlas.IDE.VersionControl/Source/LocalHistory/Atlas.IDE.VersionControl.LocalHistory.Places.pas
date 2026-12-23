/// <summary>Ort des lokalen Verlaufs: Ordner, Ausgabeordner, Projektdateien und Masken aus dem, was die IDE über die
/// geöffneten Projekte weiß.</summary>
/// <remarks>
/// #4005, ohne Dateizugriff und Open Tools API. Der Ordner ist die Wurzel der Arbeitskopie des aktiven Projekts, ohne
/// eine der Ordner der Projektgruppe, sonst der des Projekts. Die Gruppe zählt nur, wenn das Projekt darunter liegt:
/// Sonst hielte der Verlauf gerade die Dateien nicht fest, an denen gearbeitet wird. Aus demselben Grund ist ein Ordner
/// kein Ausgabeordner, in oder unter dem ein Projekt liegt.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Places;

interface

type
  /// <summary>Was die IDE über ein geöffnetes Projekt weiß.</summary>
  TAtlasLocalHistoryProject = record
    /// <summary>Projektdatei mit vollem Pfad.</summary>
    FileName: string;
    /// <summary>Aktive Plattform.</summary>
    Platform: string;
    /// <summary>Aktive Konfiguration.</summary>
    Configuration: string;
    /// <summary>Ausgabeordner wie in den Projektoptionen, mit $(…) und relativ zum Projekt.</summary>
    Outputs: TArray<string>;
  end;

  /// <summary>Rechnet den Ort des Verlaufs aus.</summary>
  TAtlasLocalHistoryPlaces = class
  private
    /// <summary>Liegt eins der Projekte AProjects in oder unter AFolder?</summary>
    class function HoldsProject(const AFolder: string; const AProjects: TArray<TAtlasLocalHistoryProject>): Boolean;
      static;
  public
    /// <summary>Ordner des Verlaufs zum aktiven Projekt AProject mit der gespeicherten Projektgruppe AGroup und der
    /// Wurzel der Arbeitskopie AWorkingCopy (beide '' ohne); '' ohne Projekt.</summary>
    class function RootOf(const AProject, AGroup, AWorkingCopy: string): string; static;
    /// <summary>Liegt AFileName in oder unter AFolder?</summary>
    class function Contains(const AFolder, AFileName: string): Boolean; static;
    /// <summary>Ausgabeordner der Projekte AProjects mit vollem Pfad, jeder einmal; Werte mit unbekannten Variablen
    /// fallen weg.</summary>
    class function OutputFolders(const AProjects: TArray<TAtlasLocalHistoryProject>): TArray<string>; static;
    /// <summary>Dateien, die eine Marke mitnimmt: die Projektgruppe AGroup ('' ohne) und je Projekt aus AProjects die
    /// Projektdatei mit ihrem Quelltext; ob es sie gibt, prüft die Ablage.</summary>
    class function ProjectFiles(const AGroup: string; const AProjects: TArray<string>): TArray<string>; static;
    /// <summary>Masken aus der Einstellung vcs.localHistory.exclude.</summary>
    class function Masks(const AText: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Names,
  Atlas.Plugin.Projects.PathCheck;

const
  /// <summary>Endungen der Quelltexte, die zu einer Projektdatei gehören können.</summary>
  cSourceExtensions: array[0..1] of string = ('.dpr', '.dpk');
  /// <summary>Trenner zwischen zwei Masken.</summary>
  cMaskSeparator = ';';

/// <summary>Schlüssel von AFolder mit Trenner am Ende; '' ohne Ordner.</summary>
function PrefixOf(const AFolder: string): string;
begin
  Result := TTextNames.FolderKey(AFolder);
  if (Result <> '') and not Result.EndsWith('\') then
  begin
    Result := Result + '\';
  end;
end;

{ TAtlasLocalHistoryPlaces }

class function TAtlasLocalHistoryPlaces.Contains(const AFolder, AFileName: string): Boolean;
var
  mFolder: string;
begin
  mFolder := PrefixOf(AFolder);
  Result := (mFolder <> '') and TTextNames.FolderKey(AFileName).StartsWith(mFolder);
end;

class function TAtlasLocalHistoryPlaces.RootOf(const AProject, AGroup, AWorkingCopy: string): string;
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
    if Contains(mGroupFolder, AProject) then
    begin
      Result := mGroupFolder;
    end;
  end;
end;

class function TAtlasLocalHistoryPlaces.HoldsProject(const AFolder: string;
  const AProjects: TArray<TAtlasLocalHistoryProject>): Boolean;
var
  mProject: TAtlasLocalHistoryProject;
begin
  Result := False;
  for mProject in AProjects do
  begin
    Result := Result or Contains(AFolder, mProject.FileName);
  end;
end;

class function TAtlasLocalHistoryPlaces.OutputFolders(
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
      mFolder := TAtlasPathCheck.ExpandPath(mOutput, ExtractFileDir(mProject.FileName), mVariable);
      if (mFolder <> '') and not HoldsProject(mFolder, AProjects) and not MatchText(mFolder, Result) then
      begin
        Result := Result + [mFolder];
      end;
    end;
  end;
end;

class function TAtlasLocalHistoryPlaces.ProjectFiles(const AGroup: string;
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

class function TAtlasLocalHistoryPlaces.Masks(const AText: string): TArray<string>;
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
