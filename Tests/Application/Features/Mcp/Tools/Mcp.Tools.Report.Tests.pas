unit Mcp.Tools.Report.Tests;

// resolve_address und analyze_report über den eingerichteten MCP-Server (ConfigureServer) an einem kleinen Projekt
// (Atlas.Tests.McpProject) mit einer Map-Datei: Adressen und Meldungen zu Datei:Zeile im Projekt, Basisadresse,
// Bericht als Text oder Datei, Paket ohne ZIP-Inhalt, bekannte Hänger und die Fehler der Argumente.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

type
  [TestFixture]
  TMcpReportToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Adresse aus der Map: Routine und Datei:Zeile im Projekt; mit Basis, mit Modul+Offset und mit der
    /// Map neben der EXE des Projekts.</summary>
    [Test]
    procedure ResolveAddressFindsProjectLine;
    /// <summary>message: die Adresse aus dem Text einer Exception.</summary>
    [Test]
    procedure ResolveMessageFindsAddress;
    /// <summary>Ohne Adressen, falsche Adresse, falsche Basis, fehlende Map und unlesbares Projekt: Fehler.</summary>
    [Test]
    procedure ResolveAddressRejectsBadArguments;
    /// <summary>analyze_report: Absturzbericht als Text und als Datei mit Zeile im Projekt.</summary>
    [Test]
    procedure AnalyzeReportFromTextAndFile;
    /// <summary>analyze_report: ohne Text, unbekannter Bericht, fehlende known-Datei: Fehler.</summary>
    [Test]
    procedure AnalyzeReportRejectsBadArguments;
  end;

implementation

uses
  System.SysUtils;

const
  cNl = #13#10;
  cMap =
    ' Start         Length     Name                   Class' + cNl +
    ' 0001:00401000 0000A000H .text                   CODE' + cNl + cNl +
    '  Address             Publics by Value' + cNl + cNl +
    ' 0001:00000000       System.TObject.Create' + cNl +
    ' 0001:00000100       Lager.TKiste.Fuellen' + cNl + cNl +
    'Line numbers for Lager(Lager.pas) segment .text' + cNl + cNl +
    '    19 0001:00000100    21 0001:00000110    22 0001:00000130' + cNl + cNl +
    'Program entry point at 0001:00000100' + cNl;
  cReport =
    'madExcept version  : 5.1.3' + cNl +
    'exception class    : EAccessViolation' + cNl +
    'exception message  : Access violation at address 00401112 in module ''Lauf.exe''. Read of address 0.' + cNl +
    cNl +
    'main thread ($1a2c):' + cNl +
    '00401112 +012 Lauf.exe   Lager   21 +1 TKiste.Fuellen' + cNl;

{ TMcpReportToolTests }

procedure TMcpReportToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.WriteFile('Lauf.map', cMap);
  FProject.WriteFile('bericht.txt', cReport);
  FProject.WriteFile('leer.zip', 'PK'#3#4'kein Archiv');
  FProject.Start;
end;

procedure TMcpReportToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpReportToolTests.ResolveAddressFindsProjectLine;
var
  mText: string;
begin
  mText := FProject.Text('resolve_address', '{"addresses":"00401112","map":"Lauf.map"}');
  Assert.Contains(mText, 'TKiste.Fuellen');
  Assert.Contains(mText, 'Lager.pas');
  Assert.Contains(mText, '21');
  Assert.Contains(FProject.Text('resolve_address', '{"addresses":"00501112","map":"Lauf.map","base":"00500000"}'),
    'TKiste.Fuellen', 'mit Basis verschoben');
  Assert.Contains(FProject.Text('resolve_address', '{"addresses":"Lauf.exe+1112","map":"Lauf.map"}'),
    'TKiste.Fuellen', 'Modul+Offset');
  Assert.Contains(FProject.Text('resolve_address', '{"addresses":"00401112","project":"Lauf.dproj"}'),
    'TKiste.Fuellen', 'Lauf.map neben Lauf.exe');
end;

procedure TMcpReportToolTests.ResolveMessageFindsAddress;
begin
  Assert.Contains(FProject.Text('resolve_address', '{"message":"Access violation at address 00401112 in module ' +
    '''Lauf.exe''.","map":"Lauf.map"}'), 'TKiste.Fuellen');
end;

procedure TMcpReportToolTests.ResolveAddressRejectsBadArguments;
begin
  Assert.Contains(FProject.Error('resolve_address', '{}'), 'message');
  Assert.Contains(FProject.Error('resolve_address', '{"addresses":"xyz","map":"Lauf.map"}'), 'xyz');
  Assert.Contains(FProject.Error('resolve_address', '{"addresses":"00401112","map":"Lauf.map","base":"zz"}'), 'zz');
  Assert.Contains(FProject.Error('resolve_address', '{"addresses":"00401112","map":"Fehlt.map"}'), 'Fehlt.map');
  Assert.Contains(FProject.Error('resolve_address', '{"addresses":"00401112","project":"Fehlt.dproj"}'),
    'Fehlt.dproj');
end;

procedure TMcpReportToolTests.AnalyzeReportFromTextAndFile;
var
  mText: string;
begin
  mText := FProject.Text('analyze_report', '{"file":"bericht.txt","map":"Lauf.map","version":"1.0"}');
  Assert.Contains(mText, 'EAccessViolation');
  Assert.Contains(mText, 'Lager.pas');
  Assert.Contains(FProject.Text('analyze_report', '{"text":' + '"exception class    : EAccessViolation\r\n' +
    'exception message  : Access violation at address 00401112.\r\n"}'), '00401112');
end;

procedure TMcpReportToolTests.AnalyzeReportRejectsBadArguments;
begin
  Assert.Contains(FProject.Error('analyze_report', '{}'), 'text');
  Assert.Contains(FProject.Error('analyze_report', '{"file":"fehlt.txt"}'), 'text');
  Assert.Contains(FProject.Error('analyze_report', '{"text":"Exception EAccessViolation"}'), 'madExcept');
  Assert.Contains(FProject.Error('analyze_report', '{"text":"x","known":"fehlt.json"}'), 'fehlt.json');
  Assert.IsNotEmpty(FProject.Error('analyze_report', '{"file":"leer.zip"}'), 'ZIP-Kennung ohne Archiv');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpReportToolTests);

end.
