/// <summary>Versionsnummer eines Projekts aus seinen Versionsinformationen, ohne IDE.</summary>
/// <remarks>
/// Versionsnummer eines Projekts aus seinen Versionsinformationen (#533, #1455),
/// ohne IDE: FileVersion aus VerInfo_Keys, sonst Major.Minor.Release.Build.
/// Base: Release-Wächter (Modul Build-Pipeline) und {version} in Kommentaren
/// (Modul Tracker) lesen sie, ohne einander zu kennen.
/// Vergleich mit einer Quelle (#2642): Extract holt die Version aus einem Tag oder
/// dem Wert einer Konstanten, SameVersion vergleicht nur die Stellen, die beide haben.
/// </remarks>
unit Atlas.Plugin.Projects.Version;

interface

uses
  System.SysUtils,
  System.StrUtils,
  System.Math;

type
  TAtlasProjectVersion = class
  public
    /// <summary>Wahrheitswert einer Projektoption: true/1/2 bzw. false/0, sonst ADefault (etwa $(…)).</summary>
    class function IsOn(const AValue: string; ADefault: Boolean): Boolean; static;
    /// <summary>Version aus FileVersion in AVersionKeys (VerInfo_Keys), sonst aus AMajor.AMinor.ARelease.ABuild
    /// (Vorgabe 1.0.0.0); '' ohne Versionsinformationen (AIncludeVersionInfo = VerInfo_IncludeVerInfo).</summary>
    class function FromOptions(const AIncludeVersionInfo, AVersionKeys, AMajor, AMinor, ARelease,
      ABuild: string): string;
      static;
    /// <summary>Erste Version aus AText ("v2.2.1", "Release-2.2.1", "2.4.0-rc.3" = 2.4.0): Zahlen durch Punkte, mit
    /// mindestens zwei Stellen; '' ohne.</summary>
    class function Extract(const AText: string): string; static;
    /// <summary>Sind AProject und AExpected gleich? Verglichen werden nur die Stellen, die beide haben (2.2.1.0 =
    /// 2.2.1); ohne eine der Versionen gibt es keinen Unterschied.</summary>
    class function SameVersion(const AProject, AExpected: string): Boolean; static;
  end;

implementation

{ TAtlasProjectVersion }

class function TAtlasProjectVersion.IsOn(const AValue: string; ADefault: Boolean): Boolean;
var
  mValue: string;
begin
  mValue := LowerCase(Trim(AValue));
  if MatchStr(mValue, ['true', '1', '2']) then
  begin
    Result := True;
  end
  else if MatchStr(mValue, ['false', '0']) then
  begin
    Result := False;
  end
  else
  begin
    Result := ADefault;
  end;
end;

function VersionPart(const AValue, ADefault: string): string;
begin
  Result := Trim(AValue);
  if Result = '' then
  begin
    Result := ADefault;
  end;
end;

class function TAtlasProjectVersion.FromOptions(const AIncludeVersionInfo, AVersionKeys, AMajor, AMinor, ARelease,
  ABuild: string): string;
var
  mPart: string;
begin
  Result := '';
  if not IsOn(AIncludeVersionInfo, False) then
  begin
    Exit;
  end;
  for mPart in AVersionKeys.Split([';']) do
  begin
    if SameText(Trim(Copy(mPart, 1, Pos('=', mPart) - 1)), 'FileVersion') then
    begin
      Result := Trim(Copy(mPart, Pos('=', mPart) + 1, MaxInt));
      // $(…) setzt erst MSBuild ein; dann gelten die Einzelwerte.
      if Pos('$(', Result) > 0 then
      begin
        Result := '';
      end;
      Break;
    end;
  end;
  if Result = '' then
  begin
    Result := VersionPart(AMajor, '1') + '.' + VersionPart(AMinor, '0') + '.' + VersionPart(ARelease, '0') + '.' +
      VersionPart(ABuild, '0');
  end;
end;

/// <summary>Ende der Version, die bei AStart beginnt: Ziffern, durch einzelne Punkte getrennt.</summary>
function VersionEnd(const AText: string; AStart: Integer): Integer;
begin
  Result := AStart;
  while (Result <= Length(AText)) and CharInSet(AText[Result], ['0'..'9']) do
  begin
    Inc(Result);
  end;
  while (Result < Length(AText)) and (AText[Result] = '.') and CharInSet(AText[Result + 1], ['0'..'9']) do
  begin
    Inc(Result);
    while (Result <= Length(AText)) and CharInSet(AText[Result], ['0'..'9']) do
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasProjectVersion.Extract(const AText: string): string;
var
  mStart, mEnd: Integer;
begin
  Result := '';
  mStart := 1;
  while mStart <= Length(AText) do
  begin
    if not CharInSet(AText[mStart], ['0'..'9']) then
    begin
      Inc(mStart);
      Continue;
    end;
    mEnd := VersionEnd(AText, mStart);
    if Pos('.', Copy(AText, mStart, mEnd - mStart)) > 0 then
    begin
      Exit(Copy(AText, mStart, mEnd - mStart));
    end;
    mStart := mEnd;
  end;
end;

/// <summary>Stellen einer Version ("2.2.1.0").</summary>
function VersionParts(const AVersion: string): TArray<string>;
begin
  Result := Trim(AVersion).Split(['.']);
end;

/// <summary>Gleiche Stelle: Zahlen als Zahlen (02 = 2), sonst ohne Groß-/Kleinschreibung.</summary>
function SamePart(const AProject, AExpected: string): Boolean;
var
  mProject, mExpected: Integer;
begin
  if TryStrToInt(AProject, mProject) and TryStrToInt(AExpected, mExpected) then
  begin
    Result := mProject = mExpected;
  end
  else
  begin
    Result := SameText(AProject, AExpected);
  end;
end;

class function TAtlasProjectVersion.SameVersion(const AProject, AExpected: string): Boolean;
var
  mProject, mExpected: TArray<string>;
  mIndex: Integer;
begin
  Result := True;
  if (Trim(AProject) = '') or (Trim(AExpected) = '') then
  begin
    Exit;
  end;
  mProject := VersionParts(AProject);
  mExpected := VersionParts(AExpected);
  for mIndex := 0 to Min(Length(mProject), Length(mExpected)) - 1 do
  begin
    Result := Result and SamePart(mProject[mIndex], mExpected[mIndex]);
  end;
end;

end.
