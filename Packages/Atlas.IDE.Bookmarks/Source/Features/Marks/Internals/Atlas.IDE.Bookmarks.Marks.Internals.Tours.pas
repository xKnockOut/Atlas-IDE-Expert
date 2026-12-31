/// <summary>Code-Rundgänge, Modell und Ablage ohne VCL und OTA: benannte Folgen von Stellen mit Erklärtext.</summary>
/// <remarks>
/// Code-Rundgänge (#2551), Modell und Ablage ohne VCL und Open Tools API: Ein
/// Rundgang ist eine benannte, geordnete Liste von Stellen mit Erklärtext. Jede
/// Stelle ist ein Lesezeichen (TAtlasBookmark, Erklärtext im Namen) und wandert
/// daher wie die Lesezeichen mit dem Code (Methode, Abstand, Zeilentext und
/// Nachbarn); nicht gefundene Schritte sind „nicht gefunden“ (Lost).
/// Ablage: je Rundgang eine Datei atlas-tours/&lt;Name&gt;.json neben der
/// Projektdatei, zum Einchecken (Pfade relativ und mit „/“, Format und
/// unbekannte Felder wie atlas-bookmarks.json, TAtlasBookmarks.LoadFile und
/// SaveFile über TAtlasDataFile: eine neuere Fassung wird weder gelesen noch
/// überschrieben, eine defekte bleibt als .defekt daneben). Der Name des
/// Rundgangs ist der Dateiname; Zeichen, die Windows in Dateinamen ablehnt,
/// werden zu „_“.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.Tours;

interface

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

type
  TAtlasTour = record
    Name: string;
    FileName: string;
    Steps: TAtlasBookmarkList;
    /// <summary>Schritte.</summary>
    function Count: Integer;
  end;

  TAtlasTours = class
  public const
    /// <summary>Ordner der Rundgänge neben der Projektdatei.</summary>
    cFolder = 'atlas-tours';
    cExtension = '.json';
    /// <summary>Längster Name (Zeichen).</summary>
    cMaxName = 80;
  public
    /// <summary>Ordner der Rundgänge zu AProject; '' ohne Projekt.</summary>
    class function FolderFor(const AProject: string): string; static;
    /// <summary>Name als Dateiname: ohne Leerraum am Rand, verbotene Zeichen zu „_“, höchstens cMaxName Zeichen;
    /// '' bei leerem Namen.</summary>
    class function SafeName(const AName: string): string; static;
    /// <summary>Datei des Rundgangs AName zu AProject; '' ohne Projekt oder Namen.</summary>
    class function FileFor(const AProject, AName: string): string; static;
    /// <summary>Neuer, leerer Rundgang AName zu AProject.</summary>
    class function New(const AProject, AName: string): TAtlasTour; static;
    /// <summary>Rundgang aus AFileName; False, wenn die Datei fehlt, defekt oder neuer ist. ATour ist dann leer;
    /// eine neuere oder gesperrte Datei überschreibt Save nicht (Steps.KeptFile).</summary>
    class function LoadTour(const AProject, AFileName: string; out ATour: TAtlasTour): Boolean; static;
    /// <summary>Alle lesbaren Rundgänge zu AProject, nach Namen sortiert.</summary>
    class function Load(const AProject: string): TArray<TAtlasTour>; static;
    /// <summary>Rundgang schreiben (legt den Ordner an); ohne Schritte wird die Datei entfernt.</summary>
    class function Save(const ATour: TAtlasTour): Boolean; static;
    /// <summary>Datei des Rundgangs löschen; True, wenn sie danach fehlt.</summary>
    class function Delete(const ATour: TAtlasTour): Boolean; static;
    /// <summary>Schritt AStep in 0..ACount - 1; -1 ohne Schritte.</summary>
    class function Clamp(AStep, ACount: Integer): Integer; static;
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Defaults,
  System.Generics.Collections;

{ TAtlasTour }

function TAtlasTour.Count: Integer;
begin
  Result := Steps.Count;
end;

{ TAtlasTours }

class function TAtlasTours.FolderFor(const AProject: string): string;
begin
  Result := '';
  if AProject <> '' then
  begin
    Result := IncludeTrailingPathDelimiter(ExtractFilePath(AProject)) + cFolder;
  end;
end;

class function TAtlasTours.SafeName(const AName: string): string;
const
  cForbidden = '\/:*?"<>|';
var
  mIndex: Integer;
begin
  Result := Trim(AName);
  for mIndex := 1 to Length(Result) do
  begin
    if (Pos(Result[mIndex], cForbidden) > 0) or (Result[mIndex] < ' ') then
    begin
      Result[mIndex] := '_';
    end;
  end;
  Result := Trim(Copy(Result, 1, cMaxName));
  // Windows lehnt Punkte am Ende ab.
  while (Result <> '') and (Result[Length(Result)] = '.') do
  begin
    Result := Copy(Result, 1, Length(Result) - 1);
  end;
end;

class function TAtlasTours.FileFor(const AProject, AName: string): string;
var
  mName: string;
begin
  Result := '';
  mName := SafeName(AName);
  if (AProject = '') or (mName = '') then
  begin
    Exit;
  end;
  Result := IncludeTrailingPathDelimiter(FolderFor(AProject)) + mName + cExtension;
end;

class function TAtlasTours.New(const AProject, AName: string): TAtlasTour;
begin
  Result := Default(TAtlasTour);
  Result.Name := SafeName(AName);
  Result.FileName := FileFor(AProject, AName);
  Result.Steps := TAtlasBookmarkList.Create(AProject);
end;

class function TAtlasTours.LoadTour(const AProject, AFileName: string; out ATour: TAtlasTour): Boolean;
var
  mList: TAtlasBookmarkList;
begin
  ATour := Default(TAtlasTour);
  ATour.Name := ChangeFileExt(ExtractFileName(AFileName), '');
  ATour.FileName := AFileName;
  ATour.Steps := TAtlasBookmarkList.Create(AProject);
  Result := False;
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  Result := TAtlasBookmarks.LoadFile(AFileName, AProject, mList);
  ATour.Steps := mList;
end;

class function TAtlasTours.Load(const AProject: string): TArray<TAtlasTour>;
var
  mFolder, mFileName: string;
  mTour: TAtlasTour;
begin
  Result := nil;
  mFolder := FolderFor(AProject);
  if (mFolder = '') or not DirectoryExists(mFolder) then
  begin
    Exit;
  end;
  for mFileName in TDirectory.GetFiles(mFolder, '*' + cExtension) do
  begin
    if LoadTour(AProject, mFileName, mTour) then
    begin
      Result := Result + [mTour];
    end;
  end;
  // Namen sind Dateinamen und damit eindeutig: die Sortierung ist stabil genug.
  TArray.Sort<TAtlasTour>(Result, TComparer<TAtlasTour>.Construct(
    function(const ALeft, ARight: TAtlasTour): Integer
    begin
      Result := CompareText(ALeft.Name, ARight.Name);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.FileName, ARight.FileName);
      end;
    end));
end;

class function TAtlasTours.Save(const ATour: TAtlasTour): Boolean;
begin
  Result := False;
  if ATour.FileName = '' then
  begin
    Exit;
  end;
  if (ATour.Count > 0) and not ForceDirectories(ExtractFileDir(ATour.FileName)) then
  begin
    Exit;
  end;
  Result := TAtlasBookmarks.SaveFile(ATour.Steps, ATour.FileName);
end;

class function TAtlasTours.Delete(const ATour: TAtlasTour): Boolean;
begin
  Result := (ATour.FileName <> '') and (not FileExists(ATour.FileName) or DeleteFile(ATour.FileName));
end;

class function TAtlasTours.Clamp(AStep, ACount: Integer): Integer;
begin
  Result := -1;
  if ACount <= 0 then
  begin
    Exit;
  end;
  Result := AStep;
  if Result < 0 then
  begin
    Result := 0;
  end;
  if Result > ACount - 1 then
  begin
    Result := ACount - 1;
  end;
end;

end.
