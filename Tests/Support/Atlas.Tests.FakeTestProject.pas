/// <summary>Testhilfe: kleines DUnitX-Testprojekt auf der Platte.</summary>
/// <remarks>
/// Tests/Pruefung.dproj und .dpr (Win32/Debug, Ausgabe in Tests/Win32/Debug) für die Tests von run_tests und
/// find_breaking_commit.</remarks>
unit Atlas.Tests.FakeTestProject;

interface

type
  /// <summary>Schreibt das Testprojekt.</summary>
  TFakeTestProject = class
  public const
    /// <summary>Projektdatei relativ zum Ordner.</summary>
    cProject = 'Tests/Pruefung.dproj';
    /// <summary>Übliches DCC_ExeOutput.</summary>
    cExeOutput = '.\$(Platform)\$(Config)';
  public
    /// <summary>Legt das Projekt unter AFolder an; AExeOutput: DCC_ExeOutput des Projekts.</summary>
    class procedure Write(const AFolder, AExeOutput: string); static;
    /// <summary>Wie Write mit weiteren Eigenschaften AProperties als XML, etwa DCC_UnitSearchPath.</summary>
    class procedure WriteWith(const AFolder, AExeOutput, AProperties: string); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  /// <summary>Projektdatei mit Ausgabeordner und weiteren Eigenschaften.</summary>
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Pruefung.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '    <DCC_ExeOutput>%s</DCC_ExeOutput>%s'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  /// <summary>Hauptdatei.</summary>
  cProgram = 'program Pruefung;'#13#10'uses'#13#10'  DUnitX.TestFramework;'#13#10'begin'#13#10'end.'#13#10;

class procedure TFakeTestProject.Write(const AFolder, AExeOutput: string);
begin
  WriteWith(AFolder, AExeOutput, '');
end;

class procedure TFakeTestProject.WriteWith(const AFolder, AExeOutput, AProperties: string);
var
  mProject: string;
begin
  mProject := TPath.Combine(AFolder, cProject.Replace('/', PathDelim));
  ForceDirectories(ExtractFileDir(mProject));
  TFile.WriteAllText(mProject, Format(cDproj, [AExeOutput, AProperties]));
  TFile.WriteAllText(ChangeFileExt(mProject, '.dpr'), cProgram);
end;

end.
