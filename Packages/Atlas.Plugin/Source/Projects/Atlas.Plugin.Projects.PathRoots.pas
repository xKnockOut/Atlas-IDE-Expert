/// <summary>Wurzeln für übertragbare Pfade: Ordner der IDE und Variablen, über die der Bibliothekspfad gesetzt ist.
/// </summary>
/// <remarks>
/// Lesezeichen speichern Pfade außerhalb des Projekts mit $(Name) davor (#3337, Atlas.Text.PortablePaths). Welche
/// Namen dafür in Frage kommen, steht hier, ohne Windows und Open Tools API:
/// - immer BDS, BDSCOMMONDIR und BDSUSERDIR, soweit sie einen Wert haben,
/// - dazu jede Variable am Anfang eines Eintrags im Bibliothekspfad (etwa $(JVCL)\run), deren Wert ein absoluter
///   Ordner ist. BDSLIB, BDSBIN und BDSINCLUDE liegen unter BDS und zählen nicht; $(Platform) und $(Config) sind
///   keine Ordner.
/// Einträge ohne Variable lassen sich nicht übertragen und fehlen.</remarks>
unit Atlas.Plugin.Projects.PathRoots;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Projects.PathMacros;

type
  /// <summary>Wurzeln für Pfade mit Variablen aus Ordnern der IDE und Bibliothekspfad.</summary>
  TAtlasPathRoots = class
  public const
    /// <summary>Wurzeln der IDE selbst; sie stehen auch im Prozess der IDE als Umgebungsvariablen.</summary>
    cIdeNames: array[0..2] of string = ('BDS', 'BDSCOMMONDIR', 'BDSUSERDIR');
  public
    /// <summary>Name und Ordner (ohne Trenner am Ende) der Wurzeln der IDE und der Variablen aus ALibrary (Einträge
    /// des Bibliothekspfads, wie sie in den Optionen stehen); AValueOf liefert den Wert einer Variablen.</summary>
    class function FromLibrary(const ALibrary: TArray<string>;
      const AValueOf: TAtlasPathVariable): TArray<TPair<string, string>>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PortablePaths;

const
  /// <summary>Variablen, die die IDE aus BDS ableitet: Ihr Ordner liegt schon unter $(BDS).</summary>
  cDerivedNames: array[0..2] of string = ('BDSLIB', 'BDSBIN', 'BDSINCLUDE');
  /// <summary>Anfang einer Variablen im Bibliothekspfad.</summary>
  cVariableStart = '$(';

/// <summary>Name der Variablen am Anfang von AEntry; '' ohne.</summary>
function LeadingName(const AEntry: string): string;
var
  mEntry: string;
  mClose: Integer;
begin
  Result := '';
  mEntry := Trim(AEntry);
  mClose := Pos(')', mEntry);
  if mEntry.StartsWith(cVariableStart) and (mClose > 0) then
  begin
    Result := Trim(Copy(mEntry, Length(cVariableStart) + 1, mClose - Length(cVariableStart) - 1));
  end;
end;

/// <summary>Hängt AName mit seinem Ordner an ARoots, wenn er noch fehlt und einen absoluten Ordner nennt.</summary>
procedure AddRoot(var ARoots: TArray<TPair<string, string>>; const AName: string; const AValueOf: TAtlasPathVariable);
var
  mRoot: TPair<string, string>;
  mFolder: string;
begin
  for mRoot in ARoots do
  begin
    if SameText(mRoot.Key, AName) then
    begin
      Exit;
    end;
  end;
  mFolder := TAtlasPathExpansion.ExpandPath(cVariableStart + AName + ')', '', AValueOf);
  // Ein einzelner Trenner vorn heißt: relativer Wert wie Win64, von ExpandPath an den leeren Ordner gehängt.
  if TPortablePaths.IsAbsolute(mFolder) and (not mFolder.StartsWith('\') or mFolder.StartsWith('\\')) then
  begin
    ARoots := ARoots + [TPair<string, string>.Create(AName, mFolder)];
  end;
end;

{ TAtlasPathRoots }

class function TAtlasPathRoots.FromLibrary(const ALibrary: TArray<string>;
  const AValueOf: TAtlasPathVariable): TArray<TPair<string, string>>;
var
  mName, mEntry: string;
begin
  Result := nil;
  for mName in cIdeNames do
  begin
    AddRoot(Result, mName, AValueOf);
  end;
  for mEntry in ALibrary do
  begin
    mName := LeadingName(mEntry);
    if (mName <> '') and (IndexText(mName, cDerivedNames) < 0) then
    begin
      AddRoot(Result, mName, AValueOf);
    end;
  end;
end;

end.
