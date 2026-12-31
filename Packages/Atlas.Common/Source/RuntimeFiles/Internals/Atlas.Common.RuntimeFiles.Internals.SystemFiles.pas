/// <summary>Systemdateien von Windows, die ein Programm nie mitliefert und die daher weder als Laufzeitdatei noch in
/// der SBOM erscheinen.</summary>
/// <remarks>
/// Systemdateien von Windows, die ein Programm nie mitliefert (kernel32.dll, user32.dll …). Sie erscheinen weder als
/// Laufzeitdatei (#573) noch in der SBOM (#3613): Jedes Windows bringt sie mit.</remarks>
unit Atlas.Common.RuntimeFiles.Internals.SystemFiles;

interface

type
  TSystemFiles = class
  public
    /// <summary>Gehört AFileName (mit oder ohne Pfad und Endung, ohne Beachtung der Groß-/Kleinschreibung) zu den
    /// Systemdateien von Windows?</summary>
    class function IsSystemFile(const AFileName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Namen ohne Endung, in Kleinbuchstaben.</summary>
  cSystemNames: array[0..74] of string = ('advapi32', 'advpack', 'authz', 'avrt', 'bcrypt', 'cabinet', 'cfgmgr32',
    'comctl32', 'comdlg32', 'credui', 'crypt32', 'cryptbase', 'd2d1', 'd3d10', 'd3d11', 'd3d9', 'dbghelp', 'dnsapi',
    'dwmapi', 'dwrite', 'dxgi', 'gdi32', 'gdiplus', 'glu32', 'hid', 'imagehlp', 'imm32', 'iphlpapi', 'kernel32',
    'kernelbase', 'mapi32', 'mpr', 'msacm32', 'mscoree', 'msi', 'msimg32', 'msvcp_win', 'msvcrt', 'mswsock',
    'ncrypt', 'netapi32', 'normaliz', 'ntdll', 'odbc32', 'ole32', 'oleacc', 'oleaut32', 'opengl32', 'powrprof',
    'psapi', 'rasapi32', 'rpcrt4', 'secur32', 'setupapi', 'shcore', 'shell32', 'shfolder', 'shlwapi', 'urlmon',
    'user32', 'userenv', 'usp10', 'uxtheme', 'ucrtbase', 'version', 'wininet', 'winhttp', 'winmm', 'winspool',
    'wintrust', 'wldap32', 'ws2_32', 'wsock32', 'wtsapi32', 'xinput1_4');
  cSystemPrefixes: array[0..1] of string = ('api-ms-win-', 'ext-ms-');
  cLibrarySuffix = '.dll';
  cDriverSuffix = '.drv';

/// <summary>Dateiname ohne Pfad, ohne .dll bzw. .drv, in Kleinbuchstaben.</summary>
function BaseNameOf(const AFileName: string): string;
var
  mSlash: Integer;
begin
  Result := LowerCase(AFileName);
  mSlash := LastDelimiter('\/', Result);
  if mSlash > 0 then
  begin
    Result := Copy(Result, mSlash + 1, MaxInt);
  end;
  if EndsStr(cLibrarySuffix, Result) then
  begin
    Result := Copy(Result, 1, Length(Result) - Length(cLibrarySuffix));
  end
  else if EndsStr(cDriverSuffix, Result) then
  begin
    Result := Copy(Result, 1, Length(Result) - Length(cDriverSuffix));
  end;
end;

class function TSystemFiles.IsSystemFile(const AFileName: string): Boolean;
var
  mName, mPrefix: string;
begin
  mName := BaseNameOf(AFileName);
  Result := MatchStr(mName, cSystemNames);
  for mPrefix in cSystemPrefixes do
  begin
    Result := Result or StartsStr(mPrefix, mName);
  end;
end;

end.
