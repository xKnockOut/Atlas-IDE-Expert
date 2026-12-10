unit Atlas.Tests.ConditionalProject;

// Beispielprojekt für die Tests der bedingten Symbole (#572), nur im Speicher: App.dproj mit Debug und Release (nur
// Release setzt PRODUKTION), App.dpr, Main.pas und die Include-Datei Flags.inc. Dateien werden am Namen ohne Ordner
// erkannt, damit die Tests unter Windows und Linux dasselbe sehen.
//
// Was die Übersicht darüber sagt: DEBGU und FLAG_B werden abgefragt, sind aber nirgends gesetzt (FLAG_B in der
// Include-Datei); APP und NIE_GEFRAGT sind gesetzt und nie abgefragt; DEBUG, PRODUKTION, FLAG_A und MSWINDOWS sind in
// Ordnung.

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.IncludeFiles,
  Atlas.Common.Projects.ConditionalSymbols;

const
  cProjectFile = 'C:\P\App.dproj';
  cProgramFile = 'C:\P\App.dpr';
  cUnitFile = 'C:\P\Main.pas';
  cIncludeFile = 'C:\P\Flags.inc';

type
  TConditionalProject = class
  public
    /// <summary>Text der Datei, die AFileName meint (nach dem Dateinamen); False für jede andere.</summary>
    class function TryRead(const AFileName: string; out AText: string): Boolean; static;
    /// <summary>Gibt es die Datei? Mit AHidden eine Datei weniger (Name ohne Ordner), etwa Flags.inc.</summary>
    class function Exists(const AHidden: string = ''): TIncludeFileExists; static;
    /// <summary>Wie TryRead, ohne die Datei AHidden.</summary>
    class function Reader(const AHidden: string = ''): TIncludeReadText; static;
    /// <summary>Eintrag zu AName (Großschreibung) in AOverview; der Test scheitert, wenn er fehlt.</summary>
    class function Entry(const AOverview: TConditionalOverview; const AName: string): TConditionalEntry; static;
  end;

implementation

uses
  DUnitX.TestFramework;

const
  cProject =
    '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10 +
    '    <MainSource>App.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#13#10 +
    '    <Cfg_1>true</Cfg_1>'#13#10 +
    '    <CfgParent>Base</CfgParent>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#13#10 +
    '    <Cfg_2>true</Cfg_2>'#13#10 +
    '    <CfgParent>Base</CfgParent>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '    <DCC_Define>APP;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '    <DCC_Define>DEBUG;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#13#10 +
    '    <DCC_Define>PRODUKTION;$(DCC_Define)</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Main.pas"/>'#13#10 +
    '    <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Debug"><Key>Cfg_1</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Release"><Key>Cfg_2</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '  </ItemGroup>'#13#10 +
    '</Project>';

  cProgram =
    'program App;'#13#10 +
    ''#13#10 +
    'uses'#13#10 +
    '  Main in ''Main.pas'';'#13#10 +
    ''#13#10 +
    'begin'#13#10 +
    '{$IFDEF PRODUKTION}'#13#10 +
    '{$ENDIF}'#13#10 +
    'end.'#13#10;

  cUnit =
    'unit Main;'#13#10 +
    ''#13#10 +
    'interface'#13#10 +
    ''#13#10 +
    '{$I Flags.inc}'#13#10 +
    ''#13#10 +
    'implementation'#13#10 +
    ''#13#10 +
    '{$IFDEF DEBGU}'#13#10 +
    '{$ENDIF}'#13#10 +
    '{$IFDEF DEBUG}'#13#10 +
    '{$ENDIF}'#13#10 +
    '{$IFDEF FLAG_A}'#13#10 +
    '{$ENDIF}'#13#10 +
    '{$IFDEF MSWINDOWS}'#13#10 +
    '{$ENDIF}'#13#10 +
    '{$DEFINE NIE_GEFRAGT}'#13#10 +
    ''#13#10 +
    'end.'#13#10;

  cInclude =
    '{$DEFINE FLAG_A}'#13#10 +
    '{$IFDEF FLAG_B}'#13#10 +
    '{$ENDIF}'#13#10;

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
      Exit(Copy(Result, mAt + 1, MaxInt));
    end;
  end;
end;

{ TConditionalProject }

class function TConditionalProject.TryRead(const AFileName: string; out AText: string): Boolean;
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
    AText := cUnit;
  end
  else if mName = 'flags.inc' then
  begin
    AText := cInclude;
  end
  else
  begin
    AText := '';
    Result := False;
  end;
end;

class function TConditionalProject.Exists(const AHidden: string): TIncludeFileExists;
begin
  Result :=
    function(const AFileName: string): Boolean
    var
      mText: string;
    begin
      Result := not SameText(BaseName(AFileName), AHidden) and TryRead(AFileName, mText);
    end;
end;

class function TConditionalProject.Reader(const AHidden: string): TIncludeReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := not SameText(BaseName(AFileName), AHidden) and TryRead(AFileName, AText);
    end;
end;

class function TConditionalProject.Entry(const AOverview: TConditionalOverview; const AName: string):
  TConditionalEntry;
var
  mEntry: TConditionalEntry;
begin
  for mEntry in AOverview.Entries do
  begin
    if mEntry.Name = AName then
    begin
      Exit(mEntry);
    end;
  end;
  Result := Default(TConditionalEntry);
  Assert.Fail('Eintrag fehlt: ' + AName);
end;

end.
