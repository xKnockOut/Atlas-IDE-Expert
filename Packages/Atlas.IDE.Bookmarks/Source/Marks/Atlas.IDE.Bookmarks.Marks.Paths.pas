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
/// - LostReason nennt die Variable, die diese IDE nicht kennt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Paths;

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
  Atlas.Text.PortablePaths,
  Atlas.Plugin.Projects.PathRoots,
  Atlas.IDE.Bookmarks.Marks.Texts;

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
var
  mRelative: string;
begin
  Result := AFileName;
  mRelative := AFileName;
  if AFolder <> '' then
  begin
    mRelative := ExtractRelativePath(IncludeTrailingPathDelimiter(AFolder), AFileName);
  end;
  // Unter dem Projektordner bleibt der Pfad: Ein Projekt unter einer Wurzel der IDE wechselt nicht mit ihr.
  if not Result.StartsWith(cVariableStart) and
    (TPortablePaths.IsAbsolute(mRelative) or mRelative.StartsWith('..')) then
  begin
    Result := TPortablePaths.Collapse(AFileName, Variables);
  end;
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
