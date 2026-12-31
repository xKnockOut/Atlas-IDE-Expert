/// <summary>Einträge "hidden" der Teamdatei .atlas für „Ausblenden“: Ort der Datei, Eintrag hinzufügen und
/// entfernen.</summary>
/// <remarks>
/// Einträge "hidden" der Teamdatei .atlas für „Ausblenden“ (#628), aus
/// Atlas.IDE.Editor.Hide.Hosting.Service gelöst: Ort der Datei, Eintrag hinzufügen und
/// zurücknehmen. Eine neue Datei entsteht wie bei „Projektdatei öffnen“
/// (UTF-8 ohne BOM, mit Gerüst).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Editor.Hide.TeamFile;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.HiddenPlaces,
  Atlas.IDE.Editor.Hide.Contract;

type
  /// <summary>Teamdatei des aktiven Projekts; setzt die Shell ein.</summary>
  TAtlasHideProjectFile = record
    /// <summary>Pfad der .atlas des aktiven Projekts (vorhandene Datei, sonst neben der .dproj); ohne Projekt leer.
    /// </summary>
    TargetFile: TFunc<string>;
    /// <summary>Ordner der geladenen .atlas, ohne geladene Datei leer.</summary>
    LoadedFolder: TFunc<string>;
    /// <summary>Teamdatei neu lesen.</summary>
    Refresh: TProc;
  end;

  TAtlasIdeHideTeamFile = class
  public
    /// <summary>Ordner der .atlas des aktiven Projekts (vorhandene Datei, sonst neben der .dproj); AFileName ist
    /// der Pfad der Datei. Ohne Projekt beide leer.</summary>
    class function Folder(const AProject: TAtlasHideProjectFile; out AFileName: string): string; static;
    /// <summary>Trägt APlace ein; AFileName ist die geschriebene Datei. False mit dem Grund in AFailure, wenn die
    /// Teamdatei aus ist, kein Projekt offen ist, APlace schon drinsteht oder das Schreiben scheitert (Meldung in
    /// AError).</summary>
    class function Add(const AProject: TAtlasHideProjectFile; const APlace: TAtlasHiddenPlace; out AFileName: string;
      out AFailure: TAtlasHideTeamFileFailure; out AError: string): Boolean; static;
    /// <summary>Nimmt APlace aus AFileName wieder heraus; False, wenn die Datei fehlt.</summary>
    class function Remove(const AProject: TAtlasHideProjectFile; const AFileName: string;
      const APlace: TAtlasHiddenPlace): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.Editor.Settings;

/// <summary>Inhalt von AFileName oder eine leere Datei in UTF-8 ohne BOM.</summary>
function LoadOrNew(const AFileName: string): TAtlasTextFileContent;
begin
  if FileExists(AFileName) then
  begin
    Result := TAtlasTextFile.Load(AFileName);
  end
  else
  begin
    Result := Default(TAtlasTextFileContent);
    Result.Encoding := TAtlasTextEncoding.Utf8;
  end;
end;

/// <summary>Schreibt APlace in AFileName; False mit dem Grund in AFailure, wenn es schon drinsteht oder das
/// Schreiben scheitert (Meldung in AError).</summary>
function WritePlace(const AFileName: string; const APlace: TAtlasHiddenPlace; out AFailure: TAtlasHideTeamFileFailure;
  out AError: string): Boolean;
var
  mContent: TAtlasTextFileContent;
  mUpdated: string;
begin
  Result := False;
  AFailure := TAtlasHideTeamFileFailure.None;
  AError := '';
  try
    mContent := LoadOrNew(AFileName);
    mUpdated := TAtlasHiddenPlaces.AddTo(mContent.Text, TAtlasTeamFile.Skeleton, APlace);
    if mUpdated = mContent.Text then
    begin
      AFailure := TAtlasHideTeamFileFailure.AlreadyHidden;
      Exit;
    end;
    mContent.Text := mUpdated;
    TAtlasTextFile.Save(AFileName, mContent);
    Result := True;
  except
    on E: Exception do
    begin
      AFailure := TAtlasHideTeamFileFailure.WriteFailed;
      AError := E.Message;
    end;
  end;
end;

{ TAtlasIdeHideTeamFile }

class function TAtlasIdeHideTeamFile.Folder(const AProject: TAtlasHideProjectFile; out AFileName: string): string;
begin
  // Vorhandene .atlas des aktiven Projekts, sonst neben der .dproj (wie „Projektdatei öffnen“).
  AFileName := AProject.TargetFile();
  Result := AProject.LoadedFolder();
  if Result = '' then
  begin
    Result := ExtractFileDir(AFileName);
  end;
end;

class function TAtlasIdeHideTeamFile.Add(const AProject: TAtlasHideProjectFile; const APlace: TAtlasHiddenPlace;
  out AFileName: string; out AFailure: TAtlasHideTeamFileFailure; out AError: string): Boolean;
begin
  Result := False;
  AFileName := '';
  AError := '';
  if not (TAtlasEditorSettings.Current.Enabled and TAtlasEditorSettings.Current.TeamFile) then
  begin
    AFailure := TAtlasHideTeamFileFailure.TeamFileOff;
    Exit;
  end;
  Folder(AProject, AFileName);
  if AFileName = '' then
  begin
    AFailure := TAtlasHideTeamFileFailure.NoProject;
    Exit;
  end;
  Result := WritePlace(AFileName, APlace, AFailure, AError);
  if Result then
  begin
    AProject.Refresh();
  end;
end;

class function TAtlasIdeHideTeamFile.Remove(const AProject: TAtlasHideProjectFile; const AFileName: string;
  const APlace: TAtlasHiddenPlace): Boolean;
var
  mContent: TAtlasTextFileContent;
  mUpdated: string;
begin
  Result := FileExists(AFileName);
  if not Result then
  begin
    Exit;
  end;
  mContent := TAtlasTextFile.Load(AFileName);
  mUpdated := TAtlasHiddenPlaces.RemoveFrom(mContent.Text, APlace);
  if mUpdated <> mContent.Text then
  begin
    mContent.Text := mUpdated;
    TAtlasTextFile.Save(AFileName, mContent);
  end;
  AProject.Refresh();
end;

end.
