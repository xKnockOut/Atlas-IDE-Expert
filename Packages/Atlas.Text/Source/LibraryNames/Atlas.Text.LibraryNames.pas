/// <summary>Namen von Bibliotheken (DLL, Shared Library) vergleichen, wie Quelltext und Bereitstellung sie schreiben
/// (#2659): der Server liest sie als Literal aus dem Quelltext (Lsp.Adapters.LoadedLibraries), das Plugin gleicht sie
/// mit der Liste der Bereitstellung und dem Ausgabeordner ab (Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery).
/// Beide brauchen dieselbe Regel, was „dieselbe Datei“ heißt.</summary>
unit Atlas.Text.LibraryNames;

interface

type
  TTextLibraryNames = class
  public
    /// <summary>Dateiname ohne Pfad (beide Trenner), ohne Leerraum am Rand, kleingeschrieben.</summary>
    class function FileNameOf(const AName: string): string; static;
    /// <summary>Name ohne angehängte Versionsnummern: "libfoo.so.1.2" wird "libfoo.so".</summary>
    class function WithoutVersion(const AName: string): string; static;
    /// <summary>Meinen beide dieselbe Datei? Ohne Pfad und Groß-/Kleinschreibung; ein Name ohne Endung ("sqlite3")
    /// passt auf "sqlite3.dll", eine Versionsendung ("libfoo.so.1") auf "libfoo.so".</summary>
    class function Same(const AName, AOther: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

class function TTextLibraryNames.FileNameOf(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := Trim(AName);
  for mIndex := Length(Result) downto 1 do
  begin
    if (Result[mIndex] = '\') or (Result[mIndex] = '/') then
    begin
      Result := Copy(Result, mIndex + 1, MaxInt);
      Break;
    end;
  end;
  Result := LowerCase(Result);
end;

class function TTextLibraryNames.WithoutVersion(const AName: string): string;
var
  mParts: TArray<string>;
  mCount, mIndex: Integer;
  mDigits: Boolean;
begin
  mParts := AName.Split(['.']);
  mCount := Length(mParts);
  while mCount > 1 do
  begin
    mDigits := mParts[mCount - 1] <> '';
    for mIndex := 1 to Length(mParts[mCount - 1]) do
    begin
      mDigits := mDigits and CharInSet(mParts[mCount - 1][mIndex], ['0'..'9']);
    end;
    if not mDigits then
    begin
      Break;
    end;
    Dec(mCount);
  end;
  Result := string.Join('.', Copy(mParts, 0, mCount));
end;

class function TTextLibraryNames.Same(const AName, AOther: string): Boolean;
var
  mName, mOther: string;
begin
  mName := WithoutVersion(FileNameOf(AName));
  mOther := WithoutVersion(FileNameOf(AOther));
  Result := (mName = mOther) or (mOther.StartsWith(mName + '.') and (Pos('.', mName) = 0)) or
    (mName.StartsWith(mOther + '.') and (Pos('.', mOther) = 0));
end;

end.
