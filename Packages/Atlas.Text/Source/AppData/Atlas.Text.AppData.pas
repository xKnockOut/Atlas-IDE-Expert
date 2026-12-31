/// <summary>Benutzerordner für Daten von Atlas (Local, Roaming) mit absolutem Rückfall, wenn die Umgebungsvariable
/// fehlt.</summary>
/// <remarks>
/// Benutzerordner für Daten von Atlas (#4068), gemeinsam für Server, Plugin und Tests: Local ist %LOCALAPPDATA%,
/// Roaming ist %APPDATA%. Unter Windows bleibt der Pfad genau der Wert der Variablen, solange sie gesetzt ist. Fehlt
/// sie (Linux, Dienste ohne Benutzerprofil), wäre ein daraus gebildeter Pfad relativ und alles landete im
/// Arbeitsordner; dann gilt ein absoluter Rückfall: unter Windows der Systemordner (TPath.GetCachePath bzw.
/// TPath.GetHomePath), sonst nach XDG $XDG_DATA_HOME bzw. ~/.local/share (Local) und $XDG_CONFIG_HOME bzw. ~/.config
/// (Roaming). Nur diese Unit liest die beiden Variablen (Tools/Check-PackageDependencies.ps1).</remarks>
unit Atlas.Text.AppData;

interface

uses
  Atlas.Text.TestSeam;

type
  TAppData = class
  public
    /// <summary>%LOCALAPPDATA%; ohne die Variable der absolute Rückfall (siehe Kopf der Unit).</summary>
    class function Local: string; static;
    /// <summary>%APPDATA%; ohne die Variable der absolute Rückfall (siehe Kopf der Unit).</summary>
    class function Roaming: string; static;
    /// <summary>AValue, wenn nicht leer (unverändert; für Tests); sonst der erste absolute Eintrag aus AFallbacks
    /// (leere und relative zählen nicht), ohne ihn der Temp-Ordner ohne Trenner am Ende. Das Ergebnis ist ohne AValue
    /// immer absolut.</summary>
    [TestSeam]
    class function Choose(const AValue: string; const AFallbacks: array of string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

class function TAppData.Choose(const AValue: string; const AFallbacks: array of string): string;
var
  mIndex: Integer;
begin
  if AValue <> '' then
  begin
    Exit(AValue);
  end;
  for mIndex := Low(AFallbacks) to High(AFallbacks) do
  begin
    if (AFallbacks[mIndex] <> '') and TPath.IsPathRooted(AFallbacks[mIndex]) then
    begin
      Exit(AFallbacks[mIndex]);
    end;
  end;
  Result := ExcludeTrailingPathDelimiter(TPath.GetTempPath);
end;

{$IFDEF MSWINDOWS}
class function TAppData.Local: string;
begin
  Result := Choose(GetEnvironmentVariable('LOCALAPPDATA'), [TPath.GetCachePath]);
end;

class function TAppData.Roaming: string;
begin
  Result := Choose(GetEnvironmentVariable('APPDATA'), [TPath.GetHomePath]);
end;
{$ELSE}
class function TAppData.Local: string;
begin
  Result := Choose(GetEnvironmentVariable('LOCALAPPDATA'), [GetEnvironmentVariable('XDG_DATA_HOME'),
    TPath.Combine(TPath.Combine(TPath.GetHomePath, '.local'), 'share')]);
end;

class function TAppData.Roaming: string;
begin
  Result := Choose(GetEnvironmentVariable('APPDATA'), [GetEnvironmentVariable('XDG_CONFIG_HOME'),
    TPath.Combine(TPath.GetHomePath, '.config')]);
end;
{$ENDIF}

end.
