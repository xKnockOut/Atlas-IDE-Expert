/// <summary>Rohe Werte der Projektoptionen lesen: Listen, geerbte Werte und die Version der IDE.</summary>
/// <remarks>
/// Rohe Werte der Projektoptionen (#396), ohne Open Tools API: durch ";" getrennte Listen, Verweise auf den
/// geerbten Wert wie bei MSBuild und die Version aus dem Registry-Schlüssel der IDE. Daraus füllt die
/// IDE-Schicht TAtlasProjectContext (Atlas.Plugin.Projects.Contract).
/// </remarks>
unit Atlas.Plugin.Projects.OptionValues;

interface

type
  /// <summary>Liest Werte, wie sie in den Projektoptionen und in der Registry der IDE stehen.</summary>
  TAtlasProjectOptionValues = record
    /// <summary>Durch ";" getrennte Liste aus den Projektoptionen, ohne leere Einträge.</summary>
    class function List(const AValue: string): TArray<string>; static;
    /// <summary>Version aus dem Registry-Schlüssel der IDE, z. B. "Software\Embarcadero\BDS\23.0" → "23.0".</summary>
    class function VersionOfRegistryKey(const AKey: string): string; static;
    /// <summary>
    /// Setzt in AOwn den Verweis $(AName) auf die geerbte Liste durch AParent ein, wie MSBuild es tut
    /// ("DEBUG;$(DCC_Define)"). Leere Einträge entfallen. Ohne Verweis bleibt AOwn.
    /// </summary>
    class function Inherit(const AOwn, AName, AParent: string): string; static;
    /// <summary>Hat AValue noch einen Verweis $(AName) auf sich selbst?</summary>
    class function RefersToItself(const AValue, AName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasProjectOptionValues }

class function TAtlasProjectOptionValues.List(const AValue: string): TArray<string>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in AValue.Split([';']) do
  begin
    if Trim(mItem) <> '' then
    begin
      Result := Result + [Trim(mItem)];
    end;
  end;
end;

class function TAtlasProjectOptionValues.VersionOfRegistryKey(const AKey: string): string;
var
  mKey: string;
begin
  mKey := AKey;
  while mKey.EndsWith('\') do
  begin
    mKey := Copy(mKey, 1, Length(mKey) - 1);
  end;
  Result := Copy(mKey, LastDelimiter('\', mKey) + 1, MaxInt);
  // Nur eine Versionsnummer; ein eigenes Profil (-r) heißt anders.
  if (Result = '') or not CharInSet(Result[1], ['0'..'9']) then
  begin
    Result := '';
  end;
end;

class function TAtlasProjectOptionValues.Inherit(const AOwn, AName, AParent: string): string;
begin
  if not RefersToItself(AOwn, AName) then
  begin
    Exit(AOwn);
  end;
  Result := string.Join(';', List(StringReplace(AOwn, '$(' + AName + ')', AParent, [rfReplaceAll, rfIgnoreCase])));
end;

class function TAtlasProjectOptionValues.RefersToItself(const AValue, AName: string): Boolean;
begin
  Result := Pos(UpperCase('$(' + AName + ')'), UpperCase(AValue)) > 0;
end;

end.
