unit Atlas.Tests.ObsoleteProject;

// Beispielprojekt für die Tests der veralteten Versionszweige (#574), nur im Speicher: App.dproj mit App.dpr, Main.pas
// (zwei äußere veraltete Zweige, einer davon mit einem veralteten Zweig darin, dazu ein Zweig nach MSWINDOWS, der
// stehen bleibt), Alt.pas (ein veralteter Zweig im Text) und Plain.pas ohne Bedingungen. Dateien werden am Namen ohne
// Ordner erkannt, damit die Tests unter Windows und Linux dasselbe sehen.
//
// Ab Delphi 12 (Vorgabe): Main.pas hat zwei Zweige ({$IF CompilerVersion < 20} und {$IFDEF UNICODE} samt dem Zweig
// {$IF CompilerVersion >= 36} darin), Alt.pas einen. Ab Delphi 11 gilt {$IF CompilerVersion >= 36} nicht mehr als
// veraltet; dann löst nur {$IFDEF UNICODE} den Rest auf.

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.IncludeFiles;

const
  cProjectFile = 'C:\P\App.dproj';
  cMainFile = 'C:\P\Main.pas';
  cAltFile = 'C:\P\Alt.pas';
  /// <summary>Main.pas aufgelöst ab Delphi 12.</summary>
  cMainResolved12 =
    'unit Main;'#13#10 +
    ''#13#10 +
    'interface'#13#10 +
    ''#13#10 +
    ''#13#10 +
    'implementation'#13#10 +
    ''#13#10 +
    'procedure Modern;'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    ''#13#10 +
    '{$IFDEF MSWINDOWS}'#13#10 +
    'procedure Win;'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    '{$ENDIF}'#13#10 +
    ''#13#10 +
    'end.'#13#10;

type
  TObsoleteProject = class
  public
    /// <summary>Text der Datei, die AFileName meint (nach dem Dateinamen); False für jede andere.</summary>
    class function TryRead(const AFileName: string; out AText: string): Boolean; static;
    /// <summary>Gibt es die Datei? Dateien ohne Ordner in AHidden (Namen) fehlen.</summary>
    class function Exists(const AHidden: TArray<string> = nil): TIncludeFileExists; static;
    /// <summary>Wie TryRead, ohne die Dateien AHidden.</summary>
    class function Reader(const AHidden: TArray<string> = nil): TIncludeReadText; static;
    /// <summary>Text von Main.pas.</summary>
    class function MainText: string; static;
  end;

implementation

uses
  System.StrUtils;

const
  cProject =
    '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10 +
    '    <MainSource>App.dpr</MainSource>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Main.pas"/>'#13#10 +
    '    <DCCReference Include="Alt.pas"/>'#13#10 +
    '    <DCCReference Include="Plain.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10 +
    '</Project>';

  cProgram =
    'program App;'#13#10 +
    ''#13#10 +
    'uses'#13#10 +
    '  Main in ''Main.pas'',  Alt in ''Alt.pas'',  Plain in ''Plain.pas'';'#13#10 +
    ''#13#10 +
    'begin'#13#10 +
    'end.'#13#10;

  cMain =
    'unit Main;'#13#10 +
    ''#13#10 +
    'interface'#13#10 +
    ''#13#10 +
    '{$IF CompilerVersion < 20}'#13#10 +
    'type TOld = Integer;'#13#10 +
    '{$IFEND}'#13#10 +
    ''#13#10 +
    'implementation'#13#10 +
    ''#13#10 +
    '{$IFDEF UNICODE}'#13#10 +
    '{$IF CompilerVersion >= 36}'#13#10 +
    'procedure Modern;'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    '{$IFEND}'#13#10 +
    '{$ENDIF}'#13#10 +
    ''#13#10 +
    '{$IFDEF MSWINDOWS}'#13#10 +
    'procedure Win;'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    '{$ENDIF}'#13#10 +
    ''#13#10 +
    'end.'#13#10;

  cAlt =
    'unit Alt;'#13#10 +
    ''#13#10 +
    'interface'#13#10 +
    ''#13#10 +
    'var S: {$IFDEF VER150}AnsiString{$ELSE}string{$ENDIF};'#13#10 +
    ''#13#10 +
    'implementation'#13#10 +
    ''#13#10 +
    'end.'#13#10;

  cPlain =
    'unit Plain;'#13#10 +
    ''#13#10 +
    'interface'#13#10 +
    ''#13#10 +
    'implementation'#13#10 +
    ''#13#10 +
    'end.'#13#10;

/// <summary>Name der Datei ohne Ordner, mit \ oder / als Trenner.</summary>
function BaseName(const AFileName: string): string;
var
  mAt: Integer;
begin
  Result := AFileName;
  for mAt := Length(Result) downto 1 do
  begin
    if (Result[mAt] = '\') or (Result[mAt] = '/') then
    begin
      Result := Copy(Result, mAt + 1, MaxInt);
      Break;
    end;
  end;
end;

{ TObsoleteProject }

class function TObsoleteProject.MainText: string;
begin
  Result := cMain;
end;

class function TObsoleteProject.TryRead(const AFileName: string; out AText: string): Boolean;
var
  mName: string;
begin
  mName := LowerCase(BaseName(AFileName));
  Result := True;
  if mName = 'app.dproj' then
  begin
    AText := cProject;
  end
  else if mName = 'app.dpr' then
  begin
    AText := cProgram;
  end
  else if mName = 'main.pas' then
  begin
    AText := cMain;
  end
  else if mName = 'alt.pas' then
  begin
    AText := cAlt;
  end
  else if mName = 'plain.pas' then
  begin
    AText := cPlain;
  end
  else
  begin
    AText := '';
    Result := False;
  end;
end;

class function TObsoleteProject.Exists(const AHidden: TArray<string>): TIncludeFileExists;
begin
  Result :=
    function(const AFileName: string): Boolean
    var
      mText: string;
    begin
      Result := not MatchText(BaseName(AFileName), AHidden) and TryRead(AFileName, mText);
    end;
end;

class function TObsoleteProject.Reader(const AHidden: TArray<string>): TIncludeReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := not MatchText(BaseName(AFileName), AHidden) and TryRead(AFileName, AText);
    end;
end;

end.
