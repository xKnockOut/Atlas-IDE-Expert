/// <summary>Pfade der Notizen und Lesezeichen: Variablen der IDE und die gekürzte Anzeige.</summary>
/// <remarks>
/// Gemeinsam für Notizen und Lesezeichen (#3337), ohne VCL und Open Tools API:
/// - Variables sind die Wurzeln, die Dateien als $(Name) speichern und lesen. Die Shell setzt sie beim Start (Use:
///   Ordner der IDE und Variablen des Bibliothekspfads); ohne sie gelten BDS, BDSCOMMONDIR und BDSUSERDIR aus der
///   Umgebung des Prozesses, etwa in Tests und auf der Willkommensseite.
/// - Short zeigt einen Pfad mit sichtbarer Variablen und in der Mitte gekürzt, etwa $(BDS)\…\vcl\Vcl.Controls.pas
///   (Tooltip, „Gehe zu Lesezeichen…“, Liste der Notizen, Statuszeile des Fensters „Lesezeichen“).
/// - Portable setzt die Variable vor dem Speichern ein, für Lesezeichen und Notizen gleich; Dateien unter dem
///   Projektordner behalten ihren Pfad.
/// - PortableIn gilt für die Lesezeichendatei, die ins Repository eingecheckt sein kann: Dateien desselben
///   Repositorys (RepositoryOf) bekommen keine Variable aus dem Bibliothekspfad. Kollegen kennen sie nicht, und in
///   einem zweiten Klon zeigt sie in den ersten.
/// - LostReason nennt die Variable, die diese IDE nicht kennt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.Paths;

interface

uses
  System.Generics.Collections;

type
  /// <summary>Pfade der Lesezeichen und Notizen: gespeicherte Form und gekürzte Anzeige.</summary>
  TAtlasMarkPaths = class
  public const
    /// <summary>Längere Pfade kürzt Short in der Mitte.</summary>
    cMaxLength = 60;
    /// <summary>Anfang eines gespeicherten Pfads mit Variable, etwa $(BDS)/source.</summary>
    cVariableStart = '$(';
  private
    /// <summary>Mit Use gesetzte Variablen, ohne Trenner am Ende.</summary>
    class var FVariables: TArray<TPair<string, string>>;
    /// <summary>Use wurde aufgerufen; sonst gelten die Variablen aus der Umgebung.</summary>
    class var FVariablesSet: Boolean;
  public
    /// <summary>Variablen, deren Wurzeln als $(Name) gelesen und geschrieben werden, statt der aus der Umgebung; nil =
    /// keine.</summary>
    class procedure Use(const AVariables: TArray<TPair<string, string>>); static;
    /// <summary>Die mit Use gesetzten Variablen, sonst BDS, BDSCOMMONDIR und BDSUSERDIR aus der Umgebung (die IDE setzt
    /// sie für ihren Prozess).</summary>
    class function Variables: TArray<TPair<string, string>>; static;
    /// <summary>AFileName für die Ablage: unter einer Wurzel der IDE mit $(Name) davor. Unter AFolder (Ordner des
    /// Projekts), ohne passende Wurzel oder schon mit Variable unverändert.</summary>
    class function Portable(const AFileName, AFolder: string): string; static;
    /// <summary>Wie Portable; unter ARepository zählen nur die Wurzeln der IDE, ein Ordner des Bibliothekspfads nicht.
    /// </summary>
    class function PortableIn(const AFileName, AFolder, ARepository: string): string; static;
    /// <summary>Wurzel der Arbeitskopie (Git oder Subversion) über AFolder, sonst AFolder. Fragt das Dateisystem.
    /// </summary>
    class function RepositoryOf(const AFolder: string): string; static;
    /// <summary>AFileName mit Variable statt Wurzel, in der Mitte auf cMaxLength Zeichen gekürzt.</summary>
    class function Short(const AFileName: string): string; static;
    /// <summary>Ort für Listen, Tooltip und Palette: „C:\P\Kunde.pas:42 › TKunde.Runde“, ohne Methode
    /// „C:\P\Kunde.pas:42“; ALine 0-basiert.</summary>
    class function Place(const AFileName: string; ALine: Integer; const AMethod: string): string; static;
    /// <summary>„Variable $(X) unbekannt“, wenn AFileName eine Variable behält, die diese IDE nicht kennt; '' sonst.
    /// </summary>
    class function LostReason(const AFileName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PortablePaths,
  Atlas.Plugin.Projects.PathRoots,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

/// <summary>Liegt AFileName unter AFolder? Ohne AFolder nur ein relativer Pfad.</summary>
function IsUnder(const AFileName, AFolder: string): Boolean;
var
  mRelative: string;
begin
  mRelative := AFileName;
  if AFolder <> '' then
  begin
    mRelative := ExtractRelativePath(IncludeTrailingPathDelimiter(AFolder), AFileName);
  end;
  Result := not TPortablePaths.IsAbsolute(mRelative) and not mRelative.StartsWith('..');
end;

/// <summary>Die Wurzeln der IDE selbst aus AVariables, ohne die Variablen des Bibliothekspfads.</summary>
function IdeRoots(const AVariables: TArray<TPair<string, string>>): TArray<TPair<string, string>>;
var
  mVariable: TPair<string, string>;
begin
  Result := nil;
  for mVariable in AVariables do
  begin
    if MatchText(mVariable.Key, TAtlasPathRoots.cIdeNames) then
    begin
      Result := Result + [mVariable];
    end;
  end;
end;

/// <summary>Gibt es die Datei oder den Ordner APath? In einem weiteren Arbeitsverzeichnis ist .git eine Datei.
/// </summary>
function PathExists(const APath: string): Boolean;
var
  mPath: string;
begin
  mPath := APath.Replace('\', PathDelim);
  Result := DirectoryExists(mPath) or FileExists(mPath);
end;

{ TAtlasMarkPaths }

class procedure TAtlasMarkPaths.Use(const AVariables: TArray<TPair<string, string>>);
var
  mVariable: TPair<string, string>;
  mValue: string;
begin
  FVariables := nil;
  for mVariable in AVariables do
  begin
    // Ohne Trenner am Ende, damit $(BDS)/source beim Auflösen keinen doppelten Trenner bekommt.
    mValue := mVariable.Value;
    while (mValue.Length > 1) and CharInSet(mValue[mValue.Length], ['\', '/']) do
    begin
      SetLength(mValue, mValue.Length - 1);
    end;
    FVariables := FVariables + [TPair<string, string>.Create(mVariable.Key, mValue)];
  end;
  FVariablesSet := True;
end;

class function TAtlasMarkPaths.Variables: TArray<TPair<string, string>>;
begin
  if not FVariablesSet then
  begin
    Use(TPortablePaths.FromEnvironment(TAtlasPathRoots.cIdeNames));
  end;
  Result := FVariables;
end;

class function TAtlasMarkPaths.Portable(const AFileName, AFolder: string): string;
begin
  Result := PortableIn(AFileName, AFolder, '');
end;

class function TAtlasMarkPaths.PortableIn(const AFileName, AFolder, ARepository: string): string;
begin
  Result := AFileName;
  // Unter dem Projektordner bleibt der Pfad: Ein Projekt unter einer Wurzel der IDE wechselt nicht mit ihr.
  if Result.StartsWith(cVariableStart) or IsUnder(AFileName, AFolder) then
  begin
    Exit;
  end;
  if (ARepository <> '') and IsUnder(AFileName, ARepository) then
  begin
    Result := TPortablePaths.Collapse(AFileName, IdeRoots(Variables));
  end
  else
  begin
    Result := TPortablePaths.Collapse(AFileName, Variables);
  end;
end;

class function TAtlasMarkPaths.RepositoryOf(const AFolder: string): string;
begin
  Result := TAtlasTeamFile.RootOf(AFolder, PathExists);
end;

class function TAtlasMarkPaths.Short(const AFileName: string): string;
begin
  Result := TPortablePaths.Shorten(TPortablePaths.Collapse(AFileName, Variables), cMaxLength);
end;

class function TAtlasMarkPaths.Place(const AFileName: string; ALine: Integer; const AMethod: string): string;
begin
  Result := Short(AFileName) + ':' + IntToStr(ALine + 1);
  if AMethod <> '' then
  begin
    Result := Result + ' › ' + AMethod;
  end;
end;

class function TAtlasMarkPaths.LostReason(const AFileName: string): string;
var
  mName: string;
begin
  Result := '';
  mName := TPortablePaths.UnknownVariable(AFileName, Variables);
  if mName <> '' then
  begin
    Result := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PathUnknownVariable, [mName]);
  end;
end;

end.
